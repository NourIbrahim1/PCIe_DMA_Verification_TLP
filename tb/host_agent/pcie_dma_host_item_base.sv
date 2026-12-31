 
`ifndef PCIE_DMA_HOST_ITEM_BASE_SV
  `define PCIE_DMA_HOST_ITEM_BASE_SV

class pcie_dma_host_item_base extends uvm_sequence_item;

    //ID of the device that sent the request (the DUT)
    rand pcie_dma_id_t requester_id;

    //Tag that links a completion with its request
    rand pcie_dma_tlp_tag_t tag;

    //Length of the TLP in dwords
    rand pcie_dma_tlp_len_dw_t length_dw;

    //Payload of the TLP, one dword per entry (not random: it comes from the memory)
    bit [31:0] data[$];

    `uvm_object_utils(pcie_dma_host_item_base)

    function new(string name = "pcie_dma_host_item_base");
      super.new(name);
    endfunction

    virtual function string convert2string();
      string result = $sformatf("requester_id: 0x%0x, tag: %0d, length_dw: %0d, data_dwords: %0d",
                                requester_id, tag, length_dw, data.size());

      return result;
    endfunction

endclass

`endif