
`ifndef PCIE_DMA_WR_DESC_DRIVER_SV
  `define PCIE_DMA_WR_DESC_DRIVER_SV

  class pcie_dma_wr_desc_driver extends uvm_driver#(.REQ(pcie_dma_wr_desc_item_drv));

    pcie_dma_wr_desc_agent_config agent_config;

    // Handle of the process that runs drive_transactions().
    // We keep it so that handle_reset() can kill it when the reset arrives.
    protected process process_drive_transactions;

    `uvm_component_utils(pcie_dma_wr_desc_driver)

    function new(string name = "pcie_dma_wr_desc_driver", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    // Main loop of the driver:
    //   1) wait until the reset is over
    //   2) drive items forever
    // When the reset starts, handle_reset() kills the driving process, so
    // drive_transactions() returns and the loop starts again from step 1.
    virtual task run_phase(uvm_phase phase);
    drive_idle();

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

    // Wait for the end of the reset 
    protected virtual task wait_reset_end();
      agent_config.wait_reset_end();
    endtask

    // It runs in its own process (saved in process_drive_transactions) so that
    // the reset can kill it at any moment.
    protected virtual task drive_transactions();
      fork
        begin
          process_drive_transactions = process::self();

          forever begin
            pcie_dma_wr_desc_item_drv item;

            seq_item_port.get_next_item(item);

            drive_transaction(item);

            seq_item_port.item_done();
          end
        end
      join
    endtask

    // Drive ONE descriptor on the interface
    protected virtual task drive_transaction(pcie_dma_wr_desc_item_drv item);
      pcie_dma_wr_desc_vif vif = agent_config.get_vif();

      `uvm_info("ITEM_START", $sformatf("Driving \"%0s\": %0s", item.get_full_name(), item.convert2string()), UVM_LOW)

      // Wait before driving: gives gaps between descriptors
      for (int i = 0; i < item.pre_drive_delay; i++) begin
        @(posedge vif.clk);
      end

      // Put the descriptor on the wires and raise valid
      vif.s_axis_write_desc_pcie_addr <= item.pcie_addr;
      vif.s_axis_write_desc_ram_sel   <= item.ram_sel;
      vif.s_axis_write_desc_ram_addr  <= item.ram_addr;
      vif.s_axis_write_desc_len       <= item.len;
      vif.s_axis_write_desc_tag       <= item.tag;
      vif.s_axis_write_desc_imm       <= item.imm;
      vif.s_axis_write_desc_imm_en    <= item.imm_en;
      vif.s_axis_write_desc_valid     <= 1;

      @(posedge vif.clk);

      // Handshake: keep valid high until the DUT raises ready on a clock edge.
      while (vif.s_axis_write_desc_ready !== 1) begin
        @(posedge vif.clk);
      end

      // The DUT took the descriptor, Go back to idle
      drive_idle();

      // Wait after driving: gives gaps between descriptors
      for (int i = 0; i < item.post_drive_delay; i++) begin
        @(posedge vif.clk);
      end
    endtask

    // Put all driven signals in the idle state (valid low, fields zero)
    protected virtual function void drive_idle();
      pcie_dma_wr_desc_vif vif = agent_config.get_vif();

      vif.s_axis_write_desc_pcie_addr <= 0;
      vif.s_axis_write_desc_ram_sel   <= 0;
      vif.s_axis_write_desc_ram_addr  <= 0;
      vif.s_axis_write_desc_len       <= 0;
      vif.s_axis_write_desc_tag       <= 0;
      vif.s_axis_write_desc_valid     <= 0;
      vif.s_axis_write_desc_imm       <= 0;
      vif.s_axis_write_desc_imm_en    <= 0;
    endfunction

    // Called by the agent when the reset starts:
    //   - kill the process that is driving (even in the middle of a handshake)
    //   - put the wires back in the idle state
    virtual function void handle_reset(uvm_phase phase);
      if (process_drive_transactions != null) begin
        process_drive_transactions.kill();

        process_drive_transactions = null;
      end

      drive_idle();
    endfunction

  endclass

`endif