# SEP490 G93 — Design and Implementation of a 32-bit RISC-V Processor

Install, RTL simulation, FPGA deployment, and UART use for **ISA20 Interactive** on Windows 10/11.

## 1. Introduction

A 32-bit single-cycle RISC-V processor in Verilog HDL, with 20 RV32I instructions. The CPU runs machine code in Instruction Memory. Calculator, SUM, Fibonacci, and TEST20 demos use UART through MMIO. In Interactive mode, you type an instruction and operands on the computer; the design encodes real machine code, runs it on the CPU datapath, and shows the result on UART and the 7-segment LED.

| Item | Value |
|---|---|
| Board | ACG525 |
| FPGA | Gowin GW5A-LV25UG324C2/I1 (GW5A-25A) |
| Target clock | 50 MHz (20 ns) |
| Register File | 32 registers × 32 bit, x0 = 0 |
| Instruction Memory | 256 word × 32 bit (1024 byte) |
| Data Memory | 128 word × 32 bit (512 byte), outside the MMIO region |
| UART | 115200 baud, 8N1, no flow control |
| Deployment top module | `uart_cpu_isa20_interactive_top` |

Supported instructions:

- R-type: `ADD`, `SUB`, `AND`, `OR`, `XOR`, `SLL`, `SRL`, `SRA`.
- I-type arithmetic: `ADDI`, `ANDI`, `ORI`, `XORI`.
- Load/store: `LW`, `SW`.
- Branch: `BEQ`, `BNE`.
- Jump: `JAL`, `JALR`.
- U-type: `LUI`, `AUIPC`.

A 20-instruction subset, not full RV32I. Interactive mode uses instruction templates with fixed registers, not a general assembler or program loader.

## 2. Repository structure

Expected structure after all updates are integrated:

```text
SEP490_G93_IC_Design_Project/
├── README.md
├── Code/
│   ├── src/                         # RTL for simulation and ROM
│   │   ├── alu.v
│   │   ├── control_unit.v
│   │   ├── register_file.v
│   │   ├── program_multi_mmio.mem
│   │   └── ...
│   ├── tb/                          # 7 basic testbenches
│   │   ├── run_regression.ps1
│   │   └── tools/asm20.py            # Assembler for the 20-instruction subset
│   ├── v2/
│   │   ├── programs/                # MULTIPROGRAM.S, .mem, .disasm
│   │   ├── sim/                     # 3 MultiProgram v2 testbenches
│   │   ├── src/
│   │   └── tools/
│   ├── isa20_verify/                # 5 ISA20 verification testbenches
│   │   └── run_isa20.py
│   └── isa20_interactive/
│       ├── src/                     # 7 Interactive RTL files (synced copy)
│       ├── sim/                     # 3 Interactive testbenches + vectors
│       │   └── run_interactive.py
│       └── tools/                   # verify_vectors.py, install.py
└── Project_Capstone/
    ├── Project_Capstone.gprj         # Open with Gowin EDA
    └── src/
        ├── Project_Capstone.cst      # Pin assignment
        ├── FPGA_DOAN.sdc             # Timing constraint
        ├── program_multi_mmio.mem
        ├── uart_cpu_isa20_interactive_top.v
        └── ...                      # RTL for FPGA synthesis
```

`Code/src` and `Project_Capstone/src` must hold the same RTL in use and ROM. `sim`, `tb`, and `isa20_verify` are simulation only; do not add testbenches to the Gowin synthesis list.

## 3. Installing the software

| Tool | Purpose | Download / documentation |
|---|---|---|
| Git for Windows | Clone the repository, manage versions | [Git for Windows](https://git-scm.com/install/win) |
| Python 3 (3.10+ recommended) | Run regression, assembler, and reference model | [Python for Windows](https://www.python.org/downloads/windows/) |
| Icarus Verilog | Compile RTL and run testbenches (`iverilog`, `vvp`) | [Windows installer](https://bleyer.org/icarus/), [Icarus guide](https://steveicarus.github.io/iverilog/usage/installation.html) |
| GTKWave (optional) | View VCD waveforms | [GTKWave documentation](https://gtkwave.github.io/gtkwave/index.html); may be installed with Icarus on Windows if the installer supports it |
| Gowin EDA | Synthesis, Place & Route, Timing Analysis, and bitstream generation | [GOWIN EDA Download](https://www.gowinsemi.com/en/support/download_eda) |
| Gowin Programmer | Program the bitstream over the programming cable | [GOWIN Programmer](https://www.gowinsemi.com/en/support/download_eda) |
| Tera Term 5 | Send commands and receive UART replies | [Tera Term Releases](https://github.com/TeraTermProject/teraterm/releases), [project page](https://teratermproject.github.io/index-en.html) |
| WCH USB-UART driver (if needed) | Get a COM port for the CH9102/CH910x chip | [CH343SER — WCH](https://www.wch-ic.com/downloads/CH343SER_ZIP.html) |

### 3.1. Installing Python and Git

1. Download the right Windows x64 installer and run it.
2. Make sure Python and Git work in the terminal. Turn on Add Python to PATH if the installer offers it.
3. Open a new PowerShell window and check:

```powershell
git --version
python --version
```

With Python Launcher, replace `python` with `py -3` below. The scripts use only the standard library; no pip packages or RISC-V GCC are needed for regression.

### 3.2. Installing Icarus Verilog and GTKWave

1. Download the Icarus Verilog Windows x64 installer from the table above.
2. Install it, for example to `C:\iverilog`. Your actual path may differ.
3. Add the folder with `iverilog.exe` and `vvp.exe` (for example `C:\iverilog\bin`) to the User PATH: Start → Edit environment variables for your account → Path → Edit → New.
4. If GTKWave is offered, install it too. If not, install GTKWave separately when you need to view waveforms.
5. Close the old terminal, open a new PowerShell window, and check:

```powershell
iverilog -V
vvp -V
Get-Command iverilog, vvp
```

### 3.3. Installing Gowin and Tera Term

- Gowin EDA: this project used **V1.9.11.01 Education (64-bit)**. Prefer that version, or a compatible one with GW5A-25A support. Install Gowin Programmer and the cable driver from the same package. Check licensing for the Standard version.
- Tera Term: download and install Tera Term 5 for Windows from the official Releases page. It is not needed for testbenches.
- If Windows misses the CH9102 USB-UART, install the matching WCH driver above. UART and JTAG cable drivers may differ.

## 4. Cloning the project

Open PowerShell in the folder where you want to keep the repository:

```powershell
git clone https://github.com/buitrunghieucitizen/SEP490_G93_IC_Design_Project.git
cd SEP490_G93_IC_Design_Project
```

Sign in with an authorized account if access is required, or use Download ZIP just to run the project. Below assumes ISA20 Interactive is fully committed; if Interactive folders/modules are missing, get the integrated version first.

## 5. Running testbenches (RTL simulation)

No FPGA board, Gowin, or Tera Term is needed. Open PowerShell **at the repository root**, then enter `Code`:

```powershell
cd Code
```

All commands in section 5 run from the `Code` folder.

### 5.1. Running the basic testbenches

The old `run_regression.ps1` defaults to the author's Icarus path. Pass PATH locations instead of editing it:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\tb\run_regression.ps1 -Iverilog (Get-Command iverilog).Source -Vvp (Get-Command vvp).Source
```

`-ExecutionPolicy Bypass` here affects only this checked script's process, not system policy.

Expected: `ALL REGRESSION TESTS PASSED`. This set covers the ALU, Control Unit, Immediate Generator, Memory, CPU, SUM demo, and FPGA Debug Wrapper.

### 5.2. Running the MultiProgram v2 set

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\v2\sim\run_v2_tests.ps1
```

Expected: `ALL V2 HDL TESTS PASSED`. It covers the v2 command parser, CPU v2, and UART v2. Build files go to `build/v2/`.

### 5.3. Running the ISA20 verification set (recommended)

```powershell
python .\isa20_verify\run_isa20.py
```

Includes the 7 basic and 3 v2 testbenches, plus PC, Register File, model trace, MMIO fault, and real UART baud tests: 15 testbenches / 18 runs, plus the reference model. Running this in full replaces 5.1 and 5.2.

Expected: `ALL ISA20 VERIFICATION TESTS PASSED (RTL + MODEL)`. Logs, traces, and VCD files are saved in `Code/out/isa20/`.

Reference model only, to check assembler/vectors. It does not replace HDL simulation:

```powershell
python .\isa20_verify\run_isa20.py --model-only
```

### 5.4. Running the ISA20 Interactive testbenches

```powershell
python .\isa20_interactive\sim\run_interactive.py
```

| Testbench | What it covers |
|---|---|
| `tb_isa20_interactive_parser.v` | Syntax, operands, invalid instructions, upper/lower case, CR/LF/Backspace |
| `tb_isa20_interactive_cpu.v` | 32 vectors, 20 instruction types, PC, write-back, RAM, faults, and recovery |
| `tb_isa20_interactive_uart.v` | End-to-end UART flow in fast mode and representative cases at real 115200 baud |

Expected: `ALL INTERACTIVE ISA20 HDL TESTS PASSED (4 runs + reference model)` — 3 testbenches, 4 runs (UART in two modes). Logs/waveforms: `Code/out/isa20_interactive/`.

**To run the full test suite once, with no overlap:**

```powershell
python .\isa20_verify\run_isa20.py
# Continue only if the command above passes
python .\isa20_interactive\sim\run_interactive.py
```

Total: 18 testbenches, 22 HDL runs, plus model checks. Count PASS only on successful completion.

If Icarus is not on PATH, both Python scripts accept explicit paths:

```powershell
python .\isa20_verify\run_isa20.py --iverilog "C:\iverilog\bin\iverilog.exe" --vvp "C:\iverilog\bin\vvp.exe"
python .\isa20_interactive\sim\run_interactive.py --iverilog "C:\iverilog\bin\iverilog.exe" --vvp "C:\iverilog\bin\vvp.exe"
```

Replace the example paths with your real paths. The v2 script requires `iverilog` and `vvp` on PATH.

### 5.5. Running one testbench and viewing a waveform

Example with the ALU, still in `Code`:

```powershell
New-Item -ItemType Directory -Force out | Out-Null
iverilog -g2001 -Wall -s tb_alu -o out/tb_alu.vvp src/alu.v tb/tb_alu.v
vvp out/tb_alu.vvp
```

To view the Interactive CPU waveform after section 5.4:

```powershell
gtkwave out/isa20_interactive/cpu.vcd
```

If `gtkwave` is not on PATH, open it from Start, then File → Open New Tab/Open the VCD. Useful signals: `clk`, `reset_n`, `cpu_pc`, `cpu_instr`, `rs1_data`, `rs2_data`, `alu_result`, `cpu_wb`, `commit`. Not every testbench makes a VCD.

## 6. Synthesizing Verilog and programming the FPGA

### 6.1. Opening the existing project

1. Open Gowin EDA → File → Open Project.
2. Select `Project_Capstone/Project_Capstone.gprj` in the cloned repository.
3. Check that the device is **GW5A-LV25UG324C2/I1**.
4. Check that Design Files include the base RTL, the ROM `src/program_multi_mmio.mem`, and the 7 Interactive RTL files:

```text
isa20_encoder.v
isa20_interactive_parser.v
isa20_interactive_tx.v
isa20_interactive_engine.v
datapath_isa20_interactive.v
cpu_isa20_interactive.v
uart_cpu_isa20_interactive_top.v
```

5. If a file is in `Project_Capstone/src` but missing from the list, Add Files it. Never add `tb_*.v` to the FPGA design.
6. Set `uart_cpu_isa20_interactive_top` as Top Module (Set as Top Module, or the Synthesis Top Module setting, by Gowin version).

### 6.2. Pin assignment and timing constraint

`Project_Capstone/src/Project_Capstone.cst` and `Project_Capstone/src/FPGA_DOAN.sdc` already exist; check both are added and enabled.

| Port | Pin | Direction | I/O standard |
|---|---|---|---|
| `clk` | T9 | Input | LVCMOS33 |
| `reset_n` | B16 | Input | LVCMOS33 |
| `uart_rx` | U8 | Input | LVCMOS33 |
| `uart_tx` | V8 | Output | LVCMOS33 |
| `ds` | F4 | Output | LVCMOS33 |
| `sh_cp` | H4 | Output | LVCMOS33 |
| `st_cp` | F3 | Output | LVCMOS33 |

Current clock constraint:

```tcl
create_clock -name clk -period 20.000 [get_ports {clk}]
```

**No pin reassignment is needed with the same board/pinout and `.gprj` constraints.** For another board, check pinout and voltage first. Do not lengthen the SDC period to hide timing failure at the real 50 MHz.

### 6.3. Synthesis, Place & Route

1. In Process, run Synthesize.
2. When Synthesis succeeds, run Place & Route, or Run All.
3. Check log, Pin Report, and Timing Analysis: Actual Fmax ≥ 50 MHz, setup/hold slack not negative, no analyzed endpoint violating setup/hold. Also check Resource Usage and warnings.
4. Find the new `.fs` in `Project_Capstone/impl/pnr/` (usually `Project_Capstone.fs`); check its timestamp to avoid programming an old file.

### 6.4. Programming SRAM for testing

1. Connect the board to the computer with a data cable or JTAG programming cable as the board guide says. Power the board as designed.
2. Open Gowin Programmer from Gowin EDA or the Start menu.
3. Scan/Detect Device and confirm the right FPGA is found.
4. Open Device Configuration for the FPGA. Choose Access Mode **SRAM Mode** and Operation **SRAM Program**, or Program and Verify if available. Select the new `.fs` bitstream as the Programming File.
5. Click Program/Configure and check that it succeeds. Do not unplug the cable while programming.
6. Reset the board if needed, then test with Tera Term as in section 7.

SRAM holds configuration only while powered; after a power cycle the board may restart from Flash. Test in SRAM first, keeping old Flash as backup.

### 6.5. Programming SPI Flash (optional, after verification)

After full regression and hardware tests pass, Gowin Programmer can store the bitstream in external SPI Flash. Use External Flash Mode and the erase/program/verify operation matching the GW5A and exact board Flash type, per manufacturer docs and prior board setup. Do not guess Flash model/address, and proceed only if overwriting the old version is acceptable. Then power-cycle and rerun `STATUS`, `ADD 15 3`, `TEST20`. SRAM success does not prove Flash was written.

## 7. Using Tera Term

### 7.1. Connecting UART

1. Open Device Manager → Ports (COM & LPT). Find `USB-Enhanced-SERIAL CH9102` or the matching USB-UART port, for example COM10. The number differs by machine.
2. Open Tera Term → File → New connection → Serial, and select the right COM port.
3. Go to Setup → Serial port and set:

| Setting | Value |
|---|---|
| Speed/Baud rate | 115200 |
| Data | 8 bit |
| Parity | None |
| Stop bits | 1 bit |
| Flow control | None |
| Transmit delay | 0 at first; you can try 1 ms/character, 100 ms/line while diagnosing |

4. Go to Setup → Terminal:

| Setting | Value |
|---|---|
| Transmit newline | CR |
| Receive newline | CR (or auto-detect mode if your version supports it) |
| Local echo | ON |

5. Reset the board and wait about 1 second. This Interactive version has no automatic banner. Type `STATUS` and press Enter. Wait for `Status: READY`. Type `HELP` to see the command list.

Local echo shows only your typing, not an FPGA reply. Send one line at a time, wait for the full reply, and do not paste a whole table — the console has no command queue.

### 7.2. Calculator demo and ROM programs

| Input | Expected reply |
|---|---|
| `15+7` | `Result: 22` |
| `7-15` | `Result: -8` |
| `15*7` | `Result: 105` |
| `SUM 10` | `Result: 55` |
| `FIB 10` | `Result: 55` |
| `FIB 39` | `Result: 63245986` |
| `TEST20` (or `T`, `TEST 20`) | `Result: 20` |
| `HELP` | Command list |
| `STATUS` | `Status: READY` |
| `CLEAR` | `Display cleared` (LED back to 0, RAM not cleared) |

The legacy Calculator accepts each operand from 0..9999. SUM accepts 0..9999. FIB accepts 0..39. Expressions like `15+7` need no spaces.

### 7.3. Interactive demo of all 20 instructions

Type one at a time; SW before LW at the same address. Expected results below match the team's hardware-test UART replies.

| # | Instruction | WORD (hex) | NEXT (hex) | VALUE (hex) | Expected LED value |
|---:|---|---|---|---|---:|
| 1 | `ADD 15 3` | `002081B3` | `00000010` | `00000012` | 18 |
| 2 | `SUB 15 3` | `402081B3` | `00000010` | `0000000C` | 12 |
| 3 | `AND 15 3` | `0020F1B3` | `00000010` | `00000003` | 3 |
| 4 | `OR 8 3` | `0020E1B3` | `00000010` | `0000000B` | 11 |
| 5 | `XOR 15 3` | `0020C1B3` | `00000010` | `0000000C` | 12 |
| 6 | `SLL 15 2` | `002091B3` | `00000010` | `0000003C` | 60 |
| 7 | `SRL 15 2` | `0020D1B3` | `00000010` | `00000003` | 3 |
| 8 | `SRA -16 2` | `4020D1B3` | `00000010` | `FFFFFFFC` | -4 |
| 9 | `ADDI 15 -3` | `FFD08193` | `00000010` | `0000000C` | 12 |
| 10 | `ANDI 15 7` | `0070F193` | `00000010` | `00000007` | 7 |
| 11 | `ORI 8 3` | `0030E193` | `00000010` | `0000000B` | 11 |
| 12 | `XORI 15 3` | `0030C193` | `00000010` | `0000000C` | 12 |
| 13 | `SW 0 123` | `0020A023` | `00000010` | `0000007B` | 123 |
| 14 | `LW 0` | `0000A183` | `00000010` | `0000007B` | 123 |
| 15 | `BEQ 5 5` | `00208463` | `00000014` | `00000001` | 1 |
| 16 | `BNE 5 3` | `00209463` | `00000014` | `00000001` | 1 |
| 17 | `JAL 8` | `008001EF` | `00000014` | `00000010` | 16 |
| 18 | `JALR 21 0` | `000081E7` | `00000014` | `00000010` | 16 |
| 19 | `LUI 2` | `000021B7` | `00000010` | `00002000` | 8192 |
| 20 | `AUIPC 1` | `00001197` | `00000010` | `0000100C` | 4108 |

Real example:

```text
ADD 15 3
WORD=002081B3 PC=0000000C NEXT=00000010 WB=00000012 VALUE=00000012
```

- `WORD`: 32-bit machine code. `PC`: test instruction address (0x0C). `NEXT`: PC right after execution.
- `WB`: write-back data, or 0 if no register write. `VALUE`: displayed result — WB for register writes, read-back for SW, 1/0 for branch taken/not taken.
- UART shows 32-bit hex. LED shows signed decimal if it fits 8 digits, else `EEEEEEEE`; UART still shows all 32 bits.

### 7.4. Input rules and limits

- Case does not matter. Each line is at most 48 characters. Use a space between the instruction name and operands (`LW 4`, not `LW4`; `FIB 39`, not `FIB39`).
- 32-bit operands: signed decimal -2147483648..2147483647, unsigned 0..4294967295, or hex `0x` with 1..8 digits. Arithmetic wraps modulo 2^32.
- I-type immediate: -2048..2047. U-type: 20-bit field 0..0xFFFFF, not yet shifted by 12 bits.
- SW/LW: byte address 0..508, divisible by 4. RAM is not reinitialized when the CPU resets. Run SW before LW if you do not know the contents. TEST20 may overwrite some RAM cells.
- BEQ/BNE use a fixed +8 byte offset. JAL takes a byte offset. JALR takes a base and a 12-bit immediate. The jump target must be in ROM and divisible by 4 after the JALR bit-0 clearing rule. The demo only runs the jump instruction and reports the target. It does not continue running a program at the target.

Error examples: `ADDI 0 2048`, `LW 512`, `ABC` must be rejected; `JAL 2` faults on alignment. After a fault, the console can return to receiving commands.

## 8. Troubleshooting

| Symptom | What to check |
|---|---|
| `iverilog`/`vvp` not found | Install Icarus, add the right bin folder to PATH, open a new terminal, or pass an absolute path |
| Python does not run | Check `python --version` or `py -3 --version` |
| `Installed RTL differs` | Sync `Code/isa20_interactive/src` and `Code/src`, especially the timing-optimized Datapath |
| `FPGA/Code source mismatch` | Sync the RTL/ROM in use between `Code/src` and `Project_Capstone/src` |
| `$readmemh` cannot find the file | Check the `Code` working folder, the `.mem` file, the relative path `src/program_multi_mmio.mem`, and the Gowin file list |
| No COM port | Check the data cable, Device Manager, and the WCH driver for the right chip |
| COM port is busy | Close any other serial program using the same COM port |
| No characters appear while typing | Turn on Local Echo in Setup → Terminal |
| Characters appear but there is no reply | Check the COM port, 115200 8N1, Transmit CR, and the right bitstream/top. Reset the board, wait 1 second, then send `STATUS` |
| A valid command reports ERROR the first time | Wait for the previous reply to finish, type by hand, try Enter once, then type it again. Save the log if it happens again. You can try the transmit delay in section 7.1 while diagnosing |
| Negative setup timing / Fmax below 50 MHz | Check the latest optimized Datapath, the constraint file, and Timing Details. A successful build is not a timing PASS |
| The old version returns after power off/on | SRAM loses its configuration without power. Verify SPI Flash was programmed if the board must run on its own |

## 9. For repository maintainers

Before committing Interactive, back up the known-good RTL. The built, FPGA-tested files are the source of truth; do not overwrite them with an old add-on.

### 9.1. Syncing the optimized RTL

Close Gowin. From the **repository root**, confirm the add-on folders have been extracted into `Code` and the 7 RTL files in `Project_Capstone/src` are the tested copy. Then use PowerShell:

```powershell
$files = @(
    'isa20_encoder.v', 'isa20_interactive_parser.v',
    'isa20_interactive_tx.v', 'isa20_interactive_engine.v',
    'datapath_isa20_interactive.v', 'cpu_isa20_interactive.v',
    'uart_cpu_isa20_interactive_top.v'
)
foreach ($f in $files) {
    Copy-Item "Project_Capstone/src/$f" "Code/src/$f" -ErrorAction Stop
    Copy-Item "Project_Capstone/src/$f" "Code/isa20_interactive/src/$f" -ErrorAction Stop
}
```

`run_interactive.py` checks add-on vs simulation RTL match (LF/CRLF normalized). `install.py` is unneeded with a fully integrated clone; the original installer checks the v2 base and refuses custom overwrites — do not use it to restore the old Datapath.

### 9.2. Files to put on GitHub

- `README.md` at the repository root, or in `Code` if you want documentation only for the source code.
- `Code/src/` with the RTL in use and the ROM. `Code/tb/` including `tools/asm20.py` and the test `.mem` files.
- `Code/v2/`, `Code/isa20_verify/`, and all of `Code/isa20_interactive/` (src, sim, tools, vectors).
- `Project_Capstone/Project_Capstone.gprj` with the Interactive RTL added, and all needed source in `Project_Capstone/src/`, especially `.cst`, `.sdc`, and `.mem`.
- If needed, keep timing reports/UART logs in a separate docs folder, not all intermediate build files.

Keep generated items out of Git: `Code/out/`, `Code/build/`, `Project_Capstone/impl/`, `.gprj.user`, `*.vvp`, `*.vcd`, `__pycache__/`. Add them to `.gitignore` (which does not untrack tracked files). No bulk deletes without checking.

After regression/hardware pass, review the diff and stage only intended files:

```powershell
git status
git diff
git add README.md Code/isa20_interactive Code/isa20_verify
# Stage more only after checking the source and constraint changes:
git add Code/src Code/tb Code/v2 Project_Capstone/src Project_Capstone/Project_Capstone.gprj
git diff --cached --stat
git diff --cached --name-only
git commit -m "Finalize ISA20 interactive FPGA demo and setup guide"
git push -u origin HEAD
```

If README is in Code, stage `Code/README.md` instead. Integrate teammates' changes via the team process; never force push.

### 9.3. Verification status

Team test, 24/11/2026: UART correct for 20/20 Interactive types tried, plus Calculator, SUM, FIB, TEST20, HELP, STATUS, CLEAR. 50 MHz timing confirmed after Datapath optimization. Some valid commands were once rejected on first entry, not seen again in later reset/idle tests; cause unknown. Keep logs and watch during demos.

This does not replace final-source regression: run 5.3–5.4 on a clean clone, check the new Timing Report, and confirm power cycle after Flash programming before final release.
