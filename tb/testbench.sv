
`timescale 1ns / 1ps

`include "pcie_dma_test_pkg.sv"

module testbench();

import uvm_pkg::*;
import pcie_dma_test_pkg::*;

logic clk;

//INTERFACES
 pcie_dma_rd_desc_if rd_desc_if(.clk(clk));
 pcie_dma_wr_desc_if wr_desc_if(.clk(clk));
 pcie_dma_host_if host_if(.clk(clk));
initial begin

clk = 0;

 forever begin
  #5 clk = ~ clk;
 end

end

initial begin

rd_desc_if.rst = 1;

 repeat(10) begin
 @(posedge clk);
 end

rd_desc_if.rst = 0;

end

assign host_if.rst    = rd_desc_if.rst;
assign wr_desc_if.rst = rd_desc_if.rst;


  localparam RAM_SEG_COUNT      = 2;
  localparam RAM_SEG_DATA_WIDTH = 256;
  localparam RAM_SEG_BE_WIDTH   = 32;
  localparam RAM_SEG_ADDR_WIDTH = 10;

  wire [RAM_SEG_COUNT*RAM_SEG_ADDR_WIDTH-1:0] ram_rd_cmd_addr;
  wire [RAM_SEG_COUNT-1:0]                    ram_rd_cmd_valid;
  wire [RAM_SEG_COUNT-1:0]                    ram_rd_cmd_ready;
  wire [RAM_SEG_COUNT*RAM_SEG_DATA_WIDTH-1:0] ram_rd_resp_data;
  wire [RAM_SEG_COUNT-1:0]                    ram_rd_resp_valid;
  wire [RAM_SEG_COUNT-1:0]                    ram_rd_resp_ready;

  wire [RAM_SEG_COUNT*RAM_SEG_BE_WIDTH-1:0]   ram_wr_cmd_be;
  wire [RAM_SEG_COUNT*RAM_SEG_ADDR_WIDTH-1:0] ram_wr_cmd_addr;
  wire [RAM_SEG_COUNT*RAM_SEG_DATA_WIDTH-1:0] ram_wr_cmd_data;
  wire [RAM_SEG_COUNT-1:0]                    ram_wr_cmd_valid;
  wire [RAM_SEG_COUNT-1:0]                    ram_wr_cmd_ready;
  wire [RAM_SEG_COUNT-1:0]                    ram_wr_done;

/*

  // Temporary values for the descriptor inputs (the driver will replace this)
  
  initial begin
    rd_desc_if.s_axis_read_desc_pcie_addr = '0;
    rd_desc_if.s_axis_read_desc_ram_sel   = '0;
    rd_desc_if.s_axis_read_desc_ram_addr  = '0;
    rd_desc_if.s_axis_read_desc_len       = '0;
    rd_desc_if.s_axis_read_desc_tag       = '0;
    rd_desc_if.s_axis_read_desc_valid     = 1'b0;
  end

*/

// Temporary values for the host inputs (the host driver will replace this)
/*
initial begin

    host_if.rx_cpl_tlp_data    = '0;
    host_if.rx_cpl_tlp_hdr     = '0;
    host_if.rx_cpl_tlp_error   = '0;
    host_if.rx_cpl_tlp_valid   = '0;
    host_if.rx_cpl_tlp_sop     = '0;
    host_if.rx_cpl_tlp_eop     = '0;
    host_if.tx_rd_req_tlp_ready = 1'b1;
    host_if.tx_wr_req_tlp_ready = 1'b1;

end
*/

  // DUT
   dma_if_pcie #(
    .RAM_SEG_COUNT(RAM_SEG_COUNT),
    .RAM_SEG_DATA_WIDTH(RAM_SEG_DATA_WIDTH),
    .RAM_SEG_BE_WIDTH(RAM_SEG_BE_WIDTH),
    .RAM_SEG_ADDR_WIDTH(RAM_SEG_ADDR_WIDTH),

    .TLP_DATA_WIDTH(`PCIE_DMA_TLP_DATA_WIDTH),
    .TLP_HDR_WIDTH(`PCIE_DMA_TLP_HDR_WIDTH),
    .TLP_SEG_COUNT(`PCIE_DMA_TLP_SEG_COUNT),
    .TX_SEQ_NUM_WIDTH(`PCIE_DMA_TX_SEQ_NUM_WIDTH),
    .IMM_ENABLE(1)
    ) dut (
    .clk(clk),
    .rst(rd_desc_if.rst),

/*
// INITIAL VALUES BY THE TB BEFORE MAKING HOST AGENT
    // TLP completions from the host: not driven yet
    .rx_cpl_tlp_data('0),
    .rx_cpl_tlp_hdr('0),
    .rx_cpl_tlp_error('0),
    .rx_cpl_tlp_valid('0),
    .rx_cpl_tlp_sop('0),
    .rx_cpl_tlp_eop('0),

    // TLP requests to the host: the host always accepts for now
    .tx_rd_req_tlp_ready(1'b1),
    .tx_wr_req_tlp_ready(1'b1),
*/
   
    // Completions from the host
    .rx_cpl_tlp_data(host_if.rx_cpl_tlp_data),
    .rx_cpl_tlp_hdr(host_if.rx_cpl_tlp_hdr),
    .rx_cpl_tlp_error(host_if.rx_cpl_tlp_error),
    .rx_cpl_tlp_valid(host_if.rx_cpl_tlp_valid),
    .rx_cpl_tlp_sop(host_if.rx_cpl_tlp_sop),
    .rx_cpl_tlp_eop(host_if.rx_cpl_tlp_eop),
    .rx_cpl_tlp_ready(host_if.rx_cpl_tlp_ready),

    // Read requests to the host
    .tx_rd_req_tlp_hdr(host_if.tx_rd_req_tlp_hdr),
    .tx_rd_req_tlp_seq(host_if.tx_rd_req_tlp_seq),
    .tx_rd_req_tlp_valid(host_if.tx_rd_req_tlp_valid),
    .tx_rd_req_tlp_sop(host_if.tx_rd_req_tlp_sop),
    .tx_rd_req_tlp_eop(host_if.tx_rd_req_tlp_eop),
    .tx_rd_req_tlp_ready(host_if.tx_rd_req_tlp_ready),

    // Write requests to the host
    .tx_wr_req_tlp_data(host_if.tx_wr_req_tlp_data),
    .tx_wr_req_tlp_strb(host_if.tx_wr_req_tlp_strb),
    .tx_wr_req_tlp_hdr(host_if.tx_wr_req_tlp_hdr),
    .tx_wr_req_tlp_seq(host_if.tx_wr_req_tlp_seq),
    .tx_wr_req_tlp_valid(host_if.tx_wr_req_tlp_valid),
    .tx_wr_req_tlp_sop(host_if.tx_wr_req_tlp_sop),
    .tx_wr_req_tlp_eop(host_if.tx_wr_req_tlp_eop),
    .tx_wr_req_tlp_ready(host_if.tx_wr_req_tlp_ready),

    // transmit sequence numbers: not used
    .s_axis_rd_req_tx_seq_num('0),
    .s_axis_rd_req_tx_seq_num_valid('0),
    .s_axis_wr_req_tx_seq_num('0),
    .s_axis_wr_req_tx_seq_num_valid('0),

    // read descriptor (from the interface)
    .s_axis_read_desc_pcie_addr(rd_desc_if.s_axis_read_desc_pcie_addr),
    .s_axis_read_desc_ram_sel(rd_desc_if.s_axis_read_desc_ram_sel),
    .s_axis_read_desc_ram_addr(rd_desc_if.s_axis_read_desc_ram_addr),
    .s_axis_read_desc_len(rd_desc_if.s_axis_read_desc_len),
    .s_axis_read_desc_tag(rd_desc_if.s_axis_read_desc_tag),
    .s_axis_read_desc_valid(rd_desc_if.s_axis_read_desc_valid),
    .s_axis_read_desc_ready(rd_desc_if.s_axis_read_desc_ready),

    // read descriptor status (to the interface)
    .m_axis_read_desc_status_tag(rd_desc_if.m_axis_read_desc_status_tag),
    .m_axis_read_desc_status_error(rd_desc_if.m_axis_read_desc_status_error),
    .m_axis_read_desc_status_valid(rd_desc_if.m_axis_read_desc_status_valid),

    // write descriptor: 
    .s_axis_write_desc_pcie_addr(wr_desc_if.s_axis_write_desc_pcie_addr),
    .s_axis_write_desc_ram_sel(wr_desc_if.s_axis_write_desc_ram_sel),
    .s_axis_write_desc_ram_addr(wr_desc_if.s_axis_write_desc_ram_addr),
    .s_axis_write_desc_imm(wr_desc_if.s_axis_write_desc_imm),
    .s_axis_write_desc_imm_en(wr_desc_if.s_axis_write_desc_imm_en),
    .s_axis_write_desc_len(wr_desc_if.s_axis_write_desc_len),
    .s_axis_write_desc_tag(wr_desc_if.s_axis_write_desc_tag),
    .s_axis_write_desc_valid(wr_desc_if.s_axis_write_desc_valid),
    .s_axis_write_desc_ready(wr_desc_if.s_axis_write_desc_ready),

    // write descriptor status (to the interface)
    .m_axis_write_desc_status_tag(wr_desc_if.m_axis_write_desc_status_tag),
    .m_axis_write_desc_status_error(wr_desc_if.m_axis_write_desc_status_error),
    .m_axis_write_desc_status_valid(wr_desc_if.m_axis_write_desc_status_valid),

    // RAM
    .ram_rd_cmd_addr(ram_rd_cmd_addr),
    .ram_rd_cmd_valid(ram_rd_cmd_valid),
    .ram_rd_cmd_ready(ram_rd_cmd_ready),
    .ram_rd_resp_data(ram_rd_resp_data),
    .ram_rd_resp_valid(ram_rd_resp_valid),
    .ram_rd_resp_ready(ram_rd_resp_ready),
    .ram_wr_cmd_be(ram_wr_cmd_be),
    .ram_wr_cmd_addr(ram_wr_cmd_addr),
    .ram_wr_cmd_data(ram_wr_cmd_data),
    .ram_wr_cmd_valid(ram_wr_cmd_valid),
    .ram_wr_cmd_ready(ram_wr_cmd_ready),
    .ram_wr_done(ram_wr_done),

    // configuration (temporary values)
    .read_enable(1'b1),
    .write_enable(1'b1),
    .ext_tag_enable(1'b0),          //8 - bit tag
    .rcb_128b(1'b0),
    .requester_id(16'h0100),        // BDF
    .max_read_request_size(3'd0),   // 0 = 128 byte 
    .max_payload_size(3'd0)         // 0 = 128 byte 
  );

  // RAM model (the DUT's internal memory) 
  dma_psdpram #(
    .SIZE(2**16),
    .SEG_COUNT(RAM_SEG_COUNT),
    .SEG_DATA_WIDTH(RAM_SEG_DATA_WIDTH),
    .SEG_BE_WIDTH(RAM_SEG_BE_WIDTH),
    .SEG_ADDR_WIDTH(RAM_SEG_ADDR_WIDTH),
    .PIPELINE(2)
  ) ram (
    .clk(clk),
    .rst(rd_desc_if.rst),

    .wr_cmd_be(ram_wr_cmd_be),
    .wr_cmd_addr(ram_wr_cmd_addr),
    .wr_cmd_data(ram_wr_cmd_data),
    .wr_cmd_valid(ram_wr_cmd_valid),
    .wr_cmd_ready(ram_wr_cmd_ready),
    .wr_done(ram_wr_done),

    .rd_cmd_addr(ram_rd_cmd_addr),
    .rd_cmd_valid(ram_rd_cmd_valid),
    .rd_cmd_ready(ram_rd_cmd_ready),
    .rd_resp_data(ram_rd_resp_data),
    .rd_resp_valid(ram_rd_resp_valid),
    .rd_resp_ready(ram_rd_resp_ready)
  );

 initial begin

 // Give the vifs to the agents, then start the test
 uvm_config_db#(virtual pcie_dma_rd_desc_if)::set(null,"uvm_test_top.env.rd_desc_agent","vif",rd_desc_if);

 uvm_config_db#(virtual pcie_dma_wr_desc_if)::set(null,"uvm_test_top.env.wr_desc_agent","vif",wr_desc_if);

 uvm_config_db#(virtual pcie_dma_host_if)::set(null, "uvm_test_top.env.host_agent", "vif", host_if);

 run_test("");

 end 
 
  
endmodule