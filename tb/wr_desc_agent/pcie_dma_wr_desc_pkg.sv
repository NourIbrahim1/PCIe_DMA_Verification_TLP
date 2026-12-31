///////////////////////////////////////////////////////////////////////////////
// File:        pcie_dma_wr_desc_pkg.sv
// Author:      Nour Ibrahim
// Date:        2026-12-18
// Description: DMA write descriptor agent package.
///////////////////////////////////////////////////////////////////////////////
`ifndef PCIE_DMA_WR_DESC_PKG_SV
  `define PCIE_DMA_WR_DESC_PKG_SV

  `include "uvm_macros.svh"
  `include "pcie_dma_rd_desc_pkg.sv"
  `include "pcie_dma_wr_desc_if.sv"

  package pcie_dma_wr_desc_pkg;
    import uvm_pkg::*;

    // Types (address, length, tag, status) are shared with the read descriptor agent
    import pcie_dma_rd_desc_pkg::*;

    `include "pcie_dma_wr_desc_types.sv"
    `include "pcie_dma_wr_desc_item_base.sv"
    `include "pcie_dma_wr_desc_item_drv.sv"
    `include "pcie_dma_wr_desc_item_mon.sv"
    `include "pcie_dma_wr_desc_agent_config.sv"
    `include "pcie_dma_wr_desc_sequencer.sv"
    `include "pcie_dma_wr_desc_driver.sv"
    `include "pcie_dma_wr_desc_monitor.sv"
    `include "pcie_dma_wr_desc_agent.sv"

    `include "pcie_dma_wr_desc_seq_base.sv"
    `include "pcie_dma_wr_desc_seq_simple.sv"

  endpackage

`endif
