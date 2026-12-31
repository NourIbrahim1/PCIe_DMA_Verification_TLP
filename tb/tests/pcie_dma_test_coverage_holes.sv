
// Description: Directed descriptors that hit the cases the random tests miss
`ifndef PCIE_DMA_TEST_COVERAGE_HOLES_SV
  `define PCIE_DMA_TEST_COVERAGE_HOLES_SV

  class pcie_dma_test_coverage_holes extends pcie_dma_test_base;

    // One directed case
    typedef struct {
      int unsigned len;
      bit [11:0]   page_offset;
      bit [31:0]   upper_addr;
    } case_t;

    uvm_tlm_analysis_fifo#(pcie_dma_rd_desc_item_mon) rd_status_fifo;
    uvm_tlm_analysis_fifo#(pcie_dma_wr_desc_item_mon) wr_status_fifo;

    `uvm_component_utils(pcie_dma_test_coverage_holes)

    function new(string name = "pcie_dma_test_coverage_holes", uvm_component parent = null);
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

    // Fill the list of cases, the same list is used for reads and writes
    protected virtual function void build_cases(ref case_t cases[$]);
      int unsigned lengths[] = '{1, 2, 3, 4, 300, 1500, 3000, 4096};

      // Every start offset with every end offset inside a dword
      for (int start = 0; start < 4; start++) begin
        for (int stop = 0; stop < 4; stop++) begin
          cases.push_back('{64 + ((stop - start + 4) % 4), 12'(start), 0});
        end
      end

      // One length for every length bin
      foreach (lengths[i]) begin
        cases.push_back('{lengths[i], 0, 0});
      end

      // Cross the 4KB boundary, with a 3DW and with a 4DW header
      cases.push_back('{256, 12'hFC0, 0});
      cases.push_back('{256, 12'hFC0, 1});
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

    // Send one write and wait for its status
    protected virtual task send_write(int unsigned index, bit [63:0] addr, int unsigned ram_address, int unsigned length);
      pcie_dma_wr_desc_item_mon   result;
      pcie_dma_wr_desc_seq_simple seq = pcie_dma_wr_desc_seq_simple::type_id::create("wr_seq");

      if (!seq.randomize() with {
            item.pcie_addr == local::addr;
            item.ram_addr  == local::ram_address;
            item.len       == local::length;
            item.tag       == local::index;
            item.ram_sel   == 0;
          }) begin
        `uvm_fatal("RANDOMIZE_ERROR", "Could not randomize the write sequence")
      end

      // The DUT writes what is in the RAM, so we fill that part first
      env.scoreboard.preload_ram(seq.item.ram_addr, seq.item.len);

      seq.start(env.wr_desc_agent.sequencer);
      wr_status_fifo.get(result);
    endtask

    virtual task run_phase(uvm_phase phase);
      case_t cases[$];

      phase.raise_objection(this, "TEST_DONE");

      env.rd_desc_agent.agent_config.wait_reset_end();

      build_cases(cases);

      fork
        begin
          foreach (cases[i]) begin
            // Each case has its own 4KB slot (16 slots) and its own host pages
            int unsigned slot    = i % 16;
            int unsigned ram_off = (cases[i].len + 31 <= 4096) ? ((i * 7) % 32) : 0;
            int unsigned ram_at  = slot * 4096 + ram_off;
            bit [63:0]   rd_addr = {cases[i].upper_addr, 20'(32'h100 + 2 * i), cases[i].page_offset};
            bit [63:0]   wr_addr = {cases[i].upper_addr, 20'(32'h200 + 2 * i), cases[i].page_offset};

            `uvm_info("DEBUG", $sformatf("Case %0d of %0d: len %0d", i + 1, cases.size(), cases[i].len), UVM_LOW)

            send_read(i, rd_addr, ram_at, cases[i].len);
            send_write(i, wr_addr, ram_at, cases[i].len);
          end
        end
        begin
          #2ms;

          `uvm_fatal("TIMEOUT", "Not all the statuses arrived")
        end
      join_any

      disable fork;

      phase.drop_objection(this, "TEST_DONE");
    endtask

  endclass

`endif