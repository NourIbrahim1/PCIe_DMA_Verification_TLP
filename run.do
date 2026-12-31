# QuestaSim script: compile, run one test, report coverage.
#
#   vsim -c -do "set TEST pcie_dma_test_rd_desc_simple; do run.do"
#
# The includes use bare filenames, so all six tb directories must be
# on the include path.

set INC +incdir+tb+tb/env+tb/host_agent+tb/rd_desc_agent+tb/wr_desc_agent+tb/tests

vlib work

# Verilog-2001 RTL
vlog rtl/dma_if_pcie.v rtl/dma_if_pcie_rd.v rtl/dma_if_pcie_wr.v
vlog tb/models/dma_psdpram.v

# SystemVerilog testbench
vlog -sv $INC tb/testbench.sv

# The scoreboard reads the RAM through the backdoor path
# testbench.ram.genblk1[i].mem_reg[j], so vopt must keep it visible.
if {![info exists TEST]} { set TEST pcie_dma_test_rd_desc_simple }

vsim -c -voptargs="+acc" work.testbench +UVM_TESTNAME=$TEST -do "run -all; quit -f"
