// Compile order for the PCIe DMA verification environment.
// Verilog-2001 RTL first, then the SystemVerilog top, which pulls in
// every package and interface through `include.

// Upstream DUT (alexforencich/verilog-pcie), unmodified
rtl/dma_if_pcie.v
rtl/dma_if_pcie_rd.v
rtl/dma_if_pcie_wr.v

// Upstream RAM model (alexforencich/verilog-pcie), unmodified
tb/models/dma_psdpram.v

// Testbench top: interfaces, DUT instance, RAM instance, run_test
tb/testbench.sv
