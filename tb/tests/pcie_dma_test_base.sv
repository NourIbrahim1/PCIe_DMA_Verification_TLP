
`ifndef PCIE_DMA_TEST_BASE_SV
  `define PCIE_DMA_TEST_BASE_SV


class pcie_dma_test_base extends uvm_test;

// The environment that every test uses
pcie_dma_env env;

`uvm_component_utils(pcie_dma_test_base)

function new(string name = "pcie_dma_test_base", uvm_component parent = null);
  super.new(name, parent);
endfunction

virtual function void build_phase(uvm_phase phase);
 super.build_phase(phase);

 env = pcie_dma_env::type_id::create("env",this);

endfunction

endclass

`endif