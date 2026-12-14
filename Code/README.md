# 32-bit Single-Cycle RISC-V CPU

A single-cycle CPU in **Verilog-2001** (`.v`): one valid instruction per clock cycle, combinational-read ROM/RAM, RAM write on the rising edge.

## Structure and hierarchy

```text
cpu_top
├── u_ctrl: control_unit
└── u_datapath: datapath
    ├── u_pc: pc
    ├── u_inst_mem: instruction_memory
    ├── u_imm_gen: immediate_gen
    ├── u_reg_file: register_file
    ├── u_alu: alu
    └── u_data_mem: data_memory
```

`cpu_top` is the core top. [fpga_debug_wrapper](src/fpga_debug_wrapper.v) is an optional demo top: CPU plus a mux selecting PC/instruction/ALU result/writeback for `debug_data`, with no FPGA pins yet. The CPU has 32×32-bit registers, 2 combinational read ports, 1 synchronous write port; x0 always reads 0 and never accepts writes.

## Supported instructions

The decoder accepts only these 20 instructions. Other opcodes/sub-encodings raise `illegal_instr`, hold PC, and halt the CPU until reset.

| Group | Instructions |
|---|---|
| R-type | ADD, SUB, AND, OR, XOR, SLL, SRL, SRA |
| I-type arithmetic | ADDI, ANDI, ORI, XORI |
| Memory | LW, SW (32-bit word, 4-byte aligned address) |
| Branch | BEQ, BNE |
| Jump | JAL, JALR |
| Upper immediate | LUI, AUIPC |

The ALU keeps SLT/SLTU for possible extension, but control never issues them. SLTI/SLTIU, SLLI/SRLI/SRAI, other branches, byte/halfword load/store, and MUL/DIV are unsupported and illegal. Extra ALU logic does not mean those instructions exist.

## Clock, reset, memory, and program

- `clk`: system clock. PC and the register file use the rising edge.
- `rst`: synchronous active-high. PC=0, x1–x31 cleared, x0 stays 0, error flags/`halted` cleared, all register/RAM writes blocked.
- Data RAM is **not cleared by CPU reset**. Its contents survive reset.
- IMEM: 256 words (1 KiB) by default, byte addresses from 0, combinational read.
- DMEM: 128 words × 32 bits = 4,096 bits (512 bytes) by default, byte addresses from 0, combinational read, synchronous write. `DMEM_SIZE` remains configurable.
- Only 32-bit instructions and 4-byte aligned `LW`/`SW`; little-endian words; no byte/halfword access yet.
- Addresses are fully checked before indexing; high addresses never alias to RAM start.
- `cpu_top` parameters: `MEM_FILE` (default `src/program.mem`), `IMEM_DEPTH`, `DMEM_SIZE` (default 128 words). The `.mem` path is relative to the simulator's **current working folder**. `tb_cpu` accepts `+PROGRAM=path.mem`.
- Each `.mem` line: one 32-bit hex instruction word, no `0x`. `tb/programs/program.mem` and `src/program.mem` are different files; do not swap paths.
- In Gowin, keep `program.mem` at `src/program.mem` under the project, or set `MEM_FILE` to the correct relative path. Gowin EDA was not run in this check; confirm ROM loading from your tool version's synthesis/simulation report.
- `$readmemh` loads file lines; words beyond a short file are undefined. Programs must not run into uninitialized ROM, and usually end in a loop.

On illegal instruction, misaligned fetch/data/target, or out-of-memory address, the CPU blocks that instruction's writes, holds PC there, sets the matching flag, and stays `halted` until reset — a simple debug mechanism, not a RISC-V trap. Branch targets are checked only if taken. Bad-target JAL/JALR writes no link register. JALR clears only bit 0; bit 1 set to 1 still faults alignment for 32-bit instructions.

## Running simulation with Icarus Verilog

Run from the repository root (`D:\Fall 2026\DO AN`) so `src/program.mem` resolves. Here executables are at `E:\down\iverilog\bin`; with PATH set, call `iverilog`/`vvp` directly.

```powershell
New-Item -ItemType Directory -Force out | Out-Null
E:\down\iverilog\bin\iverilog.exe -g2001 -Wall -s tb_alu -o out\tb_alu.vvp src\alu.v tb\tb_alu.v
E:\down\iverilog\bin\vvp.exe out\tb_alu.vvp

E:\down\iverilog\bin\iverilog.exe -g2001 -Wall -s tb_cpu -o out\tb_cpu.vvp src\alu.v src\register_file.v src\pc.v src\instruction_memory.v src\data_memory.v src\immediate_gen.v src\control_unit.v src\datapath.v src\cpu_top.v tb\tb_cpu.v
E:\down\iverilog\bin\vvp.exe out\tb_cpu.vvp
```

To compile and run all unit, integration, demo, and wrapper tests:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tb\run_regression.ps1
```

The unit, CPU, and demo testbenches write VCD waveforms under `out/`. For example, open the CPU waveform with GTKWave:

```powershell
E:\down\iverilog\bin\gtkwave.exe .\out\waveform_cpu.vcd
```

Files: `waveform_alu.vcd`, `waveform_control_unit.vcd`, `waveform_immediate_gen.vcd`, `waveform_memory.vcd`, `waveform_cpu.vcd`, `waveform_demo_sum.vcd`, `waveform_fpga_debug_wrapper.vcd`. In GTKWave, add signals from the left tree. VCDs dump only observed signals, not the whole RAM array.

Default Icarus: `E:\down\iverilog\bin`; pass `-Iverilog`/`-Vvp` for another install. Testbenches sample after the clock edge and nonblocking updates. Regression exits with a code other than 0 on compile failure, FAIL, or missing PASS. Another program: `E:\down\iverilog\bin\vvp.exe out\tb_cpu.vvp +PROGRAM=tb/programs/program.mem` — 100 cycles, prints PC/status, claims no expected match.

## Test status

Actual Icarus regression results, 2026-10-19:

| Instruction | `tb_cpu` status | Expected value checked |
|---|---|---|
| ADD | PASS | x3 = 8; plus a 32-bit overflow case |
| SUB | PASS | x4 = 2; plus a 32-bit overflow case |
| AND | PASS | x5 = 1 |
| OR | PASS | x6 = 7 |
| XOR | PASS | x7 = 6 |
| SLL | PASS | x8 = 40; plus shift 31 |
| SRL | PASS | x9 = `0x10000000`; shift 0 checked |
| SRA | PASS | x11 = `0xF0000000`; rs2=35 uses only the low 5 bits |
| ADDI | PASS | negative/positive immediate, x0 source, and a dependency chain |
| ANDI | PASS | negative immediate `-1` |
| ORI | PASS | negative immediate `-1` |
| XORI | PASS | negative immediate `-1` |
| LW | PASS | reads back two words stored by SW |
| SW | PASS | writes two different word addresses |
| BEQ | PASS | taken and not-taken; a not-taken branch skips the target check |
| BNE | PASS | taken/not-taken, backward branch loop |
| JAL | PASS | target and PC+4 in rd checked |
| JALR | PASS | target/link and the rs1=rd case checked |
| LUI | PASS | builds `0x80000000` |
| AUIPC | PASS | at PC=116, result x20=116 |

| Test set | Latest simulation result |
|---|---|
| `tb_alu` | PASS: 29 checks, 0 errors |
| `tb_cpu` | PASS: 91 assertions; 20 instructions, datapath, reset, and fault cases |
| Negative cases | PASS: out-of-scope opcode/instruction, wrong funct, wrong load/store funct3; alignment/range errors block side effects |

| Testbench | Scope | Actual result |
|---|---|---|
| `tb_control_unit` | 20 valid encodings and 8 invalid instructions/encodings | PASS: 28 checks |
| `tb_immediate_gen` | I/S/B/U/J, positive/negative immediate, J/B offsets | PASS: 12 checks |
| `tb_memory` | IMEM read/boundary/alignment/range; DMEM sync write, async read, last word, and address 512 out of range | PASS: 12 checks |
| `tb_demo_sum` | Sum 1..10 program; x3/x4/DMEM[0] = 55 | PASS: 6 checks |
| `tb_fpga_debug_wrapper` | Select PC, instruction, ALU result, writeback, and status | PASS: 5 checks |

## Demo: sum of integers from 1 to 10

[demo_sum_1_to_10.mem](tb/programs/demo_sum_1_to_10.mem) loops with ADDI/ADD/BNE, stores/loads via SW/LW, then loops with JAL. [tb_demo_sum.v](tb/tb_demo_sum.v) self-checks x3=55, x4=55, DMEM[0]=55, no fault flag.

| PC | Instruction | Effect |
|---:|---|---|
| `0x00` | `ADDI x1,x0,1` | Initialize i=1 |
| `0x04` | `ADDI x2,x0,11` | Loop limit (exclusive) |
| `0x08` | `ADDI x3,x0,0` | Initialize sum=0 |
| `0x0C` | `ADD x3,x3,x1` | sum += i |
| `0x10` | `ADDI x1,x1,1` | i++ |
| `0x14` | `BNE x1,x2,-8` | Loop back to `0x0C` while i != 11 |
| `0x18` | `SW x3,0(x0)` | Store 55 in DMEM word 0 |
| `0x1C` | `LW x4,0(x0)` | Read 55 back into x4 |
| `0x20` | `JAL x0,0` | Keep the CPU in the final loop |

Verify with `tb/run_regression.ps1`. On FPGA, `debug_select=00` PC, `01` instruction, `10` ALU result, `11` writeback. Board/pin mapping is required before wiring GPIO/LEDs.

## Implementation notes

Asynchronous ROM/RAM access keeps single-cycle behavior. BSRAM/Distributed RAM/LUT-FF inference and timing need Gowin EDA confirmation; this README claims no synthesis or FPGA run. No chip/package/board is fixed yet and constraints are empty, so no pin assignment exists.
