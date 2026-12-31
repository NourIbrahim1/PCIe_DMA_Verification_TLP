
`ifndef PCIE_DMA_HOST_SEQUENCE_BASE_SV
  `define PCIE_DMA_HOST_SEQUENCE_BASE_SV

class pcie_dma_host_sequence_base extends uvm_sequence#(.REQ(pcie_dma_host_item_drv));

 // Typed pointer to the sequencer (p_sequencer)
 `uvm_declare_p_sequencer(pcie_dma_host_sequencer)

 // Register the class in the UVM factory
 `uvm_object_utils(pcie_dma_host_sequence_base)

 function new(string name = "pcie_dma_host_sequence_base");
  super.new(name);
 endfunction

 endclass

`endif