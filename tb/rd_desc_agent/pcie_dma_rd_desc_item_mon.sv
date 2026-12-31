
`ifndef PCIE_DMA_RD_DESC_ITEM_MON_SV
  `define PCIE_DMA_RD_DESC_ITEM_MON_SV

  class pcie_dma_rd_desc_item_mon extends pcie_dma_rd_desc_item_base;

    //Error code received in the status
    pcie_dma_status_t status;

    `uvm_object_utils(pcie_dma_rd_desc_item_mon)

    function new(string name = "pcie_dma_rd_desc_item_mon");
      super.new(name);
    endfunction

    virtual function string convert2string();
      string result = super.convert2string();

      result = $sformatf("%0s, status: %0s", result, status.name());

      return result;
    endfunction

  endclass

`endif