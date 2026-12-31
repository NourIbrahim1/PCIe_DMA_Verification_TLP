
`ifndef PCIE_DMA_HOST_MEMORY_SV
  `define PCIE_DMA_HOST_MEMORY_SV

// Description: Model of the host memory (byte addressable, 64 bit addresses)
class pcie_dma_host_memory extends uvm_object;

// The memory itself: one byte per entry, indexed by the byte address.
// An associative array stores only the bytes that were used,
// so a 64 bit address space does not need a huge array.
protected bit[7:0] mem[pcie_dma_host_addr_t];

// Type of a list of bytes (used to read and write many bytes at once)
typedef bit[7:0] Byte_q_t[$];

`uvm_object_utils(pcie_dma_host_memory)

function new(string name = "pcie_dma_host_memory");
super.new(name);
endfunction

// Write one byte
 virtual function void write_one_byte(pcie_dma_host_addr_t addr, bit[7:0] data);
 mem[addr] = data;
 endfunction

// Read one byte.
// If nobody used this address before, create a random value and keep it,
// so every later read of the same address returns the same value.
 virtual function bit[7:0] read_one_byte(pcie_dma_host_addr_t addr);

 if(!mem.exists(addr)) begin
  mem[addr] = $urandom_range(255, 0);
 end

return mem[addr];
endfunction

// Write a list of bytes, starting at the given address
 virtual function void write_list_of_bytes(pcie_dma_host_addr_t addr, Byte_q_t data);

  foreach(data[i]) begin
   write_one_byte(addr + i, data[i]);
  end

 endfunction

// Read a list of bytes, starting at the given address
 virtual function Byte_q_t read_list_of_bytes(pcie_dma_host_addr_t addr, int unsigned num_of_bytes);
 
 Byte_q_t result;
 
 for(int i = 0; i < num_of_bytes; i++) begin
 result.push_back(read_one_byte(addr + i));
 end

 return result;
 endfunction

// Was this byte written or read before? -> Return 1 if used
 virtual function bit is_used(pcie_dma_host_addr_t addr);
  return mem.exists(addr);
 endfunction

// Number of bytes that were used until now
 virtual function int unsigned get_num_bytes_used();
  return mem.num();
 endfunction

// Forget everything (the next reads will create new random values)
 virtual function void clear();
  mem.delete();
 endfunction

 virtual function string convert2string();
  return $sformatf("host memory: %0d bytes used", get_num_bytes_used());
 endfunction

endclass

`endif