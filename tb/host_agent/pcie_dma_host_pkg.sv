
`ifndef PCIE_DMA_HOST_PKG_SV
  `define PCIE_DMA_HOST_PKG_SV

`include "uvm_macros.svh"

`include "pcie_dma_host_if.sv"

package pcie_dma_host_pkg;
 import uvm_pkg::*;

    `include "pcie_dma_host_types.sv"
    `include "pcie_dma_host_item_base.sv"
    `include "pcie_dma_host_item_drv.sv"
    `include "pcie_dma_host_item_mon.sv"
    `include "pcie_dma_host_memory.sv"
    `include "pcie_dma_host_write_handler.sv"
    `include "pcie_dma_host_agent_config.sv"
    `include "pcie_dma_host_sequencer.sv"
    `include "pcie_dma_host_sequence_base.sv"
    `include "pcie_dma_host_sequence_responder.sv"
    `include "pcie_dma_host_driver.sv"
    `include "pcie_dma_host_monitor.sv"
    `include "pcie_dma_host_agent.sv"

endpackage

`endif
