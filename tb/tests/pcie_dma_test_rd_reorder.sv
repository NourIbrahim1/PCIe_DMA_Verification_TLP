
// Description: Many reads in flight with out of order completions
`ifndef PCIE_DMA_TEST_RD_REORDER_SV
  `define PCIE_DMA_TEST_RD_REORDER_SV

  class pcie_dma_test_rd_reorder extends pcie_dma_test_base;

    uvm_tlm_analysis_fifo#(pcie_dma_rd_desc_item_mon) rd_status_fifo;

    `uvm_component_utils(pcie_dma_test_rd_reorder)

    function new(string name = "pcie_dma_test_rd_reorder", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);

      rd_status_fifo = new("rd_status_fifo", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);

      env.rd_desc_agent.monitor.output_port.connect(rd_status_fifo.analysis_export);
    endfunction

    // Send one read, without waiting for its status
    protected virtual task send_read(int unsigned index, bit [63:0] addr, int unsigned ram_address, int unsigned length);
      pcie_dma_rd_desc_seq_simple seq = pcie_dma_rd_desc_seq_simple::type_id::create("rd_seq");

      if (!seq.randomize() with {
            item.pcie_addr == local::addr;
            item.ram_addr  == local::ram_address;
            item.len       == local::length;
            item.tag       == local::index;
            item.ram_sel   == 0;
          }) begin
        `uvm_fatal("RANDOMIZE_ERROR", "Could not randomize the read sequence")
      end

      seq.start(env.rd_desc_agent.sequencer);
    endtask

    protected virtual task run_scenario();
      int unsigned next_page = 'h100;

      env.rd_desc_agent.agent_config.wait_reset_end();

      env.host_agent.agent_config.reorder_cpl = 1;

      for (int round = 0; round < 4; round++) begin
        // 8 descriptors back to back, each one with its own RAM slot and host page
        for (int i = 0; i < 8; i++) begin
          bit [63:0]   addr        = {32'h0, 20'(next_page++), 12'($urandom_range(4095, 0))};
          int unsigned ram_address = i * 4096 + $urandom_range(31, 0);

          send_read(8 * round + i, addr, ram_address, $urandom_range(2048, 1));
        end

        // The statuses can come in any order, the scoreboard checks each one
        for (int i = 0; i < 8; i++) begin
          pcie_dma_rd_desc_item_mon result;

          rd_status_fifo.get(result);

          `uvm_info("REORDER_TEST", $sformatf("Round %0d: finished tag %0d", round, result.tag), UVM_LOW)
        end
      end

      `uvm_info("REORDER_TEST", $sformatf("Completions sent out of order: %0d",
                env.host_agent.agent_config.num_reordered_cpls), UVM_LOW)

      // Without reordering this test would prove nothing
      if (env.host_agent.agent_config.num_reordered_cpls == 0) begin
        `uvm_error("REORDER_TEST", "No completion was reordered")
      end
    endtask

    virtual task run_phase(uvm_phase phase);
      phase.raise_objection(this, "TEST_DONE");

      fork
        run_scenario();
        begin
          #2ms;

          `uvm_fatal("TIMEOUT", "A status never arrived")
        end

      join_any

      disable fork;

      phase.drop_objection(this, "TEST_DONE");
    endtask

  endclass

`endif