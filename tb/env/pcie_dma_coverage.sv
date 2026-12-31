
// Description: Functional coverage of the descriptors and the request TLPs 
`ifndef PCIE_DMA_COVERAGE_SV
  `define PCIE_DMA_COVERAGE_SV

  // Three monitors feed one class, so each one needs its own write function
  `uvm_analysis_imp_decl(_cov_rd)
  `uvm_analysis_imp_decl(_cov_wr)
  `uvm_analysis_imp_decl(_cov_tlp)

  class pcie_dma_coverage extends uvm_component;

    uvm_analysis_imp_cov_rd#(pcie_dma_rd_desc_item_mon, pcie_dma_coverage) rd_desc_imp;
    uvm_analysis_imp_cov_wr#(pcie_dma_wr_desc_item_mon, pcie_dma_coverage) wr_desc_imp;
    uvm_analysis_imp_cov_tlp#(pcie_dma_host_item_mon,   pcie_dma_coverage) tlp_imp;

    `uvm_component_utils(pcie_dma_coverage)

    // One group for both directions, so we can cross everything with the direction
    covergroup cover_desc with function sample(bit is_write, bit [63:0] pcie_addr, int unsigned len);
      option.per_instance = 1;

      direction : coverpoint is_write {
        bins read  = {0};
        bins write = {1};
      }

      // 128 is the max payload size, so bigger descriptors need many TLPs
      length : coverpoint len {
        bins one_byte    = {1};
        bins up_to_dword = {[2:4]};
        bins one_tlp     = {[5:128]};
        bins few_tlps    = {[129:512]};
        bins many_tlps   = {[513:2048]};
        bins huge_len    = {[2049:$]};
      }

      // Position of the first and the next-after-last byte inside a dword (byte enables)
      start_offset : coverpoint pcie_addr[1:0];
      end_offset   : coverpoint 2'(pcie_addr + len);

      // A request must not cross 4KB, so the DUT has to split it
      // Cast to int (32 bits) to keep the addition result wider than 12 bits,
      // so the carry is not lost when the sum exceeds 4095.
      crosses_4kb : coverpoint ((int'(pcie_addr[11:0]) + len) > 4096) {
        bins no  = {0};
        bins yes = {1};
      }

      // Addresses above 4GB use a 4DW header
      header : coverpoint (pcie_addr[63:32] != 0) {
        bins header_3dw = {0};
        bins header_4dw = {1};
      }

      direction_x_length  : cross direction, length;
      direction_x_4kb     : cross direction, crosses_4kb;
      direction_x_header  : cross direction, header;
      start_x_end_offset  : cross start_offset, end_offset;
    endgroup

    // Looks at the request TLPs, to see how the DUT splits the descriptors
    covergroup cover_tlp with function sample(pcie_dma_host_item_mon item);
      option.per_instance = 1;

      tlp_type : coverpoint item.tlp_type;

      // MPS and MRRS are 128 bytes, so more than 32 dwords is a DUT bug
      length_dw : coverpoint item.length_dw {
        bins one_dword = {1};
        bins middle    = {[2:31]};
        bins max_size  = {32};
        illegal_bins too_long = {[33:$]};   
      }

      fmt : coverpoint item.fmt;

      // Which bytes of the first dword are enabled
      first_be : coverpoint item.first_be {
        bins all_bytes  = {4'hF};
        bins from_byte1 = {4'hE};
        bins from_byte2 = {4'hC};
        bins from_byte3 = {4'h8};
        bins partial    = {4'h1, 4'h2, 4'h3, 4'h4, 4'h6, 4'h7};
      }

      // 0 means that the request has only one dword
      last_be : coverpoint item.last_be {
        bins single_dword = {4'h0};
        bins one_byte     = {4'h1};
        bins two_bytes    = {4'h3};
        bins three_bytes  = {4'h7};
        bins all_bytes    = {4'hF};
      }

      type_x_length : cross tlp_type, length_dw;
    endgroup

    function new(string name = "pcie_dma_coverage", uvm_component parent = null);
      super.new(name, parent);

      // A covergroup inside a class is created in the constructor
      cover_desc = new();
      cover_desc.set_inst_name($sformatf("%0s_%0s", get_full_name(), "cover_desc"));

      cover_tlp = new();
      cover_tlp.set_inst_name($sformatf("%0s_%0s", get_full_name(), "cover_tlp"));

      rd_desc_imp = new("rd_desc_imp", this);
      wr_desc_imp = new("wr_desc_imp", this);
      tlp_imp     = new("tlp_imp", this);
    endfunction

    // Sample each finished read descriptor
    virtual function void write_cov_rd(pcie_dma_rd_desc_item_mon item);
      cover_desc.sample(0, item.pcie_addr, item.len);
    endfunction

    // Sample each finished write descriptor
    virtual function void write_cov_wr(pcie_dma_wr_desc_item_mon item);
      cover_desc.sample(1, item.pcie_addr, item.len);
    endfunction

    // Sample each request TLP that the DUT sends
    virtual function void write_cov_tlp(pcie_dma_host_item_mon item);
      cover_tlp.sample(item);
    endfunction

    // Build the report: one line for each group, coverpoint and cross
    virtual function string coverage2string();
      string result = {
        $sformatf("\n      Cover_desc:           %03.2f", cover_desc.get_inst_coverage()),            
        $sformatf("\n      direction:            %03.2f", cover_desc.direction.get_inst_coverage()),
        $sformatf("\n      length:               %03.2f", cover_desc.length.get_inst_coverage()),
        $sformatf("\n      start_offset:         %03.2f", cover_desc.start_offset.get_inst_coverage()),
        $sformatf("\n      end_offset:           %03.2f", cover_desc.end_offset.get_inst_coverage()),
        $sformatf("\n      crosses_4kb:          %03.2f", cover_desc.crosses_4kb.get_inst_coverage()),
        $sformatf("\n      header:               %03.2f", cover_desc.header.get_inst_coverage()),
        $sformatf("\n      direction_x_length:   %03.2f", cover_desc.direction_x_length.get_inst_coverage()),
        $sformatf("\n      direction_x_4kb:      %03.2f", cover_desc.direction_x_4kb.get_inst_coverage()),
        $sformatf("\n      direction_x_header:   %03.2f", cover_desc.direction_x_header.get_inst_coverage()),
        $sformatf("\n      start_x_end_offset:   %03.2f", cover_desc.start_x_end_offset.get_inst_coverage()),
        $sformatf("\n      Cover_tlp:            %03.2f", cover_tlp.get_inst_coverage()),
        $sformatf("\n      tlp_type:             %03.2f", cover_tlp.tlp_type.get_inst_coverage()),
        $sformatf("\n      length_dw:            %03.2f", cover_tlp.length_dw.get_inst_coverage()),
        $sformatf("\n      fmt:                  %03.2f", cover_tlp.fmt.get_inst_coverage()),
        $sformatf("\n      first_be:             %03.2f", cover_tlp.first_be.get_inst_coverage()),
        $sformatf("\n      last_be:              %03.2f", cover_tlp.last_be.get_inst_coverage()),
        $sformatf("\n      type_x_length:        %03.2f", cover_tlp.type_x_length.get_inst_coverage())
      };

      return result;
    endfunction

    // Print the result at the end of the test
    virtual function void report_phase(uvm_phase phase);
      super.report_phase(phase);
      `uvm_info("DEBUG", $sformatf("Coverage = %0s", coverage2string()), UVM_LOW)
    endfunction

  endclass

`endif
