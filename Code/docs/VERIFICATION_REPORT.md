# Verification Report

**Run date:** 2026-10-19  
**Simulator:** Icarus Verilog (`iverilog`/`vvp`), `-g2001`  
**Regression command:** `powershell.exe -NoProfile -ExecutionPolicy Bypass -File tb/run_regression.ps1`

The regression script compiles each testbench top separately, runs the simulation, requires a PASS message, and stops if compile/runtime fails or FAIL appears. Assertions compare with case inequality (`!==`) so X/Z are caught too. Clocked testbenches sample results after `@(posedge clk); #1` to avoid races with nonblocking assignments.

The unit, integration, demo and wrapper testbenches write VCD waveforms to `out/`: `waveform_alu.vcd`, `waveform_control_unit.vcd`, `waveform_immediate_gen.vcd`, `waveform_memory.vcd`, `waveform_cpu.vcd`, `waveform_demo_sum.vcd` and `waveform_fpga_debug_wrapper.vcd`. They hold the signals worth observing (clock/reset, inputs/outputs, PC/datapath and status, depending on the test), not a dump of the whole RAM array. Example: open the CPU waveform with `E:\down\iverilog\bin\gtkwave.exe .\out\waveform_cpu.vcd` from the project root.

## Real results from the latest run

| Testbench | Result |
|---|---|
| `tb_alu` | PASS — 29 PASS, 0 FAIL |
| `tb_control_unit` | PASS — 28 decode checks (20 valid encodings + 8 negative encodings) |
| `tb_immediate_gen` | PASS — 12 vectors I/S/B/U/J, positive/negative offsets |
| `tb_memory` | PASS — 12 IMEM/DMEM checks; last DMEM word at byte 508 is valid, byte 512 out of range is rejected |
| `tb_cpu` | PASS — 91 assertions; 20-instruction set and fault/reset/integration cases |
| `tb_demo_sum` | PASS — 6 checks; x3=x4=DMEM[0]=55 |
| `tb_fpga_debug_wrapper` | PASS — 4 mux selections + status |

Runner finish: `ALL REGRESSION TESTS PASSED`. No fake results were used, and expected values were not edited to force a PASS.

## Instruction coverage in CPU integration

| Instruction | Main test / expected |
|---|---|
| ADD | x3=8; wrap `0x7fffffff + 1 = 0x80000000`; `rs1=rs2`, `rs2=rd` |
| SUB | x4=2; wrap `0 - 1 = 0xffffffff` |
| AND/OR/XOR | x5=1, x6=7, x7=6 |
| SLL/SRL/SRA | shift 0/1/31/35; `35 & 31 = 3`; signed and logical differ when bit31=1 |
| ADDI | positive/negative, x0 source, destination x0, dependent writeback |
| ANDI/ORI/XORI | immediate `-1` checks sign extension |
| LW/SW | two word addresses; load-after-store; alignment/range errors do not write |
| BEQ/BNE | taken/not-taken, forward/backward; not-taken offset 2 does not fault |
| JAL | link=PC+4, target, misaligned/out-of-range target blocks the link |
| JALR | link/target; `rs1=rd`; bit1 target misalignment; out-of-range target blocks the link |
| LUI/AUIPC | upper immediate; AUIPC at a non-zero PC |

Negative cases cover unsupported opcodes, out-of-scope SLT, wrong R-type funct7, out-of-scope shift-immediate, wrong LOAD/STORE funct3; misaligned/out-of-range LW/SW; JAL/JALR/branch targets; x0; sticky halted/reset recovery; and DMEM unchanged on fault.

## Memory unit test

- IMEM checks address 0, the last in-range word, an unaligned byte address, and address `1024`, exactly at the end of range, rejected.
- Default DMEM 128×32: checks synchronous write/asynchronous read at word 0, word 1 and last word 127 (byte address 508); byte address 512 is reported out-of-range and the write does not alias back to word 0.
- RAM contents are seeded in the testbench when needed. RTL does not assume DMEM starts at 0.

## Warnings observed

- Icarus warns the `$readmemh` file has fewer lines than the 256-word ROM. This warning is real: ROM not written in the file is uninitialized. Test programs end in a loop; the regression testbench loads the full region it uses.
- `-Wall` warns RTL modules declare no timescale while testbenches do. This is not a compile error or functional failure; a shared directive could be added to remove the warning, but it does not affect synthesizable logic.

## Not yet measured/verified

- No coverage engine or formal proof; tests are directed simulation.
- No Gowin synthesis, timing, Fmax, resource utilization or board test was run, because Gowin EDA is not in PATH or the locations checked, and the workspace lacks device/board constraints.
- CPI=1 is the single-cycle structure of the RTL model for valid instructions, not a hardware frequency/performance measurement. A faulty instruction stops the CPU.
