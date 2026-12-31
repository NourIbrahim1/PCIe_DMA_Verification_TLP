
`ifndef PCIE_DMA_ENV_SV
  `define PCIE_DMA_ENV_SV

  class pcie_dma_env extends uvm_env;

    // Agents that send the descriptors and watch the status
    pcie_dma_rd_desc_agent rd_desc_agent;
    pcie_dma_wr_desc_agent wr_desc_agent;

    // Agent that plays the host
    pcie_dma_host_agent host_agent;

    // Predicts the content of the RAM and of the host memory
    pcie_dma_model model;

    // Compares the real memories with the prediction
    pcie_dma_scoreboard scoreboard;

    pcie_dma_coverage coverage;   

    // Register the class in the UVM factory
    `uvm_component_utils(pcie_dma_env)

    function new(string name = "pcie_dma_env", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    // BUILD: create the components.
    // The names of the agents must match the paths used in the testbench.
    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);

      rd_desc_agent = pcie_dma_rd_desc_agent::type_id::create("rd_desc_agent", this);
      wr_desc_agent = pcie_dma_wr_desc_agent::type_id::create("wr_desc_agent", this);
      host_agent    = pcie_dma_host_agent::type_id::create("host_agent", this);
      model         = pcie_dma_model::type_id::create("model", this);
      scoreboard    = pcie_dma_scoreboard::type_id::create("scoreboard", this);
      coverage      = pcie_dma_coverage::type_id::create("coverage", this);
    endfunction

    // CONNECT: the descriptors go monitor -> model -> scoreboard,
    // and the model and the scoreboard get what they need.
    virtual function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);

      rd_desc_agent.monitor.output_port.connect(model.rd_desc_imp);
      wr_desc_agent.monitor.output_port.connect(model.wr_desc_imp);

      model.rd_done_port.connect(scoreboard.rd_done_imp);
      model.wr_done_port.connect(scoreboard.wr_done_imp);

      // The same host memory that the responder reads and the write handler writes
      model.host_memory        = host_agent.memory;
      scoreboard.host_memory   = host_agent.memory;
      scoreboard.model         = model;
      // The scoreboard needs the list of written addresses
      scoreboard.write_handler = host_agent.write_handler;

      // Connect coverage only if the agent asks for it
      if (rd_desc_agent.agent_config.get_has_coverage()) begin
        rd_desc_agent.monitor.output_port.connect(coverage.rd_desc_imp);
      end

      if (wr_desc_agent.agent_config.get_has_coverage()) begin
        wr_desc_agent.monitor.output_port.connect(coverage.wr_desc_imp);
      end

      // The host monitor gives the request TLPs
      if (host_agent.agent_config.get_has_coverage()) begin
        host_agent.monitor.output_port.connect(coverage.tlp_imp);
      end  

    endfunction

    // RESET LOOP: clean the model and the scoreboard when the reset starts
    virtual task run_phase(uvm_phase phase);
      forever begin
        rd_desc_agent.agent_config.wait_reset_start();

        model.handle_reset(phase);
        scoreboard.handle_reset(phase);

        rd_desc_agent.agent_config.wait_reset_end();
        // The RAM is stable now, so the model can copy it
        scoreboard.resync_ram();
      end
    endtask

  endclass

`endif