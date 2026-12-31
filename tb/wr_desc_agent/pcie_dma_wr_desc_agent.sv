
`ifndef PCIE_DMA_WR_DESC_AGENT_SV
  `define PCIE_DMA_WR_DESC_AGENT_SV

  class pcie_dma_wr_desc_agent extends uvm_agent;

    // Configuration of the agent (holds the vif and the reset tasks)
    pcie_dma_wr_desc_agent_config agent_config;

    // Active-only components: they exist only if the agent is ACTIVE
    pcie_dma_wr_desc_sequencer sequencer;
    pcie_dma_wr_desc_driver    driver;

    // The monitor always exists, even if the agent is passive
    pcie_dma_wr_desc_monitor monitor;

    // Virtual interface taken from the config database
    pcie_dma_wr_desc_vif vif;

    // Register the class in the UVM factory
    `uvm_component_utils(pcie_dma_wr_desc_agent)

    function new(string name = "pcie_dma_wr_desc_agent", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);

      agent_config = pcie_dma_wr_desc_agent_config::type_id::create("agent_config", this);

      if (agent_config.get_active_passive() == UVM_ACTIVE) begin
        sequencer = pcie_dma_wr_desc_sequencer::type_id::create("sequencer", this);
        driver    = pcie_dma_wr_desc_driver::type_id::create("driver", this);
      end

      monitor = pcie_dma_wr_desc_monitor::type_id::create("monitor", this);
    endfunction

    // CONNECT: get the vif, give it to the config, and give the config to the components
    virtual function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);

      // Get the vif that the testbench put in the database (name "vif")
      if (!uvm_config_db#(virtual pcie_dma_wr_desc_if)::get(this, "", "vif", vif)) begin
        `uvm_fatal("NO_VIF", "Can't find vif at the database!")
      end
      else begin
        agent_config.set_vif(vif);
      end

      if (agent_config.get_active_passive() == UVM_ACTIVE) begin
        driver.agent_config = agent_config;
        driver.seq_item_port.connect(sequencer.seq_item_export);
      end

      monitor.agent_config = agent_config;
    endfunction

    // RESET LOOP: wait for the reset to start, clean every component, wait for it to end.
    // At time 0 the reset is already high, so this cleans everything at the start too.
    virtual task run_phase(uvm_phase phase);
      forever begin
        agent_config.wait_reset_start();

        if (agent_config.get_active_passive() == UVM_ACTIVE) begin
          sequencer.handle_reset(phase);
          driver.handle_reset(phase);
        end

        monitor.handle_reset(phase);

        agent_config.wait_reset_end(); 
      end
    endtask

  endclass

`endif