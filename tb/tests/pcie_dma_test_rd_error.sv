
// Description: Bad completions, the DUT must report the matching status error
`ifndef PCIE_DMA_TEST_RD_ERROR_SV
  `define PCIE_DMA_TEST_RD_ERROR_SV

  class pcie_dma_test_rd_error extends pcie_dma_test_base;

    // One kind of bad completion and the status that the DUT must report
    typedef struct {
      pcie_dma_cpl_status_t cpl_status;
      pcie_dma_cpl_error_t  cpl_error;
      pcie_dma_status_t     expected;
    } error_case_t;

    uvm_tlm_analysis_fifo#(pcie_dma_rd_desc_item_mon) rd_status_fifo;

    `uvm_component_utils(pcie_dma_test_rd_error)

    function new(string name = "pcie_dma_test_rd_error", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);

      rd_status_fifo = new("rd_status_fifo", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);

      env.rd_desc_agent.monitor.output_port.connect(rd_status_fifo.analysis_export);
    endfunction

    // Send one read and wait for its status
    protected virtual task send_read(int unsigned index, bit [63:0] addr, int unsigned ram_address, int unsigned length);
      pcie_dma_rd_desc_item_mon   result;
      pcie_dma_rd_desc_seq_simple seq = pcie_dma_rd_desc_seq_simple::type_id::create("rd_seq");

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
      rd_status_fifo.get(result);
    endtask

    protected virtual task run_scenario();
      error_case_t cases[$];

      cases.push_back('{PCIE_DMA_CPL_STATUS_UR, PCIE_DMA_CPL_ERROR_NONE,     DMA_ERROR_PCIE_CPL_STATUS_UR});
      cases.push_back('{PCIE_DMA_CPL_STATUS_CA, PCIE_DMA_CPL_ERROR_NONE,     DMA_ERROR_PCIE_CPL_STATUS_CA});
      cases.push_back('{PCIE_DMA_CPL_STATUS_SC, PCIE_DMA_CPL_ERROR_POISONED, DMA_ERROR_PCIE_CPL_POISONED});
      cases.push_back('{PCIE_DMA_CPL_STATUS_SC, PCIE_DMA_CPL_ERROR_TIMEOUT,  DMA_ERROR_TIMEOUT});
      cases.push_back('{PCIE_DMA_CPL_STATUS_SC, PCIE_DMA_CPL_ERROR_FLR,      DMA_ERROR_PCIE_FLR});

      env.rd_desc_agent.agent_config.wait_reset_end();

      foreach (cases[i]) begin
        `uvm_info("ERROR_TEST", $sformatf("Case %0d: expect %0s", i + 1, cases[i].expected.name()), UVM_LOW)

        // Arm the responder and tell the scoreboard what to expect
        env.host_agent.agent_config.inject_status    = cases[i].cpl_status;
        env.host_agent.agent_config.inject_error     = cases[i].cpl_error;
        env.host_agent.agent_config.inject_cpl_error = 1;
        env.scoreboard.expect_rd_error(10 + i, cases[i].expected);

        // 64 aligned bytes = one request and one completion
        send_read(10 + i, 64'h1000 * (i + 1), 4096 * i, 64);

        if (env.host_agent.agent_config.inject_cpl_error) begin
          `uvm_error("ERROR_TEST", "The error was never injected")
        end

        // The DUT must still work after the error
        send_read(100 + i, 64'h10_0000 + 64'h1000 * i, 4096 * (8 + i), 256);
      end
    endtask

    virtual task run_phase(uvm_phase phase);
      phase.raise_objection(this, "TEST_DONE");

      fork
        run_scenario();
        begin
          #500us;

          `uvm_fatal("TIMEOUT", "A status never arrived")
        end
      join_any

      disable fork;

      phase.drop_objection(this, "TEST_DONE");
    endtask

  endclass

`endif