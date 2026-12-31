
`ifndef PCIE_DMA_WR_DESC_IF_SV
  `define PCIE_DMA_WR_DESC_IF_SV

  `ifndef PCIE_DMA_PCIE_ADDR_WIDTH
    `define PCIE_DMA_PCIE_ADDR_WIDTH 64
  `endif

  `ifndef PCIE_DMA_RAM_SEL_WIDTH
    `define PCIE_DMA_RAM_SEL_WIDTH 2
  `endif

  `ifndef PCIE_DMA_RAM_ADDR_WIDTH
    `define PCIE_DMA_RAM_ADDR_WIDTH 16
  `endif

  `ifndef PCIE_DMA_LEN_WIDTH
    `define PCIE_DMA_LEN_WIDTH 16
  `endif

  `ifndef PCIE_DMA_TAG_WIDTH
    `define PCIE_DMA_TAG_WIDTH 8
  `endif

  `ifndef PCIE_DMA_IMM_WIDTH
    `define PCIE_DMA_IMM_WIDTH 32
  `endif

  // Needed to report assertion failures as UVM errors
  `include "uvm_macros.svh"

  interface pcie_dma_wr_desc_if (input logic clk);

    import uvm_pkg::*;

    // Reset: driven by the testbench (and later by tests through the vif)
    logic rst;

    // Set by the agent config
    bit has_checks = 1;

    // Write descriptor: we send it, the DUT receives it
    logic [`PCIE_DMA_PCIE_ADDR_WIDTH-1:0] s_axis_write_desc_pcie_addr;
    logic [`PCIE_DMA_RAM_SEL_WIDTH-1:0]   s_axis_write_desc_ram_sel;
    logic [`PCIE_DMA_RAM_ADDR_WIDTH-1:0]  s_axis_write_desc_ram_addr;
    logic [`PCIE_DMA_LEN_WIDTH-1:0]       s_axis_write_desc_len;
    logic [`PCIE_DMA_TAG_WIDTH-1:0]       s_axis_write_desc_tag;
    logic                                 s_axis_write_desc_valid;
    logic                                 s_axis_write_desc_ready;
    logic [`PCIE_DMA_IMM_WIDTH-1:0]       s_axis_write_desc_imm;
    logic                                 s_axis_write_desc_imm_en;

    // Write descriptor status: the DUT sends it, we receive it
    logic [`PCIE_DMA_TAG_WIDTH-1:0]       m_axis_write_desc_status_tag;
    logic [3:0]                           m_axis_write_desc_status_error;
    logic                                 m_axis_write_desc_status_valid;

    // A stalled descriptor must not change until it is accepted
    property p_desc_stable;
      @(posedge clk) disable iff (rst || !has_checks)
        (s_axis_write_desc_valid && !s_axis_write_desc_ready) |=> (s_axis_write_desc_valid && $stable({s_axis_write_desc_pcie_addr, s_axis_write_desc_ram_sel, s_axis_write_desc_ram_addr, s_axis_write_desc_len, s_axis_write_desc_tag}));
    endproperty

    A_DESC_STABLE : assert property (p_desc_stable)
      else `uvm_error("SVA", "write descriptor changed or dropped while ready was low")

    // A valid status must not have X or Z bits
    property p_status_known;
      @(posedge clk) disable iff (rst || !has_checks)
        m_axis_write_desc_status_valid |-> !$isunknown({m_axis_write_desc_status_tag, m_axis_write_desc_status_error});
    endproperty

    A_STATUS_KNOWN : assert property (p_status_known)
      else `uvm_error("SVA", "write status has unknown bits")

    // No status may be sent during reset
    property p_status_low_in_reset;
      @(posedge clk) disable iff (!has_checks)
        rst |=> (!rst || (m_axis_write_desc_status_valid == 0));
    endproperty
    A_STATUS_RESET : assert property (p_status_low_in_reset)
      else `uvm_error("SVA", "write status valid is not low during reset")

  endinterface

`endif