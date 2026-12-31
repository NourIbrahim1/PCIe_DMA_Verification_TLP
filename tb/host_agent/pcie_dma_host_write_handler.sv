
// Description: Plays the receiving side of the host for write requests: writes
//              the data of every write TLP into the host memory. It uses only the
//              byte enables of the TLP, like a real memory would do.
`ifndef PCIE_DMA_HOST_WRITE_HANDLER_SV
 `define PCIE_DMA_HOST_WRITE_HANDLER_SV

`uvm_analysis_imp_decl(_write_host)

class pcie_dma_host_write_handler extends uvm_component;

 uvm_analysis_imp_write_host#(pcie_dma_host_item_mon, pcie_dma_host_write_handler) analysis_export;

 // The memory of the host (the agent gives it)
 pcie_dma_host_memory memory;

 // Every address that the DUT wrote, so the scoreboard can find extra writes
 bit written_addresses[pcie_dma_host_addr_t];

 // Total bytes written by the DUT, the scoreboard waits on it
 int unsigned bytes_received;

`uvm_component_utils(pcie_dma_host_write_handler)

    function new(string name = "pcie_dma_host_write_handler", uvm_component parent = null);
      super.new(name, parent);
      
      analysis_export = new("analysis_export", this);
    endfunction

 // Called by the monitor for every TLP. It runs in the same time step, so the
 // memory is already updated when the DUT reports that the write finished.
 virtual function void write_write_host(pcie_dma_host_item_mon item);

   if(item.tlp_type != PCIE_DMA_TLP_MEM_WRITE) begin
     // `uvm_error("TLP_ERR", "Received a non-write TLP on the write handler !"). No error message needed, just ignore it because the responder will deal with it.
      return;
   end

   else begin

     foreach(item.data[i]) begin
 
       for(int j = 0; j < 4; j++) begin
 
           bit enabled;
 
          // First dword: first_be. Last dword: last_be. Middle dwords: all bytes.
          // A TLP of one dword uses only first_be.
           if( (i == 0) || (item.length_dw == 1) ) begin
              enabled = item.first_be[j];
           end

           else if (i == item.length_dw - 1) begin
              enabled = item.last_be[j];
           end

           else begin
              enabled = 1;
           end

           if(enabled) begin
              memory.write_one_byte(pcie_dma_host_addr_t'(item.address + i * 4 + j ), item.data[i][8*j +: 8]);
              // Remember the address of this byte
              written_addresses[pcie_dma_host_addr_t'(item.address + i * 4 + j)] = 1;
              bytes_received++;
           end   

       end
     end
   end

 endfunction

endclass

`endif