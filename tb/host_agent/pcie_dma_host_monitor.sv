
// Description: Monitor of the host agent: collects the TLPs sent by the DUT
//              (read requests and write requests).
`ifndef PCIE_DMA_HOST_MONITOR_SV
  `define PCIE_DMA_HOST_MONITOR_SV

  class pcie_dma_host_monitor extends uvm_monitor;

    // Agent configuration: gives the monitor the vif and the reset tasks
    pcie_dma_host_agent_config agent_config;

    // Sends one item for every TLP that the DUT sends to the host
    uvm_analysis_port#(pcie_dma_host_item_mon) output_port;

    // Handle of the collecting process, so handle_reset() can kill it
    protected process process_collect_transactions;

    // Register the class in the UVM factory
    `uvm_component_utils(pcie_dma_host_monitor)

    function new(string name = "pcie_dma_host_monitor", uvm_component parent = null);
      super.new(name, parent);

      // Create the output port
      output_port = new("output_port", this);
    endfunction

    // Wait for the reset to end, collect, and start again if the reset kills us
    virtual task run_phase(uvm_phase phase);
      forever begin
        fork
          begin
            wait_reset_end();
            collect_transactions();

            disable fork;
          end
        join
      end
    endtask

    // The agent configuration knows how to wait for the end of the reset
    protected virtual task wait_reset_end();
      agent_config.wait_reset_end();
    endtask

    // Run both collectors inside ONE process, so one kill() stops both of them
    protected virtual task collect_transactions();
      fork
        begin
          process_collect_transactions = process::self();

          fork
            collect_read_requests();
            collect_write_requests();
          join
        end
      join
    endtask

    // A read request is accepted when valid and ready are both 1 on the same clock edge.
    // It has only a header, so it takes ONE beat (sop and eop together).
    protected virtual task collect_read_requests();
      pcie_dma_host_vif vif = agent_config.get_vif();

      forever begin
        pcie_dma_host_item_mon item;

        @(posedge vif.clk);

        if ((vif.tx_rd_req_tlp_valid[0] === 1'b1) &&
            (vif.tx_rd_req_tlp_ready    === 1'b1)) begin

          // Check: a request without data must be one single beat.
          if (!((vif.tx_rd_req_tlp_sop[0] === 1'b1) && (vif.tx_rd_req_tlp_eop[0] === 1'b1))) begin
            `uvm_error("DUT_ERROR", "A read request must have sop and eop on the same beat")
          end

          // Decode the header (segment 0 only, because TLP_SEG_COUNT is always 1)
          item = decode_header(vif.tx_rd_req_tlp_hdr[`PCIE_DMA_TLP_HDR_WIDTH-1:0]);

          // Check: this channel is for read requests
          if ((item != null) && (item.tlp_type != PCIE_DMA_TLP_MEM_READ)) begin
            `uvm_error("DUT_ERROR", "A write request was received on the read request channel")

            item = null;
          end

          // A null item means the header was wrong (already reported): do not send it
          if (item != null) begin
             check_protocol(item);
            `uvm_info("RD_REQ_COLLECTED", $sformatf("Collected read request: %0s", item.convert2string()), UVM_LOW)

            output_port.write(item);
          end
        end
      end
    endtask

    // A write request has a header and data, so it can take many beats:
    //   - the first beat has sop and carries the header,
    //   - every beat carries up to 8 dwords: tx_wr_req_tlp_strb says which dwords are valid,
    //     and the valid dwords are always packed from the lowest dword,
    //   - the last beat has eop.
    // The item is sent out when the last beat arrives.
    protected virtual task collect_write_requests();
      pcie_dma_host_vif    vif             = agent_config.get_vif();
      int unsigned         dwords_per_beat = `PCIE_DMA_TLP_DATA_WIDTH / 32;
      pcie_dma_host_item_mon item          = null;

      forever begin
        @(posedge vif.clk);

        if ((vif.tx_wr_req_tlp_valid[0] === 1'b1) &&
            (vif.tx_wr_req_tlp_ready    === 1'b1)) begin

          // First beat: decode the header
          if (vif.tx_wr_req_tlp_sop[0] === 1'b1) begin
            if (item != null) begin
              `uvm_error("DUT_ERROR", "A new write request started before the previous one ended (no eop)")
            end

            item = decode_header(vif.tx_wr_req_tlp_hdr[`PCIE_DMA_TLP_HDR_WIDTH-1:0]);

            // Check: this channel is for write requests
            if ((item != null) && (item.tlp_type != PCIE_DMA_TLP_MEM_WRITE)) begin
              `uvm_error("DUT_ERROR", "A read request was received on the write request channel")

              item = null;
            end
          end

          // Every beat: keep the valid dwords
          if (item != null) begin
            for (int k = 0; k < dwords_per_beat; k++) begin
              if (vif.tx_wr_req_tlp_strb[k] === 1'b1) begin
                item.data.push_back(vif.tx_wr_req_tlp_data[32*k +: 32]);
              end
            end

            // Last beat: check the amount of data and send the item out
            if (vif.tx_wr_req_tlp_eop[0] === 1'b1) begin
              if (item.data.size() != item.length_dw) begin
                `uvm_error("DUT_ERROR", $sformatf("The write request says %0d dwords but %0d dwords arrived", item.length_dw, item.data.size()))
              end
               check_protocol(item);
              `uvm_info("WR_REQ_COLLECTED", $sformatf("Collected write request: %0s", item.convert2string()), UVM_LOW)

              output_port.write(item);

              item = null;
            end
          end
        end
      end
    endtask

    // Decode the 128 bit header of a request into an item (read or write).
    // Layout (from the DUT):
    //   DW0: [127:125] fmt   [124:120] type   [105:96] length in dwords
    //   DW1: [95:80] requester id   [79:72] tag   [71:68] last BE   [67:64] first BE
    //   DW2/DW3: the address (its position depends on fmt)
    // Returns null if the header is wrong (the error is reported here).
    protected virtual function pcie_dma_host_item_mon decode_header(bit [`PCIE_DMA_TLP_HDR_WIDTH-1:0] hdr);
      pcie_dma_host_item_mon item = pcie_dma_host_item_mon::type_id::create("item");

      bit [4:0] type_field = hdr[124:120];

      // Check: the DUT must send memory requests only (type 00000)
      if (type_field !== 5'b00000) begin
        `uvm_error("DUT_ERROR", $sformatf("The DUT sent a TLP that is not a memory request: type = 0x%0x", type_field))

        return null;
      end

      // Format: the header size (3 or 4 dwords) and if the TLP has data
      item.fmt = pcie_dma_tlp_fmt_t'(hdr[127:125]);

      // Length: PCIe codes 1024 dwords as 0
      if (hdr[105:96] == 0) begin
        item.length_dw = 1024;
      end
      else begin
        item.length_dw = hdr[105:96];
      end

      item.requester_id = hdr[95:80];
      item.tag          = hdr[79:72];
      item.last_be      = hdr[71:68];
      item.first_be     = hdr[67:64];

      // Address and type: both depend on the format.
      //   4 dwords header: 64 bit address in bits 63:2.
      //   3 dwords header: 32 bit address in bits 63:34.
      //   The 2 lower bits of the address are always 0 (it is a dword address).
      //   A format without data is a read, a format with data is a write.
      case (item.fmt)
        PCIE_DMA_TLP_FMT_4DW: begin
          item.address  = {hdr[63:2], 2'b00};
          item.tlp_type = PCIE_DMA_TLP_MEM_READ;
        end

        PCIE_DMA_TLP_FMT_3DW: begin
          item.address  = {32'b0, hdr[63:34], 2'b00};
          item.tlp_type = PCIE_DMA_TLP_MEM_READ;
        end

        PCIE_DMA_TLP_FMT_4DW_DATA: begin
          item.address  = {hdr[63:2], 2'b00};
          item.tlp_type = PCIE_DMA_TLP_MEM_WRITE;
        end

        PCIE_DMA_TLP_FMT_3DW_DATA: begin
          item.address  = {32'b0, hdr[63:34], 2'b00};
          item.tlp_type = PCIE_DMA_TLP_MEM_WRITE;
        end

        default: begin
          `uvm_error("DUT_ERROR", $sformatf("Unknown TLP format: 0x%0x", hdr[127:125]))

          return null;
        end
      endcase

      return item;
    endfunction

    // PCIe rules that correct data alone cannot prove
    protected virtual function void check_protocol(pcie_dma_host_item_mon item);
      int unsigned num_bytes = item.length_dw * 4;

      if (!agent_config.get_has_checks()) begin
        return;
      end

      // MPS and MRRS are 128 bytes (32 dwords) in this testbench
      if (item.length_dw > 32) begin
        `uvm_error("PROTOCOL", $sformatf("Request is bigger than 128 bytes: %0s", item.convert2string()))
      end

      // A request must stay inside one 4KB page
      if (item.address[11:0] + num_bytes > 4096) begin
        `uvm_error("PROTOCOL", $sformatf("Request crosses a 4KB boundary: %0s", item.convert2string()))
      end

      // Addresses below 4GB must use the 3DW header
      if ((item.fmt inside {PCIE_DMA_TLP_FMT_4DW, PCIE_DMA_TLP_FMT_4DW_DATA}) && (item.address[63:32] == 0)) begin
        `uvm_error("PROTOCOL", $sformatf("4DW header used for a 32-bit address: %0s", item.convert2string()))
      end

      // Byte enables: one dword has no last_be, longer requests have no gaps
      if (item.length_dw == 1) begin
        if ((item.first_be == 0) || (item.last_be != 0)) begin
          `uvm_error("PROTOCOL", $sformatf("Wrong byte enables for one dword: %0s", item.convert2string()))
        end
      end
      else if (!(item.first_be inside {4'hF, 4'hE, 4'hC, 4'h8}) || !(item.last_be inside {4'h1, 4'h3, 4'h7, 4'hF})) begin
        `uvm_error("PROTOCOL", $sformatf("Wrong byte enables: %0s", item.convert2string()))
      end
    endfunction

    // On reset: kill both collectors. Nothing to clear: a request is sent out
    // when it ends, and the write collector starts again with no TLP in progress.
    virtual function void handle_reset(uvm_phase phase);
      if (process_collect_transactions != null) begin
        process_collect_transactions.kill();

        process_collect_transactions = null;
      end
    endfunction

  endclass

`endif
