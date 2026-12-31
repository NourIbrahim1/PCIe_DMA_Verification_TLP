
`ifndef PCIE_DMA_RD_DESC_SEQ_BASE_SV
 `define PCIE_DMA_RD_DESC_SEQ_BASE_SV

class pcie_dma_rd_desc_seq_base extends uvm_sequence#(.REQ(pcie_dma_rd_desc_item_drv));

// Gives the sequence a typed pointer to its sequencer (called p_sequencer)
`uvm_declare_p_sequencer(pcie_dma_rd_desc_sequencer)

`uvm_object_utils(pcie_dma_rd_desc_seq_base)

function new(string name = "pcie_dma_rd_desc_seq_base");
super.new(name);
endfunction

endclass
`endif