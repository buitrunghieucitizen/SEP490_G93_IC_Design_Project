# SEP490_G93 — MultiProgram v2 (1 bitstream, 6 command types)

## Goal

**Keep the CPU core, Control Unit, ALU, and all v1 modules unchanged.** v2 uses a new top, `uart_cpu_mmio_v2_top`, and a new ROM, `src/program_multi_mmio.mem`.
After one synthesis/programming cycle, type several commands over Tera Term with no ROM swap.

| Input (type, then Enter) | LED / UART TX result |
|---|---|
| `15+7` | `22` / `Result: 22` |
| `7-15` | `-8` / `Result: -8` |
| `15*7` | `105` / `Result: 105` |
| `SUM 10` | `55` / `Result: 55` |
| `FIB 10` | `55` / `Result: 55` |
| `TEST20` | `20` / `Result: 20` (PASS, 20 checks) |

UART: **115200 baud, 8 data bits, parity none, 1 stop bit, flow control none.**
Terminal: send Enter as **CR**; CRLF also works. Turn off Local Echo (v1/v2 echo by themselves).
`TEST20` prints no PASS word: `20` means PASS, `-N` points to failing check N.

### Deliberate v2 limits

- A, B, and N take **0..9999**; negative operands are not accepted.
- Interactive operators: `+`, `-`, `*`; no division yet.
- **`FIB N` accepts 0..39** so the result fits the 8-digit LED.
- `SUM N` accepts 0..9999, and `A*B` takes 0..9999 for each operand.
- The parser does not compute the answer; the maths is done by **RISC-V code in the ROM**.
- Bad syntax, or a command sent while the CPU is busy, is ignored; the terminal only echoes, with no syntax-error report.
- v2 still uses a fixed ROM and dispatcher; **it is not yet a UART loader for arbitrary machine programs**.
- HDL testbenches and the Gowin board run still belong on the user's machine; ISS results do not replace RTL simulation.

## Step 0 — Back up

Keep the current Gowin project/Flash: the Fibonacci build and the already-PASS SELFTEST20 build.
**Do not erase or rewrite the external SPI Flash before v2 is confirmed on SRAM.**
This package does not change `uart_cpu_mmio_top.v`, `program_uart_mmio.mem`, `alu.v`, `control_unit.v`, or `datapath_mmio.v`.

## Step 1 — Unzip and copy

Put **`v2`** next to the project's `src`, `tb`, `sim`, and `toolchain` folders:

```
D:\SEP490_IC_Design\SEP490_G93_Upgrade_v1\SEP490_G93_Upgrade_v1\
  src\
  tb\
  toolchain\
  v2\
    src\
    programs\
    sim\
    tools\
```

Run these in CMD / PowerShell from the project root:

```cmd
python .\v2\tools\build_v2.py
python .\v2\tools\verify_iss.py
python .\v2\tools\install_v2.py
```

`build_v2.py` uses the existing `tb/tools/asm20.py` to assemble the Assembly.
The ROM holds **155 instructions / 256 words**; empty space is NOP `00000013`.
`verify_iss.py` is an independent software check, not an HDL test.
`install_v2.py` only adds 5 new `.v` files and `src/program_multi_mmio.mem`.

## Step 2 — HDL simulation on Windows 11

The machine already has Icarus Verilog 13.0:

```cmd
powershell -ExecutionPolicy Bypass -File .\v2\sim\run_v2_tests.ps1
```

Wait for the three testbenches to **PASS**:

```
PASS tb_command_parser_v2
PASS tb_multi_cpu_v2
PASS tb_uart_multi_v2
ALL V2 HDL TESTS PASSED
```

- `tb_command_parser_v2`: checks UART syntax, numbers, and busy handling.
- `tb_multi_cpu_v2`: checks the CPU reading MMIO and the RISC-V program, including SUM 9999, FIB 39, and TEST20.
- `tb_uart_multi_v2`: end-to-end test, UART RX → CPU/MMIO → UART TX.

**If anything fails, leave the running FPGA as it is and send the full log.** Do not program the board until the HDL tests PASS.

## Step 3 — Gowin EDA

1. **Use a copy of the current Gowin project** so rollback stays easy.
2. Ensure the new ROM `src/program_multi_mmio.mem` is on Gowin's `$readmemh` path.
3. Add the 5 new HDL sources from `src` to the Gowin Design Files:
   - `uart_command_parser_v2.v`
   - `data_memory_mmio_v2.v`
   - `datapath_mmio_v2.v`
   - `cpu_mmio_v2_top.v`
   - `uart_cpu_mmio_v2_top.v`
4. Set the Top Module to **`uart_cpu_mmio_v2_top`**; do not use the old top.
5. Keep `Project_Capstone.cst` and the 50 MHz clock (20 ns) unchanged.
6. Synthesize → Place & Route → Generate Bitstream. **Check STA**; v1 already had very little setup margin.
7. Program the `.fs` file **into SRAM/JTAG to test first**. Do not choose `exFlash Bulk Erase` and do not write Flash.

## Step 4 — Demo with Tera Term

Type each command, press Enter, and **wait for `Result:`** before the next.

```
15+7
Result: 22
7-15
Result: -8
15*7
Result: 105
SUM 10
Result: 55
FIB 10
Result: 55
TEST20
Result: 20
```

The LED shows the same MMIO result as UART TX.
If SRAM programming works but a power cycle restores Fibonacci 55, that is normal: old Flash was not overwritten.

## New module map

```
Tera Term --> uart_rx.v --> uart_command_parser_v2.v
                           |   A, B, command_id, command_strobe
                           +--> uart_command_ready.v
                           | 
                           +--> cpu_mmio_v2_top.v
                                   | control_unit.v (v1 unchanged)
                                   + datapath_mmio_v2.v
                                       | pc.v / instruction_memory.v / register_file.v
                                       | immediate_gen.v / alu.v
                                       + data_memory_mmio_v2.v
                                             0x1000 operand A
                                             0x1004 operand B
                                             0x1008 command_id
                                             0x100C command_ready
                                             0x1010 CPU result
                                           |
                                           v
                                  signed_result_to_bcd8.v
                                        /            \
                            LED 7-seg (74HC595)    uart_result_tx.v --> UART TX
```

## Notes for the report

- ROM contents: 155 RISC-V instructions, at most 256 words / 1 KiB.
- Six command IDs but only **20 supported ISA instructions**: ADD,SUB,AND,OR,XOR,SLL,SRL,SRA,ADDI,ANDI,ORI,XORI,LW,SW,BEQ,BNE,JAL,JALR,LUI,AUIPC.
- Multiplication is **shift-add using the RV32I subset**; there is no hardware `MUL` instruction.
- One bitstream; the data and algorithm change over UART.
- Resource/timing figures must come from the **v2 P&R report**, not v1 numbers.
- Independent simulation results (ISS/LLVM) are not HDL or FPGA results.

**Once v2 runs on the board, send the log/photos to update Reports 5–7.**
