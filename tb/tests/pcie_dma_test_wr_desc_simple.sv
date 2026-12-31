///////////////////////////////////////////////////////////////////////////////
// File:        pcie_dma_test_wr_desc_simple.sv
// Author:      Nour Ibrahim
// Date:        2026-12-18
// Description: Loads 64 random bytes in the RAM, sends one write descriptor and
//              waits for its status. The scoreboard checks the host memory.
///////////////////////////////////////////////////////////////////////////////
`ifndef PCIE_DMA_TEST_WR_DESC_SIMPLE_SV
  `define PCIE_DMA_TEST_WR_DESC_SIMPLE_SV

  class pcie_dma_test_wr_desc_simple extends pcie_dma_test_base;

    // The complete items of the write descriptor monitor arrive here
    uvm_tlm_analysis_fifo#(pcie_dma_wr_desc_item_mon) status_fifo;

    // Register the class in the UVM factory
    `uvm_component_utils(pcie_dma_test_wr_desc_simple)

    function new(string name = "pcie_dma_test_wr_desc_simple", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);

      status_fifo = new("status_fifo", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);

      env.wr_desc_agent.monitor.output_port.connect(status_fifo.analysis_export);
    endfunction

    virtual task run_phase(uvm_phase phase);
      pcie_dma_wr_desc_seq_simple seq = pcie_dma_wr_desc_seq_simple::type_id::create("seq");
      pcie_dma_wr_desc_item_mon   result;

      phase.raise_objection(this, "TEST_DONE");

      `uvm_info("DEBUG", "Start of the test", UVM_LOW)

      // Wait for the power-on reset to end
      env.wr_desc_agent.agent_config.wait_reset_end();

      // The DUT writes what is in the RAM, so we fill the RAM first (backdoor)
      env.scoreboard.preload_ram(0, 64);

      if (!seq.randomize() with {
            item.pcie_addr == 64'h2000;
            item.ram_sel   == 0;
            item.ram_addr  == 0;
            item.len       == 64;
            item.tag       == 1;
          }) begin
        `uvm_fatal("RANDOMIZE_ERROR", "Could not randomize the sequence")
      end

      seq.start(env.wr_desc_agent.sequencer);

      // Wait for the status of the descriptor, but not for ever
      fork
        begin
          status_fifo.get(result);

          `uvm_info("DEBUG", $sformatf("Status received: %0s", result.convert2string()), UVM_LOW)
        end
        begin
          #50us;

          `uvm_fatal("TIMEOUT", "The status of the descriptor did not arrive")
        end
      join_any

      disable fork;

      `uvm_info("DEBUG", "End of the test", UVM_LOW)

      phase.drop_objection(this, "TEST_DONE");
    endtask

  endclass

`endif
