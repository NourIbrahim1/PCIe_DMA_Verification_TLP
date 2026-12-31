
// Description: Scoreboard of the PCIe DMA. One scoreboard for both directions:
//              read:  real RAM (backdoor) against the prediction of the model.
//              write: real host memory against the prediction of the model.
`ifndef PCIE_DMA_SCOREBOARD_SV
  `define PCIE_DMA_SCOREBOARD_SV

  // Create the classes uvm_analysis_imp_rd_done and uvm_analysis_imp_wr_done,
  // whose input functions are write_rd_done() and write_wr_done().
  `uvm_analysis_imp_decl(_rd_done)
  `uvm_analysis_imp_decl(_wr_done)

  class pcie_dma_scoreboard extends uvm_scoreboard;

    // The reference model (the env gives it)
    pcie_dma_model model;

    // The memory of the host (the env gives it): the actual data of the write checks
    pcie_dma_host_memory host_memory;

    // Source of the written addresses (the env gives it)
    pcie_dma_host_write_handler write_handler;

    // Counters of the end of test checks
    protected int unsigned extra_host_bytes;
    protected int unsigned ram_bytes_bad_at_end;

    // Total bytes that all the finished write descriptors should have written
    protected int unsigned wr_bytes_expected;

    // The real run phase of this test, used for the objections
    protected uvm_phase run_ph;

    // Triggered at reset, to cancel the write checks that are still waiting
    protected event reset_ev;

    // Status that the test expects for a tag, when it injects an error
    protected pcie_dma_status_t expected_rd_status[pcie_dma_tag_t];
    protected int unsigned      expected_errors_seen;

    // Hierarchical path of the RAM model inside the testbench (used by the backdoor)
    string ram_path = "testbench.ram";

    // Inputs: the descriptors that the model already applied
    uvm_analysis_imp_rd_done#(pcie_dma_rd_desc_item_mon, pcie_dma_scoreboard) rd_done_imp;
    uvm_analysis_imp_wr_done#(pcie_dma_wr_desc_item_mon, pcie_dma_scoreboard) wr_done_imp;

    // Counters for the final report
    protected int unsigned rd_descriptors_checked;
    protected int unsigned rd_bytes_ok;
    protected int unsigned rd_bytes_bad;
    protected int unsigned wr_descriptors_checked;
    protected int unsigned wr_bytes_ok;
    protected int unsigned wr_bytes_bad;

    // Register the class in the UVM factory
    `uvm_component_utils(pcie_dma_scoreboard)

    function new(string name = "pcie_dma_scoreboard", uvm_component parent = null);
      super.new(name, parent);

      rd_done_imp = new("rd_done_imp", this);
      wr_done_imp = new("wr_done_imp", this);
    endfunction

    // Keep the handle, because write_wr_done does not get a phase
    virtual task run_phase(uvm_phase phase);
      run_ph = phase;
    endtask

    virtual function void expect_rd_error(pcie_dma_tag_t tag, pcie_dma_status_t status);
      expected_rd_status[tag] = status;
    endfunction

    virtual function void write_rd_done(pcie_dma_rd_desc_item_mon item);
      check_read(item);
    endfunction

   // The status can arrive before the last TLP is accepted, so do not compare yet
    virtual function void write_wr_done(pcie_dma_wr_desc_item_mon item);

      if (item.status == DMA_ERROR_NONE) begin
        wr_bytes_expected += item.len;
      end

      // Keep the test alive until this check is done
      run_ph.raise_objection(this, "Write check pending");

      fork
        check_write_when_sent(item, wr_bytes_expected);
      join_none
    endfunction

    protected virtual task check_write_when_sent(pcie_dma_wr_desc_item_mon item, int unsigned target);
      bit aborted = 0;

      // Wait for the data, a reset or a timeout, whatever comes first
      fork
        wait (write_handler.bytes_received >= target);
        begin
          @(reset_ev);
          aborted = 1;
        end
        begin
          #10us;

          `uvm_error("WR_TIMEOUT", $sformatf("The write data never fully arrived: %0s", item.convert2string()))
        end
      join_any

      disable fork;

      // A descriptor cut by a reset has nothing to compare
      if (!aborted) begin
        check_write(item);
      end

      run_ph.drop_objection(this, "Write check pending");
    endtask

    // Path of one row of one segment of the RAM model.
    // The RAM is 2 segments of 32 bytes in one row:
    //   addr[15:6] = row, addr[5] = segment, addr[4:0] = byte inside the segment
    protected virtual function string ram_row_path(pcie_dma_ram_addr_t addr);
      int row = addr[15:6];
      int seg = addr[5];

      return $sformatf("%0s.genblk1[%0d].mem_reg[%0d]", ram_path, seg, row);
    endfunction

    // Read one byte of the real RAM with a backdoor (no clock, no DUT involved)
    protected virtual function bit [7:0] read_ram_byte(pcie_dma_ram_addr_t addr);
      uvm_hdl_data_t value;
      int byte_idx = addr[4:0];
      string path  = ram_row_path(addr);

      if (!uvm_hdl_read(path, value)) begin
        `uvm_fatal("BACKDOOR", $sformatf("Could not read the RAM through the path: %0s", path))
      end

      return value[8*byte_idx +: 8];
    endfunction

    // Write one byte of the real RAM with a backdoor: read the row, change the byte,
    // and deposit the row again
    protected virtual function void write_ram_byte(pcie_dma_ram_addr_t addr, bit [7:0] data);
      uvm_hdl_data_t value;
      int byte_idx = addr[4:0];
      string path  = ram_row_path(addr);

      if (!uvm_hdl_read(path, value)) begin
        `uvm_fatal("BACKDOOR", $sformatf("Could not read the RAM through the path: %0s", path))
      end

      value[8*byte_idx +: 8] = data;

      if (!uvm_hdl_deposit(path, value)) begin
        `uvm_fatal("BACKDOOR", $sformatf("Could not write the RAM through the path: %0s", path))
      end
    endfunction

    // Fill a part of the RAM with random bytes, and tell the model.
    // The tests call it before a write descriptor, so the DUT has data to write.
    virtual function void preload_ram(pcie_dma_ram_addr_t addr, int unsigned len);
      for (int unsigned i = 0; i < len; i++) begin
        pcie_dma_ram_addr_t a = addr + i;
        bit [7:0] data        = $urandom_range(255, 0);

        write_ram_byte(a, data);
        model.set_ram_byte(a, data);
      end
    endfunction

    // Read descriptor: expected (model) against actual (RAM)
    protected virtual function void check_read(pcie_dma_rd_desc_item_mon item);
      int unsigned bad = 0;

      // Normally no error is expected, unless the test said so
      pcie_dma_status_t expected_status = DMA_ERROR_NONE;

      if (expected_rd_status.exists(item.tag)) begin
        expected_status = expected_rd_status[item.tag];
        expected_rd_status.delete(item.tag);
      end

      if (item.status != expected_status) begin
        `uvm_error("RD_CHECK", $sformatf("Wrong status, expected %0s: %0s", expected_status.name(), item.convert2string()))
        return;
      end

      // A failed descriptor has no data to compare
      if (expected_status != DMA_ERROR_NONE) begin
        expected_errors_seen++;
        `uvm_info("RD_CHECK", $sformatf("OK: the DUT reported the expected error. %0s", item.convert2string()), UVM_LOW)
        return;
      end

      rd_descriptors_checked++;

      for (int unsigned i = 0; i < item.len; i++) begin
        pcie_dma_ram_addr_t addr = item.ram_addr + i;
        bit [7:0] expected       = model.get_expected_byte(addr);
        bit [7:0] actual         = read_ram_byte(addr);

        if (expected === actual) begin
          rd_bytes_ok++;
        end
        else begin
          rd_bytes_bad++;
          bad++;

          // Report only the first mismatch of the descriptor, to keep the log short
          if (bad == 1) begin
            `uvm_error("RD_MISMATCH", $sformatf("First mismatch at RAM address 0x%0x (byte %0d of the descriptor): expected 0x%0x, actual 0x%0x. Descriptor: %0s",
                                                addr, i, expected, actual, item.convert2string()))
          end
        end
      end

      if (bad == 0) begin
        `uvm_info("RD_CHECK", $sformatf("OK: %0d bytes match. %0s", item.len, item.convert2string()), UVM_LOW)
      end
      else begin
        `uvm_info("RD_CHECK", $sformatf("FAILED: %0d of %0d bytes do not match", bad, item.len), UVM_LOW)
      end
    endfunction

    // Write descriptor: expected (model) against actual (host memory)
    protected virtual function void check_write(pcie_dma_wr_desc_item_mon item);
      int unsigned bad = 0;

      if (item.status != DMA_ERROR_NONE) begin
        `uvm_error("WR_CHECK", $sformatf("The DUT reported an error: %0s", item.convert2string()))

        return;
      end

      wr_descriptors_checked++;

      for (int unsigned i = 0; i < item.len; i++) begin
        pcie_dma_host_addr_t addr = item.pcie_addr + i;
        bit [7:0] expected        = model.get_expected_host_byte(addr);
        bit [7:0] actual          = host_memory.read_one_byte(addr);

        if (expected === actual) begin
          wr_bytes_ok++;
        end
        else begin
          wr_bytes_bad++;
          bad++;

          if (bad == 1) begin
            `uvm_error("WR_MISMATCH", $sformatf("First mismatch at host address 0x%0x (byte %0d of the descriptor): expected 0x%0x, actual 0x%0x. Descriptor: %0s",
                                                addr, i, expected, actual, item.convert2string()))
          end
        end
      end

      if (bad == 0) begin
        `uvm_info("WR_CHECK", $sformatf("OK: %0d bytes match. %0s", item.len, item.convert2string()), UVM_LOW)
      end
      else begin
        `uvm_info("WR_CHECK", $sformatf("FAILED: %0d of %0d bytes do not match", bad, item.len), UVM_LOW)
      end
    endfunction

   // Forget everything that belongs to the descriptors cut by the reset
    virtual function void handle_reset(uvm_phase phase);
      -> reset_ev;

      wr_bytes_expected            = 0;
      write_handler.bytes_received = 0;
      write_handler.written_addresses.delete();
    endfunction

    // A cut read leaves the RAM half written, so copy the real RAM into the model
    virtual function void resync_ram();
      uvm_hdl_data_t value;

      for (int unsigned base = 0; base < 2**`PCIE_DMA_RAM_ADDR_WIDTH; base += 32) begin
        string path = ram_row_path(base);

        if (!uvm_hdl_read(path, value)) begin
          `uvm_fatal("BACKDOOR", $sformatf("Could not read the RAM through the path: %0s", path))
        end

        for (int unsigned i = 0; i < 32; i++) begin
          model.set_ram_byte(base + i, value[8*i +: 8]);
        end
      end
    endfunction

    // A byte written without being predicted means the DUT wrote too much
    protected virtual function void check_extra_host_writes();
      foreach (write_handler.written_addresses[addr]) begin
        if (!model.has_expected_host_byte(addr)) begin
          extra_host_bytes++;

          // Report only the first one, to keep the log short
          if (extra_host_bytes == 1) begin
            `uvm_error("EXTRA_WRITE", $sformatf("The DUT wrote a host byte that no descriptor asked for, first address: 0x%0x", addr))
          end
        end
      end
    endfunction

    // Compare the whole RAM, to catch writes outside the descriptor ranges
    protected virtual function void check_full_ram();
      uvm_hdl_data_t value;

      // One backdoor read gives 32 bytes, which is faster than byte by byte
      for (int unsigned base = 0; base < 2**`PCIE_DMA_RAM_ADDR_WIDTH; base += 32) begin
        string path = ram_row_path(base);

        if (!uvm_hdl_read(path, value)) begin
          `uvm_fatal("BACKDOOR", $sformatf("Could not read the RAM through the path: %0s", path))
        end

        // Check every byte of this part against the model
        for (int unsigned i = 0; i < 32; i++) begin
          if (value[8*i +: 8] !== model.get_expected_byte(base + i)) begin
            ram_bytes_bad_at_end++;

            if (ram_bytes_bad_at_end == 1) begin
              `uvm_error("RAM_FINAL", $sformatf("RAM differs from the model at the end of the test, first address: 0x%0x", base + i))
            end
          end
        end
      end
    endfunction

    // These checks need the whole test to be finished
    virtual function void check_phase(uvm_phase phase);
      super.check_phase(phase);

      check_extra_host_writes();
      check_full_ram();
    endfunction

    // Final report
    virtual function void report_phase(uvm_phase phase);
      super.report_phase(phase);

      `uvm_info("SCOREBOARD", $sformatf("Read descriptors checked: %0d, bytes OK: %0d, bytes with mismatch: %0d",
                                        rd_descriptors_checked, rd_bytes_ok, rd_bytes_bad), UVM_LOW)

      `uvm_info("SCOREBOARD", $sformatf("Write descriptors checked: %0d, bytes OK: %0d, bytes with mismatch: %0d",
                                        wr_descriptors_checked, wr_bytes_ok, wr_bytes_bad), UVM_LOW)

      // Result of the end of test checks
      `uvm_info("SCOREBOARD", $sformatf("Extra host bytes: %0d, RAM bytes wrong at the end: %0d",
                                        extra_host_bytes, ram_bytes_bad_at_end), UVM_LOW)

      `uvm_info("SCOREBOARD", $sformatf("Expected errors seen: %0d", expected_errors_seen), UVM_LOW)
    endfunction

  endclass

`endif