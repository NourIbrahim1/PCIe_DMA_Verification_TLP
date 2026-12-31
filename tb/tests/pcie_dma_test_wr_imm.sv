
// Description: Immediate writes mixed with normal writes
`ifndef PCIE_DMA_TEST_WR_IMM_SV
  `define PCIE_DMA_TEST_WR_IMM_SV

  class pcie_dma_test_wr_imm extends pcie_dma_test_base;

    uvm_tlm_analysis_fifo#(pcie_dma_wr_desc_item_mon) wr_status_fifo;

    `uvm_component_utils(pcie_dma_test_wr_imm)

    function new(string name = "pcie_dma_test_wr_imm", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);

      wr_status_fifo = new("wr_status_fifo", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);

      env.wr_desc_agent.monitor.output_port.connect(wr_status_fifo.analysis_export);
    endfunction

    // Send one write (immediate or normal) and wait for its status
    protected virtual task send_write(bit is_imm, bit [63:0] addr, int unsigned length, int unsigned index);
      pcie_dma_wr_desc_item_mon   result;
      pcie_dma_wr_desc_seq_simple seq = pcie_dma_wr_desc_seq_simple::type_id::create("wr_seq");

      if (!seq.randomize() with {
            item.imm_en    == local::is_imm;
            item.pcie_addr == local::addr;
            item.len       == local::length;
            item.tag       == local::index;
            item.ram_addr  == 0;
            item.ram_sel   == 0;
          }) begin
        `uvm_fatal("RANDOMIZE_ERROR", "Could not randomize the write sequence")
      end

      seq.start(env.wr_desc_agent.sequencer);
      wr_status_fifo.get(result);
    endtask

    protected virtual task run_scenario();
      env.rd_desc_agent.agent_config.wait_reset_end();

      // The RAM holds random bytes at address 0: if the DUT reads it by mistake, the data differs
      env.scoreboard.preload_ram(0, 64);

      for (int i = 0; i < 40; i++) begin
        // 4DW header every other round, and every 8th write crosses a 4KB boundary
        bit [31:0]   upper  = i % 2;
        bit [11:0]   offset = ((i % 8) == 7) ? 12'hFFE : 12'($urandom_range(4000, 0));
        bit [63:0]   addr   = {upper, 20'(32'h100 + 2 * i), offset};
        int unsigned length = ((i % 8) == 7) ? 4 : $urandom_range(4, 1);

        send_write(1, addr, length, i);

        // A normal write after it must still take its data from the RAM
        send_write(0, addr + 64'h100_0000, 32, 100 + i);
      end
    endtask

    virtual task run_phase(uvm_phase phase);
      phase.raise_objection(this, "TEST_DONE");

      fork
        run_scenario();
        begin
          #1ms;

          `uvm_fatal("TIMEOUT", "A status never arrived")
        end
      join_any

      disable fork;

      phase.drop_objection(this, "TEST_DONE");
    endtask

  endclass

`endif