
`ifndef PCIE_DMA_WR_DESC_MONITOR_SV
  `define PCIE_DMA_WR_DESC_MONITOR_SV

  class pcie_dma_wr_desc_monitor extends uvm_monitor;

    // Agent configuration: gives the monitor the vif and the reset tasks
    pcie_dma_wr_desc_agent_config agent_config;

    // Sends one complete item (descriptor + status) for every transfer
    uvm_analysis_port#(pcie_dma_wr_desc_item_mon) output_port;

    // Handle of the collecting process, so handle_reset() can kill it
    protected process process_collect_transactions;

    // Descriptors accepted by the DUT that are still waiting for their status
    pcie_dma_wr_desc_item_mon pending_queue[$];

    // Register the class in the UVM factory
    `uvm_component_utils(pcie_dma_wr_desc_monitor)

    function new(string name = "pcie_dma_wr_desc_monitor", uvm_component parent = null);
      super.new(name, parent);

      output_port = new("output_port", this);
    endfunction

    // Wait for the reset to end, collect, and start again if the reset kills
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

    protected virtual task wait_reset_end();
      agent_config.wait_reset_end();
    endtask

    // Run both collectors in ONE process, so one kill() stops both of them
    virtual task collect_transactions();
      fork
        begin
          process_collect_transactions = process::self();

          fork
            collect_descriptors();
            collect_status();
          join
        end
      join
    endtask

    // A descriptor is accepted when valid and ready are both 1 on the same edge.
    // Save it in the queue until its status arrives.
    protected virtual task collect_descriptors();
      pcie_dma_wr_desc_vif vif = agent_config.get_vif();

      forever begin
        pcie_dma_wr_desc_item_mon item;

        @(posedge vif.clk);

        if ((vif.s_axis_write_desc_valid === 1'b1) &&
            (vif.s_axis_write_desc_ready === 1'b1)) begin

          // New transaction: build a NEW object for it
          item = pcie_dma_wr_desc_item_mon::type_id::create("item");

          item.pcie_addr = vif.s_axis_write_desc_pcie_addr;
          item.ram_sel   = vif.s_axis_write_desc_ram_sel;
          item.ram_addr  = vif.s_axis_write_desc_ram_addr;
          item.len       = vif.s_axis_write_desc_len;
          item.tag       = vif.s_axis_write_desc_tag;
          item.imm       = vif.s_axis_write_desc_imm;
          item.imm_en    = vif.s_axis_write_desc_imm_en;

          pending_queue.push_back(item);

          `uvm_info("DESC_ACCEPTED", $sformatf("Descriptor accepted by the DUT: %0s", item.convert2string()), UVM_LOW)
        end
      end
    endtask

    // Every status_valid pulse is one status (there is no ready on this channel).
    // Match it with the OLDEST waiting descriptor that has the same tag.
    protected virtual task collect_status();
      pcie_dma_wr_desc_vif vif = agent_config.get_vif();

      forever begin
        pcie_dma_wr_desc_item_mon item;

        // found tells us after the loop if we found a matching descriptor
        bit found;

        @(posedge vif.clk);

        if (vif.m_axis_write_desc_status_valid === 1'b1) begin

          // Reset the flag for every new status
          found = 0;

          // Search from the oldest descriptor (index 0)
          foreach (pending_queue[i]) begin
            if (pending_queue[i].tag == vif.m_axis_write_desc_status_tag) begin

              // Point to the SAME object that is in the queue (no copy)
              item        = pending_queue[i];
              item.status = pcie_dma_status_t'(vif.m_axis_write_desc_status_error);
              found       = 1;

              // Remove it from the queue, the object itself stays alive
              pending_queue.delete(i);

              break;
            end
          end

          // A status with no waiting descriptor is always an error
          if (!found) begin
            `uvm_fatal("DUT_ERROR", $sformatf("Received a status with tag %0d, but there is no waiting descriptor with this tag!", vif.m_axis_write_desc_status_tag))
          end
          else begin
            `uvm_info("ITEM_COLLECTED", $sformatf("Collected item: %0s", item.convert2string()), UVM_LOW)

            // Send the complete item out
            output_port.write(item);
          end
        end
      end
    endtask

    // On reset: kill the collectors, and forget the waiting descriptors,
    // because the DUT lost them and their status will never come
    virtual function void handle_reset(uvm_phase phase);
      if (process_collect_transactions != null) begin
        process_collect_transactions.kill();

        process_collect_transactions = null;
      end

      pending_queue.delete();
    endfunction

  endclass

`endif