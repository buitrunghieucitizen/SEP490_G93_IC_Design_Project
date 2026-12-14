# RTL Audit Report

**Audit date:** 2026-10-19  
**RTL root:** `src/`  
**Language:** Verilog-2001  
**Core top:** `cpu_top`; optional demo top: `fpga_debug_wrapper`

## Scope read

Nine core `.v` modules, two old testbenches, two program `.mem` files, the README, VS Code configuration, `.gitignore` and the `constraints/` folder were read. `docs/` was empty at the start; no Report1/Report2/Report3 or Word report was found. `constraints/` also had no pin/timing constraint files. No `.sv` files were read or edited, because the project source uses `.v`.

## Module hierarchy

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

fpga_debug_wrapper (optional top)
└── u_cpu: cpu_top
```

| Module | Role, main connections | Audit |
|---|---|---|
| `cpu_top` | Connects `control_unit` to `datapath`; brings error signals and debug taps out for the wrapper/verification to observe. | Instances use named ports and were recompiled after the debug outputs were added. |
| `control_unit` | Decodes opcode/funct3/funct7; drives register, memory, branch/jump and ALU controls. | The decode case allows exactly 20 instructions; unsupported encodings set `illegal_instr`, and all side-effect controls default to 0. |
| `datapath` | Path PC → IMEM → RF/ImmGen → ALU → DMEM/writeback; picks the next PC and handles fault/halt. | No pipeline registers; data/control are combinational within the cycle, state updates on the rising edge. |
| `pc` | 32-bit PC register, synchronous active-high reset to 0. | `pc_next` holds the PC on fault/halted. |
| `instruction_memory` | Default 256×32 ROM, combinational read, `$readmemh(MEM_FILE)`. | Checks byte alignment and the full address before indexing; returns 0 for an invalid address. |
| `immediate_gen` | Builds I/S/B/U/J immediates. | Sign-extension/bit layout checked with 12 test vectors. |
| `register_file` | 32×32, two combinational read ports, one synchronous write port. | Reset clears the register array; x0 reads 0 and writes to it are blocked. |
| `alu` | ADD/SUB, logic, shift; SLT/SLTU remain for extension. | SRA uses a signed operand; shifts use `b[4:0]`. Extra ALU operations are not decoded as CPU instructions. |
| `data_memory` | Default 128×32 RAM (4,096 bits / 512 bytes), combinational read, write at posedge; `MEM_SIZE` is still configurable. | Checks byte-address alignment/range before indexing; RAM is not reset or initialized. |
| `fpga_debug_wrapper` | Wraps the CPU; `debug_select` picks PC, instruction, ALU result or writeback onto a 32-bit bus; outputs fault flags. | Wrapper logic is kept separate from the datapath; no board pins assigned yet. |

## Instruction set and control

The decoder accepts: ADD, SUB, AND, OR, XOR, SLL, SRL, SRA; ADDI, ANDI, ORI, XORI; LW, SW; BEQ, BNE; JAL, JALR; LUI, AUIPC. I-type arithmetic does not check `funct7`, because the upper bits are the immediate. R-type compares both `funct7` and `funct3` exactly. LOAD/STORE only accept `funct3=010`; branches only accept BEQ/BNE; JALR only accepts `funct3=000`.

SLT/SLTU, SLTI/SLTIU, shift-immediate, byte/halfword memory, other branches, and MUL/DIV are not decoded by the CPU. The ALU may keep comparisons as an extension, but the matching instructions report illegal.

## Clock/reset and data

- One clock, `clk`; PC, RF write and DMEM write all update on the rising edge.
- Synchronous, active-high reset. PC goes to 0; RF is fully cleared; fault flags/halted clear; no RF/DMEM write during reset.
- DMEM keeps its contents through CPU reset. IMEM/DMEM read combinationally and DMEM writes synchronously; this is the functional single-cycle model.
- CPU addresses are byte addresses. LW/SW must be word-aligned; IMEM only takes 32-bit aligned instructions. High addresses are range-checked before the word index is taken, so there is no high-bit alias.
- JALR masks bit 0, then checks 4-byte alignment; bit 1 is not cleared. BEQ/BNE compare the two RF read values directly. A branch target is only checked when the branch is taken.
- `illegal_instr`, `misaligned`, `access_fault` and `halted` are sticky until reset. A fault blocks side effects and holds the PC. This is not a standard RISC-V trap.

## Issues fixed / clarified

1. **Loose decode**: wrong R-type/I-type encodings could previously turn on `RegWrite` by accident, and unknown opcodes were treated as NOP. Fixed with strict decode for the 20 instructions; invalid controls stay 0 and latch illegal/halt.
2. **Memory address alias**: using only the low address bits could previously make an out-of-range address point back to the start of memory. Fixed with full-address range/alignment checks before array access.
3. **Fault side effects/PC**: added commit gating and sticky status; a bad branch/JAL/JALR target also blocks the link write; a not-taken branch skips the target check.
4. **Outdated hardware claims**: removed LUT estimates and GW1NR mapping claims from ALU/ImmediateGen/RegisterFile/PC comments. No synthesis numbers support those claims yet.
5. **FPGA debug**: added the needed taps from datapath through `cpu_top`, plus the wrapper signal select, without hierarchical references in synthesizable RTL.

## Remaining risks

- A `.mem` shorter than 256 words triggers a `$readmemh` warning; words missing from the file are uninitialized and can be X if the program runs into them in sequence. The demo program ends in a loop.
- RTL uses asynchronous ROM/RAM reads. Whether they map to BSRAM cannot be concluded yet; Gowin EDA needs to produce a synthesis report. BSRAM mode, read latency and timing must be checked against the Gowin BSRAM/Synthesis guides.
- The CPU currently has no external bus/peripheral, trap vector, byte/halfword memory, or debug protocol.
- Testbenches use hierarchical memory/register reads to check simulation; that is not a hardware interface.

## Gowin documents to use once hardware is available

- [Gowin BSRAM & SSRAM User Guide (UG285)](https://www.gowinsemi.com/en/document/main/database/1751/?order=DESC&page=1&support_search=&type=category)
- [Gowin Synthesis User Guide (SUG550)](https://www.gowinsemi.com/en/document/main/database/14/?page=2)
- [GW5A Series Data Sheet (DS1103)](https://www.gowinsemi.com/en/document/main/database/2912/?page=1)

These links are vendor documents for checking mode/resources for the exact device; there is no Gowin EDA report in the workspace yet.
