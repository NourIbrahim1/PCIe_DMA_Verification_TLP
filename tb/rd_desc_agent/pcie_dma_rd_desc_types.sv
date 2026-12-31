
`ifndef PCIE_DMA_RD_DESC_TYPES_SV
  `define PCIE_DMA_RD_DESC_TYPES_SV

  //Virtual interface type
  typedef virtual pcie_dma_rd_desc_if pcie_dma_rd_desc_vif;

  //Address in the host memory
  typedef bit [`PCIE_DMA_PCIE_ADDR_WIDTH-1:0] pcie_dma_pcie_addr_t;

  //RAM selector
  typedef bit [`PCIE_DMA_RAM_SEL_WIDTH-1:0]   pcie_dma_ram_sel_t;

  //Address in the internal RAM
  typedef bit [`PCIE_DMA_RAM_ADDR_WIDTH-1:0]  pcie_dma_ram_addr_t;

  //Length in bytes
  typedef bit [`PCIE_DMA_LEN_WIDTH-1:0]       pcie_dma_len_t;

  //Tag of the transfer
  typedef bit [`PCIE_DMA_TAG_WIDTH-1:0]       pcie_dma_tag_t;

  //Enum for Status E
  typedef enum logic [3:0] {
    DMA_ERROR_NONE                = 4'd0,
    DMA_ERROR_TIMEOUT             = 4'd1,
    DMA_ERROR_PARITY              = 4'd2,
    DMA_ERROR_AXI_RD_SLVERR       = 4'd4,
    DMA_ERROR_AXI_RD_DECERR       = 4'd5,
    DMA_ERROR_AXI_WR_SLVERR       = 4'd6,
    DMA_ERROR_AXI_WR_DECERR       = 4'd7,
    DMA_ERROR_PCIE_FLR            = 4'd8,
    DMA_ERROR_PCIE_CPL_POISONED   = 4'd9,
    DMA_ERROR_PCIE_CPL_STATUS_UR  = 4'd10,
    DMA_ERROR_PCIE_CPL_STATUS_CA  = 4'd11
  }pcie_dma_status_t;  
  

`endif