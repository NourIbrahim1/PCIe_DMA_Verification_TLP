
`ifndef PCIE_DMA_WR_DESC_ITEM_DRV_SV
  `define PCIE_DMA_WR_DESC_ITEM_DRV_SV

  class pcie_dma_wr_desc_item_drv extends pcie_dma_wr_desc_item_base;

    //Number of clock cycles to wait before driving the descriptor
    rand int unsigned pre_drive_delay;

    //Number of clock cycles to wait after driving the descriptor
    rand int unsigned post_drive_delay;

    constraint pre_drive_delay_default {
      soft pre_drive_delay <= 5;
    }

    constraint post_drive_delay_default {
      soft post_drive_delay <= 5;
    }

    // Normal writes by default, so the old tests do not change
    constraint imm_en_default {
      soft imm_en == 0;
    }

    // The immediate data is 4 bytes, so it cannot describe a longer write     
    constraint imm_len {
      (imm_en == 1) -> (len inside {[1:4]});
    }

    `uvm_object_utils(pcie_dma_wr_desc_item_drv)

    function new(string name = "pcie_dma_wr_desc_item_drv");
      super.new(name);
    endfunction

    virtual function string convert2string();
      string result = super.convert2string();

      result = $sformatf("%0s, pre_drive_delay: %0d, post_drive_delay: %0d",
                         result, pre_drive_delay, post_drive_delay);

      return result;
    endfunction

  endclass

`endif