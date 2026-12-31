
`ifndef PCIE_DMA_TEST_PKG_SV
  `define PCIE_DMA_TEST_PKG_SV

`include "uvm_macros.svh"
`include "pcie_dma_pkg.sv"

package pcie_dma_test_pkg;

import uvm_pkg::*;
import pcie_dma_rd_desc_pkg::*;
import pcie_dma_wr_desc_pkg::*;
import pcie_dma_host_pkg::*;
import pcie_dma_pkg::*;

`include "pcie_dma_test_base.sv"

`include "pcie_dma_test_rd_desc_simple.sv"
`include "pcie_dma_test_rd_desc_random.sv"

`include "pcie_dma_test_wr_desc_simple.sv"
`include "pcie_dma_test_wr_desc_random.sv"

`include "pcie_dma_test_coverage_holes.sv"
`include "pcie_dma_test_reset.sv"

`include "pcie_dma_test_rd_error.sv"

`include "pcie_dma_test_rd_reorder.sv"

`include "pcie_dma_test_wr_imm.sv"


endpackage

`endif