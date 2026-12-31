
`ifndef PCIE_DMA_HOST_ITEM_DRV_SV
  `define PCIE_DMA_HOST_ITEM_DRV_SV

  // Description: Item driven by the host driver: a completion sent to the DUT.
  class pcie_dma_host_item_drv extends pcie_dma_host_item_base;

   //ID of the device that completes the request (the host)
    rand pcie_dma_id_t completer_id;

    //Did the request succeed? (SC is a success, the others are errors)
    rand pcie_dma_cpl_status_t status;

    //Bytes of the request that are still to be sent, counted from this completion
    rand pcie_dma_byte_count_t byte_count;

    //Lower bits of the address of the first byte in this completion
    rand pcie_dma_lower_addr_t lower_addr;

    //Raw value driven on rx_cpl_tlp_error (0 means no error)
    rand pcie_dma_cpl_error_t error;

    //Clock cycles to wait before and after driving the completion
    rand int unsigned pre_drive_delay;
    rand int unsigned post_drive_delay;

    //By default: a successful completion with no error and small delays
    constraint status_default {
      soft status == PCIE_DMA_CPL_STATUS_SC;
    }

    constraint error_default {
      soft error == PCIE_DMA_CPL_ERROR_NONE;
    }

    constraint pre_drive_delay_default {
      soft pre_drive_delay <= 5;
    }

    constraint post_drive_delay_default {
      soft post_drive_delay <= 5;
    }

    `uvm_object_utils(pcie_dma_host_item_drv)

    function new(string name = "pcie_dma_host_item_drv");
      super.new(name);
    endfunction
   
    virtual function string convert2string();
      string result = super.convert2string();

      result = $sformatf("%0s, completer_id: 0x%0x, status: %0s, byte_count: %0d, lower_addr: 0x%0x, error: %0s, pre_drive_delay: %0d, post_drive_delay: %0d",
                         result, completer_id, status.name(), byte_count, lower_addr, error.name(), pre_drive_delay, post_drive_delay);

      return result;
    endfunction

  endclass

`endif








