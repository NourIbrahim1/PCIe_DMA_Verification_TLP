
`ifndef PCIE_DMA_RD_DESC_ITEM_BASE_SV
  `define PCIE_DMA_RD_DESC_ITEM_BASE_SV

  class pcie_dma_rd_desc_item_base extends uvm_sequence_item;

    //Source address in the host memory
    rand pcie_dma_pcie_addr_t pcie_addr;

    //Selected RAM
    rand pcie_dma_ram_sel_t ram_sel;

    //Destination address in the internal RAM
    rand pcie_dma_ram_addr_t ram_addr;

    //Number of bytes to read
    rand pcie_dma_len_t len;

    //Tag of the transfer
    rand pcie_dma_tag_t tag;

    `uvm_object_utils(pcie_dma_rd_desc_item_base)

    function new(string name = "pcie_dma_rd_desc_item_base");
      super.new(name);
    endfunction

    virtual function string convert2string();
      string result = $sformatf("pcie_addr: 0x%0x, ram_sel: %0d, ram_addr: 0x%0x, len: %0d, tag: %0d",
                                pcie_addr, ram_sel, ram_addr, len, tag);

      return result;
    endfunction

  endclass

`endif