
// Description: Answers the read requests of the DUT with completions.
//              It runs forever as the default sequence of the host sequencer.
`ifndef PCIE_DMA_HOST_SEQUENCE_RESPONDER_SV
  `define PCIE_DMA_HOST_SEQUENCE_RESPONDER_SV

class pcie_dma_host_sequence_responder extends pcie_dma_host_sequence_base;

`uvm_object_utils(pcie_dma_host_sequence_responder)

 // A read request that still has data to be sent
 typedef struct {
   pcie_dma_id_t        requester_id;
   pcie_dma_tlp_tag_t   tag;
   pcie_dma_host_addr_t addr;
   int unsigned         remaining;
 } pending_t;

 // Oldest request first
 protected pending_t pending[$];

 function new(string name = "pcie_dma_host_sequence_responder");
  super.new(name);
 endfunction


  // Send one completion at a time, so completions of different requests can mix
  virtual task body();
    pending.delete();

    forever begin
      pcie_dma_host_item_mon request;
      int unsigned           index = 0;

      // Nothing to answer: wait for the monitor
      if (pending.size() == 0) begin
        p_sequencer.request_fifo.get(request);
        add_request(request);
      end

      // Take every other request that already arrived
      while (p_sequencer.request_fifo.try_get(request)) begin
        add_request(request);
      end

      // Only write requests arrived, so there is nothing to answer
      if (pending.size() == 0) begin
        continue;
      end

      if (p_sequencer.agent_config.reorder_cpl) begin
        index = $urandom_range(pending.size() - 1, 0);
      end

      if (index != 0) begin
        p_sequencer.agent_config.num_reordered_cpls++;
      end

      send_next_completion(index);
    end
  endtask

 // Send one completion that carries the requested error
    protected virtual task send_error_completion(pcie_dma_id_t req_requester_id, pcie_dma_tlp_tag_t req_tag, int unsigned total_bytes, pcie_dma_host_addr_t addr);

      pcie_dma_host_agent_config config_h = p_sequencer.agent_config;
      pcie_dma_host_item_drv     cpl      = pcie_dma_host_item_drv::type_id::create("cpl");
      pcie_dma_tlp_len_dw_t      cpl_length_dw;

      config_h.inject_cpl_error           = 0;

      cpl_length_dw = (config_h.inject_status == PCIE_DMA_CPL_STATUS_SC) ? 1 : 0;

      start_item(cpl);

      if (!cpl.randomize() with {
            requester_id == req_requester_id;
            tag          == req_tag;
            length_dw    == cpl_length_dw;
            byte_count   == total_bytes;
            lower_addr   == addr[6:0];
            completer_id == 16'h0000;
            status       == config_h.inject_status;
            error        == config_h.inject_error;
          }) begin
        `uvm_fatal("RANDOMIZE_ERROR", "Could not randomize the error completion")
      end

     if (cpl_length_dw == 1) begin
       cpl.data.push_back(32'hDEAD_BEEF);
     end

     finish_item(cpl);
    endtask

 // Find which bytes were really requested, using the length and the byte enables.
    // first_offset: the first requested byte inside the first dword.
    // total_bytes:  the number of requested bytes.
 protected virtual function void get_requested_range(pcie_dma_host_item_mon request,output int unsigned first_offset, output int unsigned total_bytes);
      int first_bit = 0;
      int last_bit  = 0;

      // Position of the first and the last enabled byte in the first dword
      for (int i = 3; i >= 0; i--) begin
        if (request.first_be[i]) first_bit = i;
      end

      if (request.length_dw == 1) begin
        // One dword only: the first byte enables say everything
        for (int i = 0; i < 4; i++) begin
          if (request.first_be[i]) last_bit = i;
        end

        first_offset = first_bit;

        // A read with no byte enabled still gets one dword back (PCIe rule)
        total_bytes  = (request.first_be == 0) ? 1 : (last_bit - first_bit + 1);
      end
      else begin
        // Many dwords: the last byte enables tell where the last dword ends
        for (int i = 0; i < 4; i++) begin
          if (request.last_be[i]) last_bit = i;
        end

        first_offset = first_bit;
        total_bytes  = request.length_dw * 4 - first_bit - (3 - last_bit);
      end
 endfunction

    // Remember what a read request asked for, write requests are ignored
    protected virtual function void add_request(pcie_dma_host_item_mon request);
      pending_t    entry;
      int unsigned first_offset;
      int unsigned total_bytes;

      if (request.tlp_type != PCIE_DMA_TLP_MEM_READ) begin
        return;
      end

      get_requested_range(request, first_offset, total_bytes);

      entry.requester_id = request.requester_id;
      entry.tag          = request.tag;
      entry.addr         = request.address + first_offset;
      entry.remaining    = total_bytes;

      pending.push_back(entry);
    endfunction

     // Send one completion of the chosen request, cut at the RCB boundary
    protected virtual task send_next_completion(int unsigned index);
      pending_t              entry = pending[index];
      int unsigned           rcb   = p_sequencer.agent_config.get_rcb_128b() ? 128 : 64;
      int unsigned           chunk;
      int                    offset;
      pcie_dma_tlp_len_dw_t  cpl_length_dw;
      pcie_dma_byte_count_t  cpl_byte_count;
      pcie_dma_lower_addr_t  cpl_lower_addr;
      pcie_dma_host_item_drv cpl;

      // An error ends the request, so no good data follows it
      if (p_sequencer.agent_config.inject_cpl_error) begin
        pending.delete(index);
        send_error_completion(entry.requester_id, entry.tag, entry.remaining, entry.addr);
        return;
      end

      // Bytes of this completion: up to the next RCB boundary, or what is left
      chunk = rcb - (entry.addr % rcb);

      if (chunk > entry.remaining) begin
        chunk = entry.remaining;
      end

      offset         = entry.addr[1:0];
      cpl_length_dw  = (offset + chunk + 3) / 4;
      cpl_byte_count = entry.remaining;
      cpl_lower_addr = entry.addr[6:0];

      cpl = pcie_dma_host_item_drv::type_id::create("cpl");

      start_item(cpl);

      // The fields come from the request, the delays stay random
      if (!cpl.randomize() with {
            requester_id == entry.requester_id;
            tag          == entry.tag;
            length_dw    == cpl_length_dw;
            byte_count   == cpl_byte_count;
            lower_addr   == cpl_lower_addr;
            completer_id == 16'h0000;
          }) begin
        `uvm_fatal("RANDOMIZE_ERROR", "Could not randomize the completion")
      end

      fill_data(cpl, entry.addr, chunk);

      finish_item(cpl);

      // Update the request, and forget it when all its bytes were sent
      pending[index].addr      = entry.addr + chunk;
      pending[index].remaining = entry.remaining - chunk;

      if (pending[index].remaining == 0) begin
        pending.delete(index);
      end
    endtask

/*
// Answer one read request with one or more completions.
// The data is cut at the RCB boundaries (64 or 128 bytes), like a real host.
 protected virtual task respond_to_read(pcie_dma_host_item_mon request);
      int unsigned            first_offset;
      int unsigned            total_bytes;
      int unsigned            remaining;
      int unsigned            rcb;
      pcie_dma_host_addr_t    addr;
      pcie_dma_id_t           req_requester_id;
      pcie_dma_tlp_tag_t      req_tag;
      pcie_dma_tlp_len_dw_t   cpl_length_dw;
      pcie_dma_byte_count_t   cpl_byte_count;
      pcie_dma_lower_addr_t   cpl_lower_addr;

      get_requested_range(request, first_offset, total_bytes);

      rcb       = p_sequencer.agent_config.get_rcb_128b() ? 128 : 64;
      addr      = request.address + first_offset;
      remaining = total_bytes;

      // Fields copied from the request to every completion
      req_requester_id = request.requester_id;
      req_tag          = request.tag;

      // A bad completion ends the request, so no good data follows it
      if (p_sequencer.agent_config.inject_cpl_error) begin
        send_error_completion(req_requester_id, req_tag, total_bytes, addr);
        return;
      end

      while (remaining > 0) begin
        int unsigned           chunk;
        int                    offset;
        pcie_dma_host_item_drv cpl;

        // Bytes of this completion: up to the next RCB boundary, or what is left
        chunk = rcb - (addr % rcb);

        if (chunk > remaining) begin
          chunk = remaining;
        end

        offset         = addr[1:0];
        cpl_length_dw  = (offset + chunk + 3) / 4;
        cpl_byte_count = remaining;
        cpl_lower_addr = addr[6:0];

        cpl = pcie_dma_host_item_drv::type_id::create("cpl");

        start_item(cpl);

        // The fields come from the request. The delays stay random (default constraints).
        if (!cpl.randomize() with {
              requester_id == req_requester_id;
              tag          == req_tag;
              length_dw    == cpl_length_dw;
              byte_count   == cpl_byte_count;
              lower_addr   == cpl_lower_addr;
              completer_id == 16'h0000;
            }) begin
          `uvm_fatal("RANDOMIZE_ERROR", "Could not randomize the completion")
        end

        fill_data(cpl, addr, chunk);

        finish_item(cpl);

        addr      = addr + chunk;
        remaining = remaining - chunk;
      end
 endtask
*/

 // Read the bytes of this completion from the host memory and pack them in dwords.
    // The first dword starts at the dword aligned address: the bytes before the
    // first requested byte are padding (zeros).
    protected virtual function void fill_data(pcie_dma_host_item_drv cpl, pcie_dma_host_addr_t addr, int unsigned chunk);
      pcie_dma_host_memory::Byte_q_t bytes;
      int offset     = addr[1:0];
      int num_dwords = (offset + chunk + 3) / 4;

      bytes = p_sequencer.memory.read_list_of_bytes(addr, chunk);

      for (int i = 0; i < num_dwords; i++) begin
        bit [31:0] dword = 0;

        for (int j = 0; j < 4; j++) begin
          int k = 4 * i + j - offset;

          if ((k >= 0) && (k < chunk)) begin
            dword[8*j +: 8] = bytes[k];
          end
        end

        cpl.data.push_back(dword);
      end
    endfunction

endclass

`endif