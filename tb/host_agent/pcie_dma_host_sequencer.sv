
// Description: Sequencer of the host agent. It also holds what the responder needs.
`ifndef PCIE_DMA_HOST_SEQUENCER_SV
  `define PCIE_DMA_HOST_SEQUENCER_SV

class pcie_dma_host_sequencer extends uvm_sequencer#(.REQ(pcie_dma_host_item_drv));

    // Agent configuration (the agent sets it): the responder reads the RCB from it
    pcie_dma_host_agent_config agent_config;

    // The host memory (the agent sets it): the responder reads the data from it
    pcie_dma_host_memory memory;

    // Read requests collected by the monitor wait here until the responder takes them
    uvm_tlm_analysis_fifo#(pcie_dma_host_item_mon) request_fifo;

    // Register the class in the UVM factory
    `uvm_component_utils(pcie_dma_host_sequencer)

    function new(string name = "", uvm_component parent);
      super.new(name, parent);
    endfunction

    // Create the fifo
    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);

      request_fifo = new("request_fifo", this);
    endfunction

    // Called by the agent when the reset starts.
    virtual function void handle_reset(uvm_phase phase);
      int objections_count;

      // Stop every sequence that is still running (the responder too)
      stop_sequences();

      // The DUT lost its requests in the reset, so we forget the ones that were waiting
      request_fifo.flush();

      // The stopped sequences will never drop their objections, so we drop them here
      objections_count = uvm_test_done.get_objection_count(this);

      if (objections_count > 0) begin
        uvm_test_done.drop_objection(this, $sformatf("Dropping %0d objections at reset", objections_count), objections_count);
      end

      // Start again the default sequence (the responder)
      start_phase_sequence(phase);
    endfunction

endclass

`endif