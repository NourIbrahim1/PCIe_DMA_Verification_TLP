
// Description: Reference model of the PCIe DMA. It predicts the content of the
//              internal RAM (after reads) and of the host memory (after writes).
`ifndef PCIE_DMA_MODEL_SV
  `define PCIE_DMA_MODEL_SV

  // Create the classes uvm_analysis_imp_rd_desc and uvm_analysis_imp_wr_desc,
  // whose input functions are write_rd_desc() and write_wr_desc().
  `uvm_analysis_imp_decl(_rd_desc)
  `uvm_analysis_imp_decl(_wr_desc)

  class pcie_dma_model extends uvm_component;

    // Memory of the host (the env gives it): the source of the data of every read
    pcie_dma_host_memory host_memory;

    // Predicted content of the internal RAM: one byte per entry, indexed by the RAM address.
    // A byte that was never written is not in the array (the RAM starts with zeros).
    protected bit [7:0] ram_image[pcie_dma_ram_addr_t];

    // Predicted content of the host memory for the bytes written by the DUT
    protected bit [7:0] host_image[pcie_dma_host_addr_t];

    // Inputs: every complete descriptor (descriptor + status) from the monitors
    uvm_analysis_imp_rd_desc#(pcie_dma_rd_desc_item_mon, pcie_dma_model) rd_desc_imp;
    uvm_analysis_imp_wr_desc#(pcie_dma_wr_desc_item_mon, pcie_dma_model) wr_desc_imp;

    // Outputs: the descriptors, sent to the scoreboard after the model applied them
    uvm_analysis_port#(pcie_dma_rd_desc_item_mon) rd_done_port;
    uvm_analysis_port#(pcie_dma_wr_desc_item_mon) wr_done_port;

    // Register the class in the UVM factory
    `uvm_component_utils(pcie_dma_model)

    function new(string name = "pcie_dma_model", uvm_component parent = null);
      super.new(name, parent);

      rd_desc_imp  = new("rd_desc_imp", this);
      wr_desc_imp  = new("wr_desc_imp", this);
      rd_done_port = new("rd_done_port", this);
      wr_done_port = new("wr_done_port", this);
    endfunction

    // A read descriptor finished: copy the bytes from the host memory to the RAM image
    virtual function void write_rd_desc(pcie_dma_rd_desc_item_mon item);

      // A failed descriptor has no data to predict
      if (item.status == DMA_ERROR_NONE) begin
        pcie_dma_host_memory::Byte_q_t bytes;

        bytes = host_memory.read_list_of_bytes(item.pcie_addr, item.len);

        // The RAM address is 16 bits, so it wraps around at 64 KB (like the DUT)
        foreach (bytes[i]) begin
          ram_image[pcie_dma_ram_addr_t'(item.ram_addr + i)] = bytes[i];
        end
      end

      rd_done_port.write(item);
    endfunction

    // A write descriptor finished: copy the bytes of the RAM image to the host image
    virtual function void write_wr_desc(pcie_dma_wr_desc_item_mon item);

      if (item.status == DMA_ERROR_NONE) begin
        for (int unsigned i = 0; i < item.len; i++) begin
          pcie_dma_host_addr_t addr = item.pcie_addr + i;

          if (item.imm_en) begin
            host_image[addr] = item.imm[8*i +: 8];
          end
          else begin
            host_image[addr] = get_expected_byte(pcie_dma_ram_addr_t'(item.ram_addr + i));
          end
        end
      end

      wr_done_port.write(item);
    endfunction

    // Tell the model that a byte of the RAM was loaded by the testbench (a preload)
    virtual function void set_ram_byte(pcie_dma_ram_addr_t addr, bit [7:0] data);
      ram_image[addr] = data;
    endfunction

    // Expected value of one byte of the RAM
    virtual function bit [7:0] get_expected_byte(pcie_dma_ram_addr_t addr);
      if (ram_image.exists(addr)) begin
        return ram_image[addr];
      end

      return 8'h00;
    endfunction

    // Expected value of one byte of the host memory (valid only if it was predicted)
    virtual function bit [7:0] get_expected_host_byte(pcie_dma_host_addr_t addr);
      return host_image[addr];
    endfunction

     // Tells if some descriptor asked the DUT to write this host byte
    virtual function bit has_expected_host_byte(pcie_dma_host_addr_t addr);
      return host_image.exists(addr);
    endfunction

    // The RAM and the host memory are not cleared by the reset of the DUT,
    // so the images stay as they are
    virtual function void handle_reset(uvm_phase phase);
    endfunction

  endclass

`endif
