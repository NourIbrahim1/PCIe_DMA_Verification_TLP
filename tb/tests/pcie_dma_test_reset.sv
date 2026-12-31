
// Description: Reset in the middle of read and write traffic, then check recovery
`ifndef PCIE_DMA_TEST_RESET_SV
  `define PCIE_DMA_TEST_RESET_SV

  class pcie_dma_test_reset extends pcie_dma_test_base;

    uvm_tlm_analysis_fifo#(pcie_dma_rd_desc_item_mon) rd_status_fifo;
    uvm_tlm_analysis_fifo#(pcie_dma_wr_desc_item_mon) wr_status_fifo;

    // Tells the traffic threads to stop sending
    protected bit stop_traffic;

    // Descriptors accepted by the DUT in the current round
    protected int unsigned num_sent;

    // Every descriptor gets its own host page
    protected int unsigned next_page = 'h100;

    `uvm_component_utils(pcie_dma_test_reset)

    function new(string name = "pcie_dma_test_reset", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);

      rd_status_fifo = new("rd_status_fifo", this);
      wr_status_fifo = new("wr_status_fifo", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);

      env.rd_desc_agent.monitor.output_port.connect(rd_status_fifo.analysis_export);
      env.wr_desc_agent.monitor.output_port.connect(wr_status_fifo.analysis_export);
    endfunction

    // Send one read, without waiting for its status
    protected virtual task send_read(int unsigned index, int unsigned slot);
      pcie_dma_rd_desc_seq_simple seq  = pcie_dma_rd_desc_seq_simple::type_id::create("rd_seq");
      bit [63:0]                  addr = {32'h0, 20'(next_page++), 12'($urandom_range(4095, 0))};
      int unsigned                ram_address = slot * 4096 + $urandom_range(31, 0);
      int unsigned                length      = $urandom_range(2048, 256);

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

    // Send one write, without waiting for its status
    protected virtual task send_write(int unsigned index, int unsigned slot);
      pcie_dma_wr_desc_seq_simple seq  = pcie_dma_wr_desc_seq_simple::type_id::create("wr_seq");
      bit [63:0]                  addr = {32'h1, 20'(next_page++), 12'($urandom_range(4095, 0))};
      int unsigned                ram_address = slot * 4096 + $urandom_range(31, 0);
      int unsigned                length      = $urandom_range(2048, 256);

      if (!seq.randomize() with {
            item.pcie_addr == local::addr;
            item.ram_addr  == local::ram_address;
            item.len       == local::length;
            item.tag       == local::index;
            item.ram_sel   == 0;
          }) begin
        `uvm_fatal("RANDOMIZE_ERROR", "Could not randomize the write sequence")
      end

      env.scoreboard.preload_ram(seq.item.ram_addr, seq.item.len);

      seq.start(env.wr_desc_agent.sequencer);
    endtask

    // Reads use the RAM slots 0..7 and writes use 8..15, so they never overlap
    protected virtual task run_traffic();
      fork
        for (int i = 0; (i < 8) && !stop_traffic; i++) begin
          send_read(i, i);

          if (!stop_traffic) num_sent++;
        end

        for (int i = 0; (i < 8) && !stop_traffic; i++) begin
          send_write(i, 8 + i);

          if (!stop_traffic) num_sent++;
        end
      join
    endtask

    protected virtual task apply_reset();
      pcie_dma_rd_desc_vif vif = env.rd_desc_agent.agent_config.get_vif();

      @(posedge vif.clk);
      vif.rst <= 1;

      repeat (10) @(posedge vif.clk);

      vif.rst <= 0;
    endtask

    // One clean read and one clean write must work after the reset
    protected virtual task check_recovery();
      pcie_dma_rd_desc_item_mon rd_result;
      pcie_dma_wr_desc_item_mon wr_result;

      send_read(200, 0);
      rd_status_fifo.get(rd_result);

      send_write(201, 8);
      wr_status_fifo.get(wr_result);
    endtask

    protected virtual task run_scenario();
      pcie_dma_rd_desc_vif vif = env.rd_desc_agent.agent_config.get_vif();

      env.rd_desc_agent.agent_config.wait_reset_end();

      for (int round = 1; round <= 5; round++) begin
        int unsigned wait_cycles = $urandom_range(200, 20);

        stop_traffic = 0;
        num_sent     = 0;

        rd_status_fifo.flush();
        wr_status_fifo.flush();

        fork
          run_traffic();
          begin
            // Count from the moment the DUT accepts the first descriptor
            wait (num_sent > 0);
            repeat (wait_cycles) @(posedge vif.clk);

            stop_traffic = 1;

            `uvm_info("RESET_TEST", $sformatf("Round %0d: reset with %0d descriptors in flight", round,
                      int'(num_sent) - rd_status_fifo.used() - wr_status_fifo.used()), UVM_LOW)

            apply_reset();
          end
        join

        rd_status_fifo.flush();
        wr_status_fifo.flush();

        check_recovery();

        `uvm_info("RESET_TEST", $sformatf("Round %0d: the DUT recovered", round), UVM_LOW)
      end
    endtask

    virtual task run_phase(uvm_phase phase);
      phase.raise_objection(this, "TEST_DONE");

      fork
        run_scenario();
        begin
          #2ms;

          `uvm_fatal("TIMEOUT", "The reset test is stuck")
        end
      join_any

      disable fork;

      phase.drop_objection(this, "TEST_DONE");
    endtask

  endclass

`endif
