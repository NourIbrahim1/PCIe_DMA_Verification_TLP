
`ifndef PCIE_DMA_HOST_TYPES_SV
  `define PCIE_DMA_HOST_TYPES_SV

  //Virtual interface type
  typedef virtual pcie_dma_host_if pcie_dma_host_vif;

  //Requester ID or completer ID (bus, device, function)
  typedef bit [15:0] pcie_dma_id_t;

  //Tag of a TLP (the DUT uses 256 tags, so 8 bits)
  typedef bit [7:0]  pcie_dma_tlp_tag_t;

  //Length of a TLP in dwords (1 to 1024)
  typedef bit [10:0] pcie_dma_tlp_len_dw_t;

  //Bytes still to be sent for a request, counted from this completion (1 to 4096)
  typedef bit [12:0] pcie_dma_byte_count_t;

  //Lower bits of the address of the first byte of a completion
  typedef bit [6:0]  pcie_dma_lower_addr_t;

  //Address in the host memory
  typedef bit [63:0] pcie_dma_host_addr_t;

  //Format of a TLP: size of the header (3 or 4 dwords) and if the TLP has data
  typedef enum bit [2:0] {
    PCIE_DMA_TLP_FMT_3DW      = 3'b000, // 3 dwords header, no data
    PCIE_DMA_TLP_FMT_4DW      = 3'b001, // 4 dwords header, no data
    PCIE_DMA_TLP_FMT_3DW_DATA = 3'b010, // 3 dwords header, with data
    PCIE_DMA_TLP_FMT_4DW_DATA = 3'b011  // 4 dwords header, with data
  } pcie_dma_tlp_fmt_t;

  //Error code that the PCIe core gives next to a completion (rx_cpl_tlp_error)
  typedef enum bit [3:0] {
    PCIE_DMA_CPL_ERROR_NONE         = 4'd0,
    PCIE_DMA_CPL_ERROR_POISONED     = 4'd1,
    PCIE_DMA_CPL_ERROR_BAD_STATUS   = 4'd2,
    PCIE_DMA_CPL_ERROR_MISMATCH     = 4'd3,
    PCIE_DMA_CPL_ERROR_INVALID_LEN  = 4'd4,
    PCIE_DMA_CPL_ERROR_INVALID_ADDR = 4'd5,
    PCIE_DMA_CPL_ERROR_INVALID_TAG  = 4'd6,
    PCIE_DMA_CPL_ERROR_FLR          = 4'd8,
    PCIE_DMA_CPL_ERROR_TIMEOUT      = 4'd15
  } pcie_dma_cpl_error_t;

  //Completion status (values are the PCIe ones, same as in the DUT)
  typedef enum bit [2:0] {
    PCIE_DMA_CPL_STATUS_SC  = 3'b000, // successful completion
    PCIE_DMA_CPL_STATUS_UR  = 3'b001, // unsupported request
    PCIE_DMA_CPL_STATUS_CRS = 3'b010, // configuration request retry status
    PCIE_DMA_CPL_STATUS_CA  = 3'b100  // completer abort
  } pcie_dma_cpl_status_t;

  //Type of a TLP that the DUT sends to the host
  typedef enum bit {
    PCIE_DMA_TLP_MEM_READ  = 1'b0,
    PCIE_DMA_TLP_MEM_WRITE = 1'b1
  } pcie_dma_tlp_type_t;

`endif