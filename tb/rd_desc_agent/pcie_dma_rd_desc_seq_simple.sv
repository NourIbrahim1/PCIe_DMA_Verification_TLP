
`ifndef PCIE_DMA_RD_DESC_SEQ_SIMPLE_SV
 `define PCIE_DMA_RD_DESC_SEQ_SIMPLE_SV

class pcie_dma_rd_desc_seq_simple extends pcie_dma_rd_desc_seq_base;

// It is rand so that the test can randomize it with its own constraints.
rand pcie_dma_rd_desc_item_drv item;

`uvm_object_utils(pcie_dma_rd_desc_seq_simple)

function new(string name = "pcie_dma_rd_desc_seq_simple");
super.new(name);

 // A sequence is an object (it has no build_phase), so we create the item here.
// It must exist before randomize() and before start_item().
item = pcie_dma_rd_desc_item_drv::type_id::create("item");
endfunction

virtual task body();

// start_item: wait until the driver is ready for an item.
// finish_item: send the item and wait until the driver finishes driving it.
start_item(item);

finish_item(item);

endtask

endclass

`endif