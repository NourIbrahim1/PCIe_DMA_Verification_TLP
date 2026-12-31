
`ifndef PCIE_DMA_PKG_SV
  `define PCIE_DMA_PKG_SV

`include "uvm_macros.svh"
`include "pcie_dma_rd_desc_pkg.sv"
`include "pcie_dma_wr_desc_pkg.sv"
`include "pcie_dma_host_pkg.sv"

package pcie_dma_pkg;

import uvm_pkg::*;
import pcie_dma_rd_desc_pkg::*;
import pcie_dma_wr_desc_pkg::*;
import pcie_dma_host_pkg::*;

 `include "pcie_dma_model.sv"
 `include "pcie_dma_scoreboard.sv"
 `include "pcie_dma_coverage.sv"
 `include "pcie_dma_env.sv"


endpackage


`endif