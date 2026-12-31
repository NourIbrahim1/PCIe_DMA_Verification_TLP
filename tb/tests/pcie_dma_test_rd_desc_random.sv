
// Description: Sends many random read descriptors and waits for all the statuses.
//              The scoreboard checks the data of every one of them.
`ifndef PCIE_DMA_TEST_RD_DESC_RANDOM_SV
  `define PCIE_DMA_TEST_RD_DESC_RANDOM_SV

  class pcie_dma_test_rd_desc_random extends pcie_dma_test_base;

    // Number of descriptors. Each one has its own 4KB slot of the RAM (64KB / 4KB = 16),
    // so two descriptors never write in the same place.
    localparam int unsigned NUM_DESCRIPTORS = 16;
    localparam int unsigned SLOT_SIZE       = 4096;

    // The complete items of the descriptor monitor arrive here
    uvm_tlm_analysis_fifo#(pcie_dma_rd_desc_item_mon) status_fifo;

    // Register the class in the UVM factory
    `uvm_component_utils(pcie_dma_test_rd_desc_random)

    function new(string name = "pcie_dma_test_rd_desc_random", uvm_component parent = null);
      super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);

      status_fifo = new("status_fifo", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
      super.connect_phase(phase);

      env.rd_desc_agent.monitor.output_port.connect(status_fifo.analysis_export);
    endfunction

    virtual task run_phase(uvm_phase phase);
      // The simulation stays alive as long as an objection is raised
      phase.raise_objection(this, "TEST_DONE");

      `uvm_info("DEBUG", "Start of the test", UVM_LOW)

      // Wait for the power-on reset to end
      env.rd_desc_agent.agent_config.wait_reset_end();

      // Send one random descriptor for every slot. seq.start() returns when the DUT
      // accepts the descriptor (not when it finishes), so many descriptors are
      // running inside the DUT at the same time.
      for (int slot = 0; slot < NUM_DESCRIPTORS; slot++) begin
        pcie_dma_rd_desc_seq_simple seq = pcie_dma_rd_desc_seq_simple::type_id::create($sformatf("seq_%0d", slot));

        if (!seq.randomize() with {
              // A different tag for every descriptor
              item.tag     == slot;
              item.ram_sel == 0;

              // Length in bytes: mostly small and medium, some large
              item.len dist { [1:64] :/ 40, [65:512] :/ 40, [513:2048] :/ 20 };

              // The whole transfer stays inside the slot of this descriptor
              item.ram_addr >= slot * SLOT_SIZE; 
              32'(item.ram_addr) + 32'(item.len) <= (slot + 1) * SLOT_SIZE;

              // Host address: 80% below 4GB (3 dwords header), 20% above (4 dwords header)
              item.pcie_addr[63:32] dist { 0 :/ 80, [1:255] :/ 20 };

              // Low bits(Page offset): often near the end of a 4KB page, so the transfer crosses the page
              item.pcie_addr[11:0]  dist { [0:4095] :/ 60, [3840:4095] :/ 40 };
            }) begin
          `uvm_fatal("RANDOMIZE_ERROR", "Could not randomize the sequence")
        end

        seq.start(env.rd_desc_agent.sequencer);
      end

      // Wait for the status of every descriptor, but not for ever
      fork
        begin
          for (int i = 0; i < NUM_DESCRIPTORS; i++) begin
            pcie_dma_rd_desc_item_mon result;

            status_fifo.get(result);

            `uvm_info("DEBUG", $sformatf("Status %0d of %0d received: %0s", i + 1, NUM_DESCRIPTORS, result.convert2string()), UVM_LOW)
          end
        end
        begin
          #2ms;

          `uvm_fatal("TIMEOUT", "Not all the statuses arrived")
        end
      join_any

      disable fork;

      `uvm_info("DEBUG", "End of the test", UVM_LOW)

      // Let the simulation finish
      phase.drop_objection(this, "TEST_DONE");
    endtask

  endclass

`endif