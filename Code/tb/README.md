# SEP490 G93 — ISA20 testbench add-on

## Purpose

Re-run the testbenches for Figure 6.4 (trace) and Figure 6.6 (ISA20 Interactive) with no RTL change, GNU Toolchain, or FPGA build.

## 1. Copy the files

Unzip and merge `Code/` into the `SEP490_G93_IC_Design_Project` repo root. New files:

- `Code/tb/instruction_vectors.vh`: 20 `check_demo` calls matching the CPU testbench interface; SW before LW. The existing `uart_vectors.vh` is unchanged.
- `Code/tb/tools/generate_trace.py`: generates the Golden Reference Trace from ISA20 semantics, based on the existing ISS model; by default it assembles `MULTIPROGRAM.S` with `asm20.py` and compares that ROM with the RTL ROM first.
- `Code/tb/vectors/expected_trace.txt`: trace generated from the current GitHub ROM, 115 steps.
- `Code/tb/tools/run_isa20_tests.py`: runs the 4 original testbenches, saves compile/simulation logs, and checks PASS markers and coverage.
- `Code/tb/run_isa20_tests.ps1`: PowerShell wrapper.

No `.v` file changes. The trace uses the TEST20 ROM (not the UART vectors). The trace script is separate; `verify_iss.py` is unchanged.

## 2. Run on Windows

Open PowerShell at the repo root. Check `py --version`, `iverilog -V`, `vvp -V`. Python 3 and Icarus Verilog must be installed; no pip needed.

If Icarus is in PATH:

```powershell
powershell -ExecutionPolicy Bypass -File .\Code\tb\run_isa20_tests.ps1
```

If Icarus is not in PATH (for example, the path in the team's old regression script):

```powershell
powershell -ExecutionPolicy Bypass -File .\Code\tb\run_isa20_tests.ps1 -Iverilog "E:\down\iverilog\bin\iverilog.exe" -Vvp "E:\down\iverilog\bin\vvp.exe"
```

Adjust the paths for your machine. By default the script uses `Code/src` with working directory `Code`, so `$readmemh("src/program_multi_mmio.mem")` finds the right ROM. For the exact Gowin-project RTL, add `-RtlRoot ".\Project_Capstone"`. To also run the UART at 115200 baud, add `-RealUart` (slower). By default the UART group uses the original testbench's fast simulation speed.

You can also run Python directly:

```powershell
py .\Code\tb\tools\run_isa20_tests.py
```

Generate only the trace, without Icarus:

```powershell
py .\Code\tb\tools\generate_trace.py
```

If the Assembly source does not match the ROM, the script stops rather than generating expected results from a stale ROM. Do not skip this check.

## 3. Results to collect for the report

By default these are in `Code/out/isa20_interactive/` (or `Project_Capstone/out/isa20_interactive/` if you use -RtlRoot):

- Figure 6.4: `tb_isa20_trace.log`, `trace.vcd`.
- Figure 6.6: `tb_isa20_interactive_cpu.log`, `tb_isa20_interactive_parser.log`, `tb_isa20_interactive_uart.log`, `cpu.vcd`.
- `generate_trace.log` records how the Golden Reference Trace was generated.
- The `.compile.log` files hold the compile messages; the `.vvp` files are simulator output.

The original parser and UART testbenches do not call `$dumpfile`, so no VCD is created for them. Use the logs if Figure 6.6 shows the three testbenches' PASS results. Open VCD files in GTKWave for waveforms.

Expected results **after actually running the RTL**:

```text
PASS tb_isa20_trace steps=115 mask=fffff result=20
PASS tb_isa20_interactive_cpu: ... checks, coverage=fffff
PASS tb_isa20_interactive_parser: ... directed cases
PASS tb_isa20_interactive_uart: ... exact serial replies REAL_UART=0
ALL ISA20 TESTS PASSED
```

Do not use these example lines instead of real logs. On compile/simulation failure, the script stops and saves the log at the path above.

## 4. Trace format

Each line has 10 HEX fields and no header, matching the `$fscanf` in `tb_isa20_trace.v`:

`PC INSTR NEXT_PC RD WB STORE STORE_ADDR STORE_DATA MMIO_RESULT SLOT`

RD=0 means no register other than x0 is written. STORE=1 if RAM/MMIO is written. MMIO_RESULT=1 at the SW step to 0x1010; the last line writes 0x14 (20). SLOT=0..19 (hex 00..13) in testbench instruction order. The trace PC starts at 0, not 0xC as in the Interactive CPU. Simulation inputs: command_id=6, A=0, B=0, ready=1. RAM starts uninitialised; the model rejects reads from unwritten RAM.

## 5. Checks done / limits

- `instruction_vectors.vh`: 20 vectors, ID 1..20, based on the existing `uart_vectors.vh` expected results.
- The trace was generated from a copy of the 256-word ROM with Git blob SHA `706f74b05adeb7206aeff3e1b293f0f06aa40615`, matching `Code/src/program_multi_mmio.mem` on main at the time of checking.
- Python reference: 115 steps, all 20 instruction types, exactly 1 MMIO write, result 20; negative control SLL -> SRL gives -6. The 10-field format and PC continuity checks PASS.
- Python syntax check: PASS.
- The script's assembler mode has not been run on the full repo on this machine. The included trace came from the Git-blob-verified ROM, not simulation results.
- Icarus Verilog, PowerShell, and FPGA hardware were not run in the packaging environment; the PASS states above are Python-model/file-structure checks, not RTL PASS.
- This package only adds files; nothing is committed/pushed to GitHub. Run it locally and commit the new files once confirmed.
