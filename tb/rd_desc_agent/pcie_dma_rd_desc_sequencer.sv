
`ifndef PCIE_DMA_RD_DESC_SEQUENCER_SV
  `define PCIE_DMA_RD_DESC_SEQUENCER_SV

 class pcie_dma_rd_desc_sequencer extends uvm_sequencer#(.REQ(pcie_dma_rd_desc_item_drv));

    `uvm_component_utils(pcie_dma_rd_desc_sequencer)

    function new(string name = "pcie_dma_rd_desc_sequencer", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    // Called by the agent when the reset starts.
    // Cleans the sequencer so that traffic can restart after the reset.
    virtual function void handle_reset(uvm_phase phase);
      int objections_count;  // To know how many objections are there in the sequencer

      // Stop every sequence that is still running
      stop_sequences();

      // The stopped sequences will never drop their objections, so we drop them here.
      // Otherwise the simulation would never end.
      objections_count = uvm_test_done.get_objection_count(this);

      if (objections_count > 0) begin
        uvm_test_done.drop_objection(this, $sformatf("Dropping %0d objections at reset", objections_count), objections_count);
      end

      // Start again the default sequence of the phase (if there is one)
      start_phase_sequence(phase);
    endfunction

 endclass
 
`endif