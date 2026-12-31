
`ifndef PCIE_DMA_WR_DESC_AGENT_CONFIG_SV
  `define PCIE_DMA_WR_DESC_AGENT_CONFIG_SV

class pcie_dma_wr_desc_agent_config extends uvm_component;

    //Virtual interface
    pcie_dma_wr_desc_vif vif;

    //Active/Passive control
    uvm_active_passive_enum active_passive;

    //Switch to enable checks
    bit has_checks;

    //Switch to enable coverage
    bit has_coverage;

    `uvm_component_utils(pcie_dma_wr_desc_agent_config)

    function new(string name = "pcie_dma_wr_desc_agent_config", uvm_component parent = null);
      super.new(name, parent);

      active_passive = UVM_ACTIVE;
      has_checks     = 1;
      has_coverage   = 1;
    endfunction

    //Getter for the virtual interface
    virtual function pcie_dma_wr_desc_vif get_vif();
      return vif;
    endfunction

    //Setter for the virtual interface
    virtual function void set_vif(pcie_dma_wr_desc_vif value);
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

    virtual function void start_of_simulation_phase(uvm_phase phase);
      super.start_of_simulation_phase(phase);

      if (get_vif() == null) begin
        `uvm_fatal("ALGORITHM_ISSUE", "The write descriptor virtual interface is not configured at \"Start of simulation\" phase")
      end
      else begin
        `uvm_info("CONFIG", "The write descriptor virtual interface is configured at \"Start of simulation\" phase", UVM_LOW)
      end

      // The assertions live in the interface, so pass the switch to it
      if (vif != null) begin
        vif.has_checks = has_checks;
      end  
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