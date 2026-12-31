
`ifndef PCIE_DMA_HOST_AGENT_SV
  `define PCIE_DMA_HOST_AGENT_SV

  class pcie_dma_host_agent extends uvm_agent;

    // Configuration of the agent (holds the vif and the reset tasks)
    pcie_dma_host_agent_config agent_config;

    // The memory of the host: shared with the responder (and later the scoreboard)
    pcie_dma_host_memory memory;
   
    // The host write handler that deals with write descirptors
    pcie_dma_host_write_handler write_handler;

    // Active-only components: they exist only if the agent is ACTIVE
    pcie_dma_host_sequencer sequencer;
    pcie_dma_host_driver    driver;

    // The monitor always exists, even if the agent is passive
    pcie_dma_host_monitor monitor;

    // Virtual interface taken from the config database
    pcie_dma_host_vif vif;

    // Register the class in the UVM factory
    `uvm_component_utils(pcie_dma_host_agent)

    function new(string name = "pcie_dma_host_agent", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    // BUILD: create the components (we only create here, we connect later)
    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);

      agent_config = pcie_dma_host_agent_config::type_id::create("agent_config", this);

      // The memory is an object (not a component), so it has no parent
      memory = pcie_dma_host_memory::type_id::create("memory");

      if (agent_config.get_active_passive() == UVM_ACTIVE) begin
        sequencer = pcie_dma_host_sequencer::type_id::create("sequencer", this);
        driver    = pcie_dma_host_driver::type_id::create("driver", this);

        // The responder sequence runs forever on the sequencer. After a reset,
        // the sequencer starts it again by itself (see handle_reset of the sequencer).
        uvm_config_db#(uvm_object_wrapper)::set(this, "sequencer.run_phase", "default_sequence",
                                                pcie_dma_host_sequence_responder::type_id::get());


      end

      write_handler = pcie_dma_host_write_handler::type_id::create("write_handler", this);
      monitor       = pcie_dma_host_monitor::type_id::create("monitor", this);
    endfunction

    // CONNECT: get the vif, give it to the config, and wire the components
    virtual function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);

      // Get the vif that the testbench put in the database (name "vif")
      if (!uvm_config_db#(virtual pcie_dma_host_if)::get(this, "", "vif", vif)) begin
        `uvm_fatal("NO_VIF", "Can't find vif at the database!")
      end
      else begin
        agent_config.set_vif(vif);
      end

      monitor.agent_config = agent_config;

      if (agent_config.get_active_passive() == UVM_ACTIVE) begin
        driver.agent_config    = agent_config;
        sequencer.agent_config = agent_config;
        sequencer.memory       = memory;

        // The driver gets its items from the sequencer
        driver.seq_item_port.connect(sequencer.seq_item_export);

        // The requests that the monitor collects go to the fifo of the sequencer
        monitor.output_port.connect(sequencer.request_fifo.analysis_export);
      end

        write_handler.memory = memory;
        monitor.output_port.connect(write_handler.analysis_export);
    endfunction

    // RESET LOOP: wait for the reset to start, clean the components, wait for it to end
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