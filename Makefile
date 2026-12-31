# PCIe DMA UVM verification, QuestaSim flow.
#
#   make compile
#   make run TEST=pcie_dma_test_rd_desc_simple
#   make regression

INC  = +incdir+tb+tb/env+tb/host_agent+tb/rd_desc_agent+tb/wr_desc_agent+tb/tests
RTL  = rtl/dma_if_pcie.v rtl/dma_if_pcie_rd.v rtl/dma_if_pcie_wr.v tb/models/dma_psdpram.v
TOP  = tb/testbench.sv
TEST ?= pcie_dma_test_rd_desc_simple
# +acc keeps the RAM visible to the scoreboard backdoor
VSIM  = vsim -c -voptargs="+acc" work.testbench

TESTS = pcie_dma_test_rd_desc_simple \
        pcie_dma_test_rd_desc_random \
        pcie_dma_test_wr_desc_simple \
        pcie_dma_test_wr_desc_random \
        pcie_dma_test_rd_error \
        pcie_dma_test_rd_reorder \
        pcie_dma_test_reset \
        pcie_dma_test_wr_imm \
        pcie_dma_test_coverage_holes

.PHONY: all compile run regression clean

all: compile

compile:
	vlib work
	vlog $(RTL)
	vlog -sv $(INC) $(TOP)

run: compile
	$(VSIM) +UVM_TESTNAME=$(TEST) -do "run -all; quit -f"

regression: compile
	@mkdir -p logs
	@for t in $(TESTS); do \
	  echo "=== $$t"; \
	  $(VSIM) +UVM_TESTNAME=$$t -l logs/$$t.log -do "run -all; quit -f" > /dev/null; \
	  grep -E "UVM_(ERROR|FATAL) :" logs/$$t.log | tail -2; \
	done

clean:
	rm -rf work logs transcript vsim.wlf *.wlf
