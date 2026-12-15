# Demo Guide — sum from 1 to 10

## Problem and expected result

The program adds `1+2+...+10`, stores the sum in x3, writes RAM word 0, then loads it back into x4. The result is 55 (`0x00000037`). At the end, `JAL x0,0` holds the CPU at PC `0x20` so the result is easy to observe.

After it runs:

- x1 = 11 (counter stops after the last increment).
- x2 = 11 (exclusive loop limit).
- x3 = 55 (sum).
- DMEM word 0 = 55.
- x4 = 55 (LW read back).
- `halted`, `illegal_instr`, `misaligned`, `access_fault` are all 0.

## Program image

File: `tb/programs/demo_sum_1_to_10.mem`. Each line is one 32-bit instruction word in hex, without `0x`.

| Index | PC | Word | Assembly | Meaning |
|---:|---:|---:|---|---|
| 0 | `0x00` | `00100093` | `ADDI x1,x0,1` | i=1 |
| 1 | `0x04` | `00B00113` | `ADDI x2,x0,11` | limit=11 |
| 2 | `0x08` | `00000193` | `ADDI x3,x0,0` | sum=0 |
| 3 | `0x0C` | `001181B3` | `ADD x3,x3,x1` | sum += i |
| 4 | `0x10` | `00108093` | `ADDI x1,x1,1` | i++ |
| 5 | `0x14` | `FE209CE3` | `BNE x1,x2,-8` | If i is not 11, branch back to `0x0C` |
| 6 | `0x18` | `00302023` | `SW x3,0(x0)` | Write sum to DMEM byte address 0 |
| 7 | `0x1C` | `00002203` | `LW x4,0(x0)` | Load sum into x4 |
| 8 | `0x20` | `0000006F` | `JAL x0,0` | Final loop at PC `0x20` |

The program only uses ADDI, ADD, BNE, SW, LW and JAL. All six are in the 20 instructions the CPU supports.

## Run the self-check

From the project root:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tb\run_regression.ps1
```

Testbench `tb/tb_demo_sum.v` runs 60 clock edges after reset, then checks each result: x1, x2, x3, x4, DMEM[0], PC and the fault flags. Latest simulation result: `tb_demo_sum: PASS: 1+2+...+10 = 55`.

## Observe it on FPGA

Select top `fpga_debug_wrapper` in the Gowin project once the part and board are confirmed. `debug_select` picks what shows on the `debug_data` bus:

| `debug_select` | `debug_data` |
|---|---|
| `00` | Current PC |
| `01` | Current instruction |
| `10` | ALU result |
| `11` | Writeback data |

Fault/status outputs can go to LEDs or a logic analyzer if the board has suitable pins. There is no pin mapping in the project because the board is not yet decided. To confirm the sum, set `debug_select=11` while LW x4 runs, or use a suitable debug interface to read the register/RAM. The `debug_data` bus is 32-bit, so it needs a GPIO/analyzer/UART strategy chosen for the board. No FPGA was programmed and no hardware measurement was made in this audit.
