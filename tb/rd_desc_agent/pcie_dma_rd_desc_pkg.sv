
`ifndef PCIE_DMA_RD_DESC_PKG_SV
  `define PCIE_DMA_RD_DESC_PKG_SV

  `include "uvm_macros.svh"
  `include "pcie_dma_rd_desc_if.sv"

  package pcie_dma_rd_desc_pkg;
    import uvm_pkg::*;

   `include "pcie_dma_rd_desc_types.sv"
   `include "pcie_dma_rd_desc_item_base.sv"
   `include "pcie_dma_rd_desc_item_drv.sv"
   `include "pcie_dma_rd_desc_item_mon.sv"
   `include "pcie_dma_rd_desc_agent_config.sv"
   `include "pcie_dma_rd_desc_sequencer.sv"
   `include "pcie_dma_rd_desc_driver.sv"
   `include "pcie_dma_rd_desc_monitor.sv"
   `include "pcie_dma_rd_desc_agent.sv"

   `include "pcie_dma_rd_desc_seq_base.sv"
   `include "pcie_dma_rd_desc_seq_simple.sv"
 

  endpackage

`endif