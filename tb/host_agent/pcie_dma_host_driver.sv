
// Description: Driver of the host agent: sends the completions to the DUT.
`ifndef PCIE_DMA_HOST_DRIVER_SV
  `define PCIE_DMA_HOST_DRIVER_SV

  class pcie_dma_host_driver extends uvm_driver#(.REQ(pcie_dma_host_item_drv));

    // Agent configuration: gives the driver the vif and the reset tasks
    pcie_dma_host_agent_config agent_config;

    // Handle of the driving process, so handle_reset() can kill it
    protected process process_drive_transactions;

    // Register the class in the UVM factory
    `uvm_component_utils(pcie_dma_host_driver)

    function new(string name = "pcie_dma_host_driver", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    // Start from a known state, then: wait for the reset to end, drive forever,
    // and start again if the reset kills the driving process.
    virtual task run_phase(uvm_phase phase);
      drive_idle();

      // Runs in the background for the whole test
      fork
        drive_ready();
      join_none

      forever begin
        fork
          begin
            wait_reset_end();
            drive_transactions();

            disable fork;
          end
        join
      end
    endtask

    // The agent configuration knows how to wait for the end of the reset
    protected virtual task wait_reset_end();
      agent_config.wait_reset_end();
    endtask

    // Get items from the sequencer and drive them, in ONE process we can kill
    protected virtual task drive_transactions();
      fork
        begin
          process_drive_transactions = process::self();

          forever begin
            pcie_dma_host_item_drv item;

            seq_item_port.get_next_item(item);

            drive_transaction(item);

            seq_item_port.item_done();
          end
        end
      join
    endtask

    // Drive ONE completion: header and data on one or more beats.
    // The first beat has sop, the last beat has eop. A beat is sent when
    // valid and ready are both 1 on the same clock edge.
    protected virtual task drive_transaction(pcie_dma_host_item_drv item);
      pcie_dma_host_vif vif = agent_config.get_vif();

      int unsigned dwords_per_beat = `PCIE_DMA_TLP_DATA_WIDTH / 32;
      int unsigned num_beats       = (item.data.size() + dwords_per_beat - 1) / dwords_per_beat;
      bit [`PCIE_DMA_TLP_HDR_WIDTH-1:0] hdr = build_header(item);

      // A completion without data still needs one beat
      if (num_beats == 0) begin
        num_beats = 1;
      end

      `uvm_info("ITEM_START", $sformatf("Driving completion: %0s", item.convert2string()), UVM_LOW)

      // Wait before driving: gives gaps between completions
      for (int i = 0; i < item.pre_drive_delay; i++) begin
        @(posedge vif.clk);
      end

      for (int beat = 0; beat < num_beats; beat++) begin
        vif.rx_cpl_tlp_hdr   <= hdr;
        vif.rx_cpl_tlp_error <= item.error;
        vif.rx_cpl_tlp_data  <= get_beat_data(item, beat);
        vif.rx_cpl_tlp_valid <= 1;
        vif.rx_cpl_tlp_sop   <= (beat == 0);
        vif.rx_cpl_tlp_eop   <= (beat == num_beats - 1);

        @(posedge vif.clk);

        // Keep everything stable until the DUT takes this beat
        while (vif.rx_cpl_tlp_ready !== 1) begin
          @(posedge vif.clk);
        end
      end

      // The last beat was taken: go back to idle
      drive_idle();

      // Wait after driving
      for (int i = 0; i < item.post_drive_delay; i++) begin
        @(posedge vif.clk);
      end

      `uvm_info("ITEM_END", $sformatf("Driven completion with tag %0d", item.tag), UVM_HIGH)
    endtask

    // Build the 128 bit header of a completion. Layout (the one the DUT reads):
    //   DW0: [127:125] fmt  [124:120] type  [118:116] TC  [110] EP  [105:96] length
    //   DW1: [95:80] completer id  [79:77] status  [75:64] byte count
    //   DW2: [63:48] requester id  [47:40] tag  [38:32] lower address
    // PCIe codes 1024 dwords (length) and 4096 bytes (byte count) as 0.
    protected virtual function bit [`PCIE_DMA_TLP_HDR_WIDTH-1:0] build_header(pcie_dma_host_item_drv item);
      bit [`PCIE_DMA_TLP_HDR_WIDTH-1:0] hdr = '0;

      // A successful completion carries data (CplD), the others have no data (Cpl)
      if (item.status == PCIE_DMA_CPL_STATUS_SC) begin
        hdr[127:125] = PCIE_DMA_TLP_FMT_3DW_DATA;
      end
      else begin
        hdr[127:125] = PCIE_DMA_TLP_FMT_3DW;
      end

      hdr[124:120] = 5'b01010;
      hdr[105:96]  = (item.length_dw == 1024) ? 10'd0 : item.length_dw[9:0];

      hdr[95:80]   = item.completer_id;
      hdr[79:77]   = item.status;
      hdr[75:64]   = (item.byte_count == 4096) ? 12'd0 : item.byte_count[11:0];

      hdr[63:48]   = item.requester_id;
      hdr[47:40]   = item.tag;
      hdr[38:32]   = item.lower_addr;

      return hdr;
    endfunction

    // Data of one beat: the dwords of the beat, zeros for the unused ones
    protected virtual function bit [`PCIE_DMA_TLP_DATA_WIDTH-1:0] get_beat_data(pcie_dma_host_item_drv item, int beat);
      bit [`PCIE_DMA_TLP_DATA_WIDTH-1:0] result = '0;
      int dwords_per_beat = `PCIE_DMA_TLP_DATA_WIDTH / 32;

      for (int i = 0; i < dwords_per_beat; i++) begin
        int index = beat * dwords_per_beat + i;

        if (index < item.data.size()) begin
          result[32*i +: 32] = item.data[index];
        end
      end

      return result;
    endfunction

    // Put the completion signals in the idle state
    protected virtual function void drive_idle();
      pcie_dma_host_vif vif = agent_config.get_vif();

      vif.rx_cpl_tlp_data  <= 0;
      vif.rx_cpl_tlp_hdr   <= 0;
      vif.rx_cpl_tlp_error <= 0;
      vif.rx_cpl_tlp_valid <= 0;
      vif.rx_cpl_tlp_sop   <= 0;
      vif.rx_cpl_tlp_eop   <= 0;
    endfunction

    // The host always accepts the requests of the DUT (no back pressure for now)
    protected virtual task drive_ready();
      pcie_dma_host_vif vif = agent_config.get_vif();

      forever begin
         vif.tx_rd_req_tlp_ready <= ($urandom_range(99, 0) >= 30);
         vif.tx_wr_req_tlp_ready <= ($urandom_range(99, 0) >= 30);

         @(posedge vif.clk);
      end
    endtask

    // On reset: kill the driving process (even in the middle of a beat)
    // and put the signals back in the idle state
    virtual function void handle_reset(uvm_phase phase);
      if (process_drive_transactions != null) begin
        process_drive_transactions.kill();

        process_drive_transactions = null;
      end

      drive_idle();
    endfunction

  endclass

`endif