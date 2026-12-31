# PCIe DMA Verification using SystemVerilog and UVM

A self-checking UVM verification environment for the open-source **`dma_if_pcie`** DMA engine from Alex Forencich's [`verilog-pcie`](https://github.com/alexforencich/verilog-pcie) project. The verification is performed at the **PCIe Transaction Layer (TLP level)**, covering both DMA read and write paths.

> **Project focus:** Verify that descriptors are translated into legal PCIe requests, that data is transferred byte-for-byte between Host Memory and the DMA's local RAM, that completion errors are reported correctly, and that the engine recovers after reset.

**Author:** Nour Ibrahim El Morsy Omar  
**Tools:** SystemVerilog · UVM · QuestaSim  
**DUT:** `dma_if_pcie` — read path, write path,Root complex agent and immediate-write support

---

## Table of Contents

- [Project Overview](#project-overview)
- [Design Under Test](#design-under-test)
- [Configuration](#configuration)
- [Verification Environment Architecture](#verification-environment-architecture)
- [Host / Root Complex Model](#host--root-complex-model)
- [Read and Write Data Flows](#read-and-write-data-flows)
- [Checking Strategy](#checking-strategy)
- [Assertions](#assertions)
- [Functional Coverage](#functional-coverage)
- [Test Scenarios](#test-scenarios)
- [Fault Injection and Testbench Validation](#fault-injection-and-testbench-validation)
- [Debugging Case Study: Write Scoreboard Timing](#debugging-case-study-write-scoreboard-timing)
- [Simulation Results](#simulation-results)
- [Repository Structure](#repository-structure)
- [Running the Tests](#running-the-tests)
- [Project Scope and Notes](#project-scope-and-notes)
- [Reference Design](#reference-design)

---

## Project Overview

The goal of this project was to build a self-checking verification environment for an open-source PCIe DMA engine that does not ship with this project-specific verification environment.

The testbench verifies the DMA from descriptor submission through PCIe Transaction Layer Packets and completion handling, to the final data stored in Host Memory or local RAM. It checks more than whether a transaction completes: it verifies the transferred bytes, request formatting and splitting, byte enables, descriptor status, error handling, ordering behavior, reset behavior, and recovery.

The environment includes:

- Three UVM agents: Read Descriptor, Write Descriptor, and Host.
- A byte-accurate Host Memory model and a 64 KB local RAM model.
- A PCIe Host / Root Complex responder that decodes requests and returns completions.
- A reference model that predicts the expected contents of both memories.
- A scoreboard that checks data, descriptor status, and unexpected writes.
- Protocol monitors, SystemVerilog Assertions, and functional coverage.
- Directed, constrained-random, error-injection, out-of-order, reset, and immediate-write tests.

## Design Under Test

The DUT is **`dma_if_pcie`** from [`alexforencich/verilog-pcie`](https://github.com/alexforencich/verilog-pcie).

The project verifies these operating modes:

| Operation | Data movement | Description |
|---|---|---|
| DMA Read | Host Memory → local RAM | The DMA issues PCIe Memory Read Requests, receives Completion TLPs, and writes the returned data into local RAM. |
| DMA Write | local RAM → Host Memory | The DMA reads data from local RAM and sends PCIe Memory Write TLPs to Host Memory. |
| Immediate Write | Descriptor → Host Memory | The write payload is supplied as part of the descriptor rather than being read from local RAM. |

Each descriptor has a status result that is observed by the corresponding descriptor-side monitor and checked by the scoreboard.

## Configuration

The DUT and testbench use the following configuration for the reported runs:

| Parameter | Configuration |
|---|---:|
| TLP data width | 256 bits |
| TLP header width | 128 bits |
| Clocking | Single clock |
| Local RAM model size | 64 KB |
| Maximum Payload Size (MPS) | 128 bytes |
| Maximum Read Request Size (MRRS) | 128 bytes |
| Read Completion Boundary (RCB) | 64 bytes |
| PCIe request tag width | 8 bits |
| Immediate writes | Enabled |

With a 128-byte MPS/MRRS configuration, the maximum request payload or read-request size is 32 DWORDs. Descriptors larger than the applicable limit are transferred as multiple TLPs.

## Verification Environment Architecture

### Stimulus and DUT side

The UVM environment contains one agent for each interface:

1. **Read Descriptor Agent** — drives read descriptors and monitors their returned status.
2. **Write Descriptor Agent** — drives write descriptors, including immediate writes, and monitors their returned status.
3. **Host Agent** — models the PCIe Host / Root Complex side. It observes request TLPs, responds to read requests with Completion TLPs, and accepts write requests into the Host Memory model.

The `dma_if_pcie` DUT is connected to the descriptor interfaces, the PCIe TLP interface, and the local RAM model.

### Checking path

The checking path is separate from stimulus generation:

- **Monitors** observe completed descriptors and PCIe request traffic.
- **Reference Model** maintains the expected byte images for local RAM and Host Memory.
- **Scoreboard** compares the actual results against the model, validates descriptor status, and detects writes that were not requested by any descriptor.
- **Coverage Collector** samples descriptor and request-TLP activity.

The model is updated from the observed descriptor activity and the expected data movement. For local RAM checks, the scoreboard reads the actual DUT RAM through a simulation backdoor rather than trusting a value reported by the DUT.

## Host / Root Complex Model

The Host Agent acts as a simplified PCIe Root Complex model for the Transaction Layer scenarios exercised by this testbench.

### Request decoding

The Host Monitor decodes the request header, including:

- Format (`Fmt`) and Type (`Type`).
- TLP Length.
- Request Tag.
- First and Last DWORD Byte Enables.
- Request address, extracted from the appropriate header DWORDs for 3DW or 4DW formats.

### Read request handling

For each Memory Read Request, the responder determines the requested byte range from the request length and byte enables, retrieves the corresponding bytes from Host Memory, and returns Completion TLPs associated with the original request tag.

A response is split at the configured RCB boundary. With the project configuration, the RCB is 64 bytes. A request can therefore be answered by multiple completions, and the DUT must reassemble the returned data correctly.

### Completion reordering

When completion reordering is enabled, the responder can select pending requests in a different order from the order in which they arrived. The testbench counts reordered completions and includes a test that fails if the run does not actually exercise reordering.

### Completion error injection

The Host Agent can inject one completion error at a time. The tested cases are:

- Unsupported Request (UR).
- Completer Abort (CA).
- Poisoned Completion data.
- Completion timeout.
- Function Level Reset (FLR).

The descriptor status reported by the DUT is checked against the expected status for each case.

### Write request handling and backpressure

For Memory Write Requests, the Host model writes only the bytes enabled by the request's byte enables into a byte-accurate Host Memory model. It also records every address written, which allows the testbench to detect unexpected writes.

The Host can apply backpressure by holding the request-channel `ready` signal low for approximately 30% of the randomized opportunities. This checks that the DUT holds the request TLP stable until the transfer is accepted.

## Read and Write Data Flows

### DMA Read: Host Memory to local RAM

1. The Read Descriptor Agent drives a descriptor containing the PCIe address, local RAM address, transfer length, and tag.
2. The DUT generates Memory Read Request TLPs. Requests are split according to the configured read-request limit and the 4 KB boundary.
3. The Host model decodes each request, fetches the requested bytes, and splits the response at the RCB boundary.
4. Completion TLPs are returned, potentially out of order. The DUT associates them with their requests using the tags and reassembles the data.
5. The returned bytes are written into local RAM using the appropriate byte enables.
6. The descriptor status is returned and the scoreboard compares the actual local RAM contents against the reference model, byte by byte.

### DMA Write: local RAM to Host Memory

1. The Write Descriptor Agent drives a descriptor describing the PCIe destination address, local RAM source address, and transfer length. The local RAM is preloaded with the expected source data.
2. The DUT reads the local RAM and generates Memory Write TLPs, splitting transfers at the applicable MPS and 4 KB boundaries.
3. The Host model accepts the write TLPs, applies the byte enables, stores the enabled bytes in Host Memory, and records the addresses written.
4. The scoreboard waits until the expected number of bytes has actually arrived in Host Memory before comparing the descriptor's data.
5. At the end of the test, the full local RAM model is compared to catch writes outside the expected descriptor ranges.

### Immediate Write

Immediate-write descriptors carry their data in the descriptor itself. The testbench mixes immediate writes with normal RAM-based writes and checks the resulting Host Memory contents, including cases that cross a 4 KB boundary.

## Checking Strategy

The testbench uses multiple independent checks so that a single checker is not responsible for detecting every class of failure.

| Check | What it verifies |
|---|---|
| Read data comparison | Every byte written by a read descriptor matches the reference model's expected local RAM byte. The actual DUT RAM is read through a backdoor. |
| Write data comparison | Every expected byte has arrived in Host Memory and matches the reference model. The comparison waits for the expected byte count instead of assuming that descriptor status means the final TLP has already been accepted. |
| Descriptor status | The reported status matches the expected status, including the explicitly injected completion error cases. |
| Unexpected Host writes | Every Host Memory address written by the Host model must belong to a range requested by a descriptor. An unrequested byte is an error. |
| Full local RAM comparison | The complete 64 KB RAM is checked at the end of the test to catch writes outside the descriptor ranges. |
| PCIe request protocol checks | Request TLPs must obey the configured maximum size, must not cross a 4 KB boundary, must use 4DW format for addresses above 4 GB, and must have legal byte enables. |

### RAM backdoor checking

The scoreboard reads the actual local RAM hierarchy using the UVM HDL backdoor mechanism. The RAM is organized into rows and segments; the address is decoded into the corresponding row, segment, and byte position. This provides a direct check of the stored DUT data without relying on a bus readback path.

The environment also includes a RAM resynchronization operation used after a reset interrupts a read. A partially completed read can leave the physical RAM and the reference model at different points; the resynchronization reloads the model from the actual RAM so that later checks start from the real post-reset contents.

## Assertions

The project contains **13 SystemVerilog Assertions** placed in the interfaces. They check protocol behavior at the same interface boundaries used by the DUT.

The assertion set covers:

- **Read request stability:** while a read request is stalled by backpressure, its header and sequence information remain stable until acceptance.
- **Write request stability:** while a write request is stalled, its header, data, and strobes remain stable.
- **Completion stability:** a Completion TLP held while the DUT is not ready remains stable.
- **Known request headers:** valid read and write request headers must not contain X or Z values.
- **Descriptor stability:** read and write descriptors held while `ready` is low must not change.
- **Known status values:** valid read and write status fields must not contain X or Z values.
- **Reset behavior:** the relevant valid signals must be low while reset is asserted.

These assertions target issues such as a TLP changing while stalled, dropped or reordered data beats, unknown header fields, a descriptor changing before acceptance, unknown status fields, and traffic leaking out of reset.

## Functional Coverage

The project uses two covergroups: one for completed descriptors and one for request TLPs. Together they contain **81 functional coverage bins**.

The coverage model samples:

- Read and write direction.
- Descriptor and request lengths, using length bins.
- First and Last Byte Enable values and byte-enable offsets.
- 4 KB boundary crossing and non-crossing cases.
- 3DW and 4DW request headers.
- TLP type and request length in DWORDs.
- Cross coverage between selected descriptor and request attributes.

The coverage plan includes all 16 byte-enable combinations and cases designed to exercise different lengths and 4 KB crossings with both 3DW and 4DW addresses.

An illegal request-length bin is used to flag a request larger than the configured 32-DWORD maximum. This makes a request that violates the MPS configuration a coverage error rather than allowing it to pass unnoticed.

## Test Scenarios

The regression contains **nine self-checking tests**. Each test has a timeout so that a hang fails the run instead of leaving the simulation stalled indefinitely.

| Test | Scenario | Main checks / intent |
|---|---|---|
| `rd_desc_simple` | One 64-byte read descriptor. | Basic read path, returned descriptor status, and byte-for-byte local RAM comparison. |
| `rd_desc_random` | 16 reads in flight, each using its own 4 KB local RAM slot. Random lengths, 4DW addresses, and page crossings are exercised. | Multiple outstanding reads, address handling, splitting, and data integrity. |
| `wr_desc_simple` | Preloads 64 bytes into local RAM and sends one write descriptor. | Basic write path and Host Memory comparison. |
| `wr_desc_random` | 16 random write descriptors, each with its own preloaded local RAM slot. | Multiple writes, data integrity, and request handling under varied descriptor values. |
| `rd_error` | Injects five bad-completion cases: UR, CA, poisoned, timeout, and FLR. | Each completion error must produce its corresponding expected descriptor status. |
| `rd_reorder` | Sends 32 reads and returns completions out of order. | Correct handling of out-of-order completions; the test fails if no reordering is observed. |
| `reset` | Runs traffic in five rounds, interrupts traffic with reset, then performs a clean read and write to check recovery. | Reset during traffic, cleanup/resynchronization, and post-reset operation. |
| `wr_imm` | Mixes 40 immediate writes with normal writes; every eighth immediate write crosses a 4 KB boundary. | Immediate-write handling and boundary behavior. |
| `coverage_holes` | Targets all 16 byte-enable combinations, every configured length bin, and 4 KB crossings using 3DW and 4DW headers. | Closes planned coverage holes and checks request legality. |

## Fault Injection and Testbench Validation

To demonstrate that the verification environment can detect realistic RTL faults, three one-line faults were injected into separate working copies of the RTL. The original RTL was kept as the known-good reference. Each faulty build was run against the regression, and the expected checker had to report the failure. The original RTL was then restored and the regression rerun.

| Injected fault | RTL location / change | Test that detects it | Detection mechanism |
|---|---|---|---|
| 4 KB boundary calculation fault | `rtl/dma_if_pcie_wr.v`: changed the boundary comparison shift from `>> 12` to `>> 13`. | `coverage_holes` | The Host protocol monitor detects a write request that crosses a 4 KB boundary. |
| Incorrect completion status mapping | `rtl/dma_if_pcie_rd.v`: changed the unsupported-request path so that it reports Completer Abort instead of Unsupported Request. | `rd_error` | The scoreboard detects that the actual descriptor status does not match the expected UR status. |
| Corrupted read data | `rtl/dma_if_pcie_rd.v`: inverted one bit in `ram_wr_cmd_data_int`. | `rd_desc_simple` | The byte-level read scoreboard reports the first mismatching RAM address and the expected and actual byte values. |

The three faults exercise different detection mechanisms: a protocol monitor, a status checker, and a data-integrity checker. This is important because passing a testbench regression alone does not show that every checker is capable of detecting a fault.

## Debugging Case Study: Write Scoreboard Timing

During development, enabling randomized backpressure exposed a mismatch in the write scoreboard. A write descriptor appeared to mismatch across all 40 bytes, but the issue was in the testbench timing rather than in the DUT.

**Root cause:** the DUT reports descriptor status when the last data word enters its output register. With backpressure active, the final TLP can still be waiting for the Host to assert `ready` and accept it. The scoreboard was comparing Host Memory as soon as the status arrived, before all expected bytes had necessarily been stored.

**Correction:** the write check now waits until the Host model has actually received the expected byte count. A UVM objection keeps the test alive until the comparison can complete, and a 10 µs timeout makes a genuine missing-data condition fail rather than hang.

This was an important verification lesson: a scoreboard must compare at the correct transaction-completion point, not merely at the earliest status indication available in the design.

## Simulation Results

The results below are from the completed project runs documented in the presentation.

| Metric | Result |
|---|---:|
| Regression tests passed on original RTL | **9 / 9** |
| UVM errors on original RTL | **0** |
| Functional coverage | **81 / 81 bins (100%)** |
| Out-of-order completions exercised | **448** |
| Completion error types checked | **5 / 5** |
| Data compared across the reorder and error runs | **29,023 bytes** |
| Reset recovery | Passed on **three seeds** |
| Injected RTL faults detected | **3 / 3** |

The original RTL passed the complete nine-test regression with zero UVM errors. Each of the three injected faulty builds failed through its intended checker.

## Repository Structure

The source archive is organized into the following main directories:

```text
pcie-dma-uvm-verification/
├── README.md
├── docs/
│   └── PCIe_DMA_Verification_TLP_Nour.pdf
├── rtl/
│   ├── dma_if_pcie.v
│   ├── dma_if_pcie_rd.v
│   └── dma_if_pcie_wr.v
└── tb/
    ├── testbench.sv
    ├── env/
    │   ├── pcie_dma_env.sv
    │   ├── pcie_dma_model.sv
    │   ├── pcie_dma_scoreboard.sv
    │   ├── pcie_dma_coverage.sv
    │   └── pcie_dma_pkg.sv
    ├── host_agent/
    │   ├── Host agent, driver, monitor, sequencer and responder
    │   ├── Host interface, transaction items and configuration
    │   ├── Host Memory model and write handler
    │   └── Host package and supporting types
    ├── rd_desc_agent/
    │   └── Read Descriptor agent, driver, monitor, sequencer, interface and sequences
    ├── wr_desc_agent/
    │   └── Write Descriptor agent, driver, monitor, sequencer, interface and sequences
    ├── models/
    │   └── dma_psdpram.v
    └── tests/
        ├── pcie_dma_test_rd_desc_simple.sv
        ├── pcie_dma_test_rd_desc_random.sv
        ├── pcie_dma_test_wr_desc_simple.sv
        ├── pcie_dma_test_wr_desc_random.sv
        ├── pcie_dma_test_rd_error.sv
        ├── pcie_dma_test_rd_reorder.sv
        ├── pcie_dma_test_reset.sv
        ├── pcie_dma_test_wr_imm.sv
        ├── pcie_dma_test_coverage_holes.sv
        └── pcie_dma_test_pkg.sv
```

The Host Agent and descriptor-agent directories contain the individual SystemVerilog components shown above; the tree abbreviates their filenames to keep the overview readable.

## Running the Tests

The project was developed and debugged using **QuestaSim**. The simulation top is `testbench` and the testbench uses UVM test selection.

A typical run is selected through the UVM test name after the required SystemVerilog packages, interfaces, agents, environment, test classes, RAM model, and RTL dependencies have been compiled into the Questa `work` library.

For example, from a compiled simulation directory, the top-level simulation can be launched with:

```text
vsim -c work.testbench
```

Select a test using the testbench's registered UVM test class name (for example, the class corresponding to `rd_desc_simple`). The complete compile file list and exact compile order must match the RTL dependencies and Questa/UVM installation used for the run; they should be maintained with the project when preparing a reproducible setup script.

## Project Scope and Notes

- This is a **Digital Verification** project. The work focuses on building and validating the UVM testbench for the existing open-source DMA RTL; it is not a redesign of the DMA engine.
- Verification is performed at the **PCIe Transaction Layer / TLP level**. The project does not claim to verify the PCIe electrical, PHY, or full Link Training and Status State Machine behavior.
- The 3DW/4DW, MPS, MRRS, RCB, byte-enable, tag, completion, and 4 KB boundary scenarios are exercised within the configured testbench environment.
- The RTL files originate from the upstream `verilog-pcie` project. Preserve the upstream copyright and license notices when redistributing those files, and include the applicable upstream license file when publishing the RTL source.
- Simulation outputs such as generated work libraries, waveform databases, logs, and temporary backup files are not required as source deliverables. Keep the repository focused on source, documentation, and reproducible setup files.

## Reference Design

- **Upstream RTL:** [alexforencich/verilog-pcie](https://github.com/alexforencich/verilog-pcie)
- **Design under test:** `dma_if_pcie`
- **Project presentation:** `docs/PCIe_DMA_Verification_TLP_Nour.pdf`

---

*Developed by Nour Ibrahim El Morsy Omar · December 2026*
