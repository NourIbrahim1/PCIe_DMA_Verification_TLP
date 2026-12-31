
`ifndef PCIE_DMA_HOST_IF_SV
  `define PCIE_DMA_HOST_IF_SV

// Widths: same values as the DUT parameters
`ifndef PCIE_DMA_TLP_DATA_WIDTH
 `define PCIE_DMA_TLP_DATA_WIDTH 256
`endif

`ifndef PCIE_DMA_TLP_HDR_WIDTH
 `define PCIE_DMA_TLP_HDR_WIDTH 128
`endif

// Number of TLPs that can be transferred in one clock cycle
`ifndef PCIE_DMA_TLP_SEG_COUNT
 `define PCIE_DMA_TLP_SEG_COUNT 1
`endif

`ifndef PCIE_DMA_TX_SEQ_NUM_WIDTH
 `define PCIE_DMA_TX_SEQ_NUM_WIDTH 5
`endif

// Needed to report assertion failures as UVM errors
`include "uvm_macros.svh"

interface pcie_dma_host_if(input logic clk);

import uvm_pkg::*;

logic rst;

// Set by the agent config
bit has_checks = 1;

// Completions: the host sends them to the DUT (answers to read requests)

logic [`PCIE_DMA_TLP_DATA_WIDTH-1:0]                               rx_cpl_tlp_data;
logic [`PCIE_DMA_TLP_SEG_COUNT*`PCIE_DMA_TLP_HDR_WIDTH-1:0]        rx_cpl_tlp_hdr;
logic [`PCIE_DMA_TLP_SEG_COUNT*4-1:0]                              rx_cpl_tlp_error;
logic [`PCIE_DMA_TLP_SEG_COUNT-1:0]                                rx_cpl_tlp_valid;
logic [`PCIE_DMA_TLP_SEG_COUNT-1:0]                                rx_cpl_tlp_sop;
logic [`PCIE_DMA_TLP_SEG_COUNT-1:0]                                rx_cpl_tlp_eop;
// The DUT tells the host it can accept a completion
logic                                                              rx_cpl_tlp_ready;

// Read requests: the DUT sends them to the host

logic [`PCIE_DMA_TLP_SEG_COUNT*`PCIE_DMA_TLP_HDR_WIDTH-1:0]           tx_rd_req_tlp_hdr;
logic [`PCIE_DMA_TLP_SEG_COUNT*`PCIE_DMA_TX_SEQ_NUM_WIDTH-1:0]        tx_rd_req_tlp_seq;
logic [`PCIE_DMA_TLP_SEG_COUNT-1:0]                                   tx_rd_req_tlp_valid;
logic [`PCIE_DMA_TLP_SEG_COUNT-1:0]                                   tx_rd_req_tlp_sop;
logic [`PCIE_DMA_TLP_SEG_COUNT-1:0]                                   tx_rd_req_tlp_eop;
// The host tells the DUT it can accept a read request
logic                                                                 tx_rd_req_tlp_ready;
 
 // Write requests: the DUT sends them to the host

logic [`PCIE_DMA_TLP_DATA_WIDTH-1:0]                                  tx_wr_req_tlp_data;
logic [`PCIE_DMA_TLP_DATA_WIDTH/32-1:0]                               tx_wr_req_tlp_strb;
logic [`PCIE_DMA_TLP_SEG_COUNT*`PCIE_DMA_TLP_HDR_WIDTH-1:0]           tx_wr_req_tlp_hdr;
logic [`PCIE_DMA_TLP_SEG_COUNT*`PCIE_DMA_TX_SEQ_NUM_WIDTH-1:0]        tx_wr_req_tlp_seq;
logic [`PCIE_DMA_TLP_SEG_COUNT-1:0]                                   tx_wr_req_tlp_valid;
logic [`PCIE_DMA_TLP_SEG_COUNT-1:0]                                   tx_wr_req_tlp_sop;
logic [`PCIE_DMA_TLP_SEG_COUNT-1:0]                                   tx_wr_req_tlp_eop;
// The host tells the DUT it can accept a write request
logic                                                                 tx_wr_req_tlp_ready;

// Number of stalled cycles, to prove that the stability checks really ran
int unsigned rd_stall_count;
int unsigned wr_stall_count;

always @(posedge clk) begin
  if (!rst && tx_rd_req_tlp_valid && !tx_rd_req_tlp_ready) rd_stall_count++;
  if (!rst && tx_wr_req_tlp_valid && !tx_wr_req_tlp_ready) wr_stall_count++;
end

// A stalled read request must not change until it is accepted
property p_tx_rd_req_tlp_stable;
  @(posedge clk) disable iff (rst || !has_checks)
    (tx_rd_req_tlp_valid && !tx_rd_req_tlp_ready) |=> (tx_rd_req_tlp_valid && $stable({tx_rd_req_tlp_hdr, tx_rd_req_tlp_sop, tx_rd_req_tlp_eop}));
endproperty

A_TX_RD_REQ_TLP_STABLE : assert property (p_tx_rd_req_tlp_stable)
  else `uvm_error("SVA", "read request changed or dropped while ready was low")

// A stalled write request must not change until it is accepted
property p_tx_wr_req_tlp_stable;
  @(posedge clk) disable iff (rst || !has_checks)
    (tx_wr_req_tlp_valid && !tx_wr_req_tlp_ready) |=> (tx_wr_req_tlp_valid && $stable({tx_wr_req_tlp_hdr, tx_wr_req_tlp_data, tx_wr_req_tlp_strb, tx_wr_req_tlp_sop, tx_wr_req_tlp_eop}));
endproperty

A_TX_WR_REQ_TLP_STABLE : assert property (p_tx_wr_req_tlp_stable)
  else `uvm_error("SVA", "write request changed or dropped while ready was low")

// A stalled completion must not change until it is accepted
property p_rx_cpl_tlp_stable;
  @(posedge clk) disable iff (rst || !has_checks)
    (rx_cpl_tlp_valid && !rx_cpl_tlp_ready) |=> (rx_cpl_tlp_valid && $stable({rx_cpl_tlp_hdr, rx_cpl_tlp_data, rx_cpl_tlp_error, rx_cpl_tlp_sop, rx_cpl_tlp_eop}));
endproperty

A_RX_CPL_TLP_STABLE : assert property (p_rx_cpl_tlp_stable)
  else `uvm_error("SVA", "completion changed or dropped while ready was low")

// A valid read request header must not have X or Z bits
property p_rd_hdr_known;
  @(posedge clk) disable iff (rst || !has_checks)
    tx_rd_req_tlp_valid |-> !$isunknown(tx_rd_req_tlp_hdr);
endproperty

A_RD_HDR_KNOWN : assert property (p_rd_hdr_known)
  else `uvm_error("SVA", "read request header has unknown bits")

// A valid write request header must not have X or Z bits
property p_wr_hdr_known;
  @(posedge clk) disable iff (rst || !has_checks)
    tx_wr_req_tlp_valid |-> !$isunknown(tx_wr_req_tlp_hdr);
endproperty

A_WR_HDR_KNOWN : assert property (p_wr_hdr_known)
  else `uvm_error("SVA", "write request header has unknown bits")

// No read request may be sent during reset
property p_rd_valid_low_in_reset;
  @(posedge clk) disable iff (!has_checks)
    rst |=> (!rst || (tx_rd_req_tlp_valid == 0));
endproperty

A_RD_VALID_RESET : assert property (p_rd_valid_low_in_reset)
  else `uvm_error("SVA", "read request valid is not low during reset")

// No write request may be sent during reset
property p_wr_valid_low_in_reset;
  @(posedge clk) disable iff (!has_checks)
    rst |=> (!rst || (tx_wr_req_tlp_valid == 0));
endproperty

A_WR_VALID_RESET : assert property (p_wr_valid_low_in_reset)
  else `uvm_error("SVA", "write request valid is not low during reset")

endinterface

`endif