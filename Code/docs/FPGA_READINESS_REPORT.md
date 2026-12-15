# Gowin FPGA Readiness Report

**Assessment date:** 2026-10-19  
**Target family:** Gowin GW5A.  
**Part number the user gave in an earlier conversation:** `GW5A-LV25UG324C2/I1` (device `GW5A-25A`, package `UBGA324`, speed `C2/I1`). This is not yet set up in the Gowin project/workspace to check against. **Board name/revision, schematic, clock and pinout are still missing.** `constraints/` is empty.

## Current status

| Item | Status |
|---|---|
| Verilog-2001 compile/simulation | Icarus regression ran successfully |
| Gowin EDA synthesis/P&R | Not run; no Gowin EDA executable found in PATH or the install folders checked |
| Device/package | Part number given by the user; no Gowin project/report yet to confirm the actual target |
| Board, clock, reset polarity, I/O | Unknown |
| Pin constraints/timing constraints | No files in `constraints/` |
| Resource/timing/Fmax | No numbers yet, and none should be guessed |
| FPGA wrapper | `fpga_debug_wrapper` exists, compile/sim PASS with the default 128-word DMEM; not mapped to board pins |
| IF0008 reported earlier | DMEM was cut from 1024 to 128 words, shrinking the array from 32,768 to 4,096 bits; Gowin has not been re-run, so the error is not confirmed fixed |

## Synthesis compatibility audit

The modules use synthesizable Verilog-2001 RTL: `always @(*)` for combinational logic with default assignments, `always @(posedge clk)` for state, and nonblocking assignments in sequential blocks. No `always_comb`, `always_ff`, interface/package, or testbench constructs appear in the synthesizable source. Icarus compiles both `fpga_debug_wrapper` and the full core with `-g2001`.

`$readmemh` sits in the instruction ROM initial block, with default parameter `MEM_FILE="src/program.mem"`. If the Gowin project lives in its own folder, keep the file at the relative path `src/program.mem` from the project working directory, or override `MEM_FILE` to match the real layout. This is a common way to initialize ROM in an FPGA flow, but the path and the ROM inference result need checking with the actual Gowin EDA version. DMEM and the register file are not initialized by RTL; DMEM has no reset, RF reset is synchronous.

## RAM inference and the single-cycle tradeoff

- IMEM 256×32: ROM read asynchronously from `PC`; contents come from parameter `MEM_FILE`, default `src/program.mem`.
- DMEM 128×32 by default (4,096 bits = 512 bytes): synchronous write, asynchronous read; byte address 508 is the last valid word, 512 is out of range. `DMEM_SIZE` can still be reconfigured if it needs to grow.
- Register file 32×32: two asynchronous read ports and one synchronous write port; reset clears the whole register array.

Asynchronous IMEM/DMEM reads are a real risk for BSRAM inference, because block memory primitives have specific modes, clocks and latency. The tool may use Distributed RAM or LUT/Flip-Flop instead, or may not recognize the wanted pattern. Do not claim BSRAM is used until the Gowin synthesis report says so. The RF, with several read ports and a full-array reset, can also affect memory inference.

Cutting DMEM from 1024×32 (32,768 bits) to 128×32 (4,096 bits) removes 28,672 bits of array capacity, a reduction of 87.5%. This aims to cut the DFF count synthesis reported for `mem`. **It does not yet prove IF0008 is fixed** before Gowin Synthesis is re-run, because total DFF also includes the register file and other state.

The expected longest critical path is LW: PC register → asynchronous IMEM → decode/control and RF read/immediate → address adder → asynchronous DMEM read → writeback mux → RF setup. This is read from the RTL structure. **It is not a timing report.**

To keep CPI=1 / Single-Cycle, memory has not been moved to synchronous read, and no pipeline/stall/FSM has been added. If the device/tool cannot map asynchronous RAM within resource/timing limits, the options are: keep the size small and use logic/distributed memory if it fits, use suitable external memory, or build a new architecture version using synchronous BSRAM with its latency/multi-cycle/pipeline stated openly. Do not mix one-cycle BSRAM latency into the current core and still call it the same Single-Cycle design.

Vendor documents to check: [Gowin BSRAM & SSRAM User Guide UG285](https://www.gowinsemi.com/en/document/main/database/1751/?order=DESC&page=1&support_search=&type=category), [Gowin Synthesis User Guide SUG550](https://www.gowinsemi.com/en/document/main/database/14/?page=2), and [GW5A Series Data Sheet DS1103](https://www.gowinsemi.com/en/document/main/database/2912/?page=1). The vendor pages currently list these documents; synthesis for the specific part still has to run before any mapping conclusion.

## Clock, reset and timing to prepare

- Find the clock pin and oscillator frequency from the board schematic/user guide.
- Create a clock constraint with the period/uncertainty that matches the board; do not guess values.
- Identify the reset button, polarity and debounce. The core takes a synchronous active-high reset; if the board gives an asynchronous/active-low reset, the wrapper may need a synchronizer/debounce to suit the board.
- Create pin constraints only from the schematic/pinout for the correct package and board revision; do not borrow another board's pinout.
- Declare I/O standard/voltage to match the bank and board voltage.
- After synthesis, check inferred memory and LUT/FF/BSRAM use; after place-and-route, check critical path, slack and Fmax. Do not report results before there is a tool report.

## FPGA wrapper

`fpga_debug_wrapper` takes `debug_select[1:0]`: `00=PC`, `01=instruction`, `10=ALU result`, `11=writeback`. `debug_data[31:0]` and the flags `halted/illegal_instr/misaligned/access_fault` come out of the wrapper. This is a general observation bus, not yet assigned to LED/GPIO because there is no board pinout. The demo wrapper has been checked in simulation.

## Needed from the user before implementation

1. Full part code (family, density, voltage, package, speed grade) confirmed on the chip/board.
2. Board name/model, revision, and schematic/pinout.
3. Clock source/frequency and how reset is wired.
4. Gowin EDA version/license/installation, or a synthesis report if one has already run.
5. How to observe the 32-bit debug bus (GPIO, LED multiplexing, UART or logic analyzer), based on the peripherals actually available.

No pin assignment, clock target, resource figure or Fmax was assumed in this round.
