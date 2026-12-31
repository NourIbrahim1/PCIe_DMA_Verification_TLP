
`ifndef PCIE_DMA_HOST_AGENT_CONFIG_SV
  `define PCIE_DMA_HOST_AGENT_CONFIG_SV

  class pcie_dma_host_agent_config extends uvm_component;

    //Virtual interface
    pcie_dma_host_vif vif;

    //Active/Passive control
    uvm_active_passive_enum active_passive;

    //Switch to enable checks
    bit has_checks;

    //Switch to enable coverage
    bit has_coverage;

    //Read completion boundary: 0 means 64 bytes, 1 means 128 bytes.
    //The host needs it to split the completions, and it must be the same value
    //that the testbench drives on the DUT input rcb_128b.
    bit rcb_128b;

    // One shot error injection: the test sets it, the responder clears it
    bit                   inject_cpl_error;
    pcie_dma_cpl_status_t inject_status;
    pcie_dma_cpl_error_t  inject_error;

    // Out of order completions: the test turns it on, the responder counts
    bit          reorder_cpl;
    int unsigned num_reordered_cpls;

    `uvm_component_utils(pcie_dma_host_agent_config)

    function new(string name = "", uvm_component parent);
      super.new(name, parent);

      active_passive = UVM_ACTIVE;
      has_checks     = 1;
      has_coverage   = 1;
      rcb_128b       = 0;
    endfunction

    //Getter for the virtual interface
    virtual function pcie_dma_host_vif get_vif();
      return vif;
    endfunction

    //Setter for the virtual interface
    virtual function void set_vif(pcie_dma_host_vif value);
      if (vif == null) begin
        vif = value;
      end
      else begin
        `uvm_fatal("ALGORITHM_ISSUE", "Trying to set the virtual interface more than once")
      end
    endfunction

    //Getter for the Active/Passive control
    virtual function uvm_active_passive_enum get_active_passive();
      return active_passive;
    endfunction

    //Setter for the Active/Passive control
    virtual function void set_active_passive(uvm_active_passive_enum value);
      active_passive = value;
    endfunction

    //Getter for the has_checks control field
    virtual function bit get_has_checks();
      return has_checks;
    endfunction

    //Setter for the has_checks control field
    virtual function void set_has_checks(bit value);
      has_checks = value;
    endfunction

    //Getter for the has_coverage control field
    virtual function bit get_has_coverage();
      return has_coverage;
    endfunction

    //Setter for the has_coverage control field
    virtual function void set_has_coverage(bit value);
      has_coverage = value;
    endfunction

    //Getter for the read completion boundary
    virtual function bit get_rcb_128b();
      return rcb_128b;
    endfunction

    //Setter for the read completion boundary
    virtual function void set_rcb_128b(bit value);
      rcb_128b = value;
    endfunction

    //Before the simulation starts, check that the vif was set
    virtual function void start_of_simulation_phase(uvm_phase phase);
      super.start_of_simulation_phase(phase);

      if (get_vif() == null) begin
        `uvm_fatal("ALGORITHM_ISSUE", "The host virtual interface is not configured at \"Start of simulation\" phase")
      end
      else begin
        `uvm_info("CONFIG", "The host virtual interface is configured at \"Start of simulation\" phase", UVM_LOW)
      end

      // The assertions live in the interface, so pass the switch to it
      if (vif != null) begin
        vif.has_checks = has_checks;
      end
    endfunction

    // Show how many cycles were stalled by the backpressure
    virtual function void report_phase(uvm_phase phase);
      super.report_phase(phase);
      `uvm_info("STALLS", $sformatf("Stalled cycles: read requests %0d, write requests %0d",vif.rd_stall_count, vif.wr_stall_count), UVM_LOW)
    endfunction

    //Task for waiting the reset to start
    virtual task wait_reset_start();
      if (vif.rst !== 1) begin
        @(posedge vif.rst);
      end
    endtask

    //Task for waiting the reset to be finished
    virtual task wait_reset_end();
      while (vif.rst == 1) begin
        @(posedge vif.clk);
      end
    endtask

  endclass

`endif