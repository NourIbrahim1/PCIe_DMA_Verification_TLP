
`ifndef PCIE_DMA_HOST_ITEM_MON_SV
  `define PCIE_DMA_HOST_ITEM_MON_SV


  // Description: Item collected by the host monitor: a TLP sent by the DUT.
  class pcie_dma_host_item_mon extends pcie_dma_host_item_base;
  
  //Raw fields of the first dword of the header, exactly as the DUT sent them
    pcie_dma_tlp_fmt_t fmt;
   
     //Read or write: decoded by the monitor from fmt, never set by hand
    pcie_dma_tlp_type_t tlp_type;

    //Address in the host memory
    pcie_dma_host_addr_t address;

    //Byte enables of the first and the last dword
    bit [3:0] first_be;
    bit [3:0] last_be;

    `uvm_object_utils(pcie_dma_host_item_mon)

    function new(string name = "");
      super.new(name);
    endfunction

    virtual function string convert2string();
      string result = super.convert2string();

      result = $sformatf("%0s, fmt: %0s, type: %0s, address: 0x%0x, first_be: 0x%0x, last_be: 0x%0x",
                         result, fmt.name(), tlp_type.name(), address, first_be, last_be);

      return result;
    endfunction

  endclass

`endif