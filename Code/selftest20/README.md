# SEP490_G93 - SELFTEST20 (CPU/MMIO hardware self-test)

Goal: run the 20 supported RISC-V instructions on `cpu_mmio_top.v` and send the result through MMIO `0x1010` to the 7-segment LED and UART TX. The CPU RTL is not changed.

## 1. Install the add-on
Unzip the package. Copy the whole `selftest20` folder into the project root `SEP490_G93_Upgrade_v1`, next to `src`, `tb`, `sim` and `toolchain`.

## 2. Rebuild the ROM from assembly
Open PowerShell in the project root:

    python .\selftest20\build_selftest20.py

## 3. Run the Icarus Verilog simulation first

    powershell -ExecutionPolicy Bypass -File .\selftest20\run_selftest20.ps1

Expected results: `tb_selftest20_mmio: PASS (20 instruction types, MMIO=20, RAM OK)` and `tb_selftest20_mmio: PASS negative control (detected SLL fault as -6)`. The negative control only changes the simulation ROM. It does not change the `.mem` file and is never loaded onto the board.
PASS waveform: `build/sim/waveform_selftest20_pass.vcd`. Negative-control waveform: `build/sim/waveform_selftest20_negative.vcd`.
Important: if the script fails, stop here. Do not load the FPGA.

## 4. Select the SELFTEST20 ROM in Gowin (only after simulation passes)

    python .\selftest20\activate_selftest20.py

The script backs up `src/program_uart_mmio.mem` and copies `selftest20/SELFTEST20.mem` over it.
If the Gowin project uses another copy, copy the new ROM there too and check the `MEM_FILE` path.

## 5. Load and test on the board
- Test with FPGA SRAM/JTAG first. There is no need to overwrite the SPI Flash that runs Fibonacci.
- In Gowin: Synthesize, Place & Route, Generate Bitstream, then program via SRAM/JTAG.
- When the FPGA starts, no Tera Term command is needed.
- LED shows `20` and Tera Term replies `Result: 20` (115200 8N1): all 20 checks pass.
- LED shows `-N` and UART shows `Result: -N`: check N failed. If nothing appears, check clock/reset, the IMEM path, faults and IO.
- Take photos of the LED, Tera Term, Programmer, waveform and PASS log for the report.
- This self-test runs real assembly software on real hardware. The arithmetic is not hard-coded in Verilog.

## 6. Restore the Fibonacci ROM
Point the ROM in `src` back to `programs/fibonacci_10.mem`:

    python .\toolchain\select_program.py fib

If a separate Gowin project copy is used, copy the ROM there again and rebuild the bitstream. SRAM programming and Flash programming are different modes.

## 7. Evidence limits
- `20` is the number of instruction types that passed, not an arithmetic result.
- SELFTEST20 checks sample cases and target/link behavior. It does not prove every input value or timing case. RTL regression, unit tests and static timing analysis are still needed.
- A simulation PASS is one layer of evidence. A real-board PASS is the second layer.
- Do not choose Erase Flash for a temporary test build.
