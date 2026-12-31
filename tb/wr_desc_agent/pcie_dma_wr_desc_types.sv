///////////////////////////////////////////////////////////////////////////////
// File:        pcie_dma_wr_desc_types.sv
// Author:      Nour Ibrahim
// Date:        2026-12-18
// Description: Types of the DMA write descriptor agent. The address, length and
//              tag types are the ones of the read descriptor package.
///////////////////////////////////////////////////////////////////////////////
`ifndef PCIE_DMA_WR_DESC_TYPES_SV
  `define PCIE_DMA_WR_DESC_TYPES_SV

  //Virtual interface type
  typedef virtual pcie_dma_wr_desc_if pcie_dma_wr_desc_vif;
  typedef bit [`PCIE_DMA_IMM_WIDTH-1:0] pcie_dma_imm_t;

`endif
