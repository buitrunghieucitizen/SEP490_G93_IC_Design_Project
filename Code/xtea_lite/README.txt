XTEA LITE - RISC-V 32-bit Single-Cycle (ISA20)
Baseline: GitHub commit 7f6feb9450e3bbd470c114055865585ab60e4875.

1. Close Gowin. Back up the current source. Restore src and Project_Capstone.gprj from the commit above with git restore. Do not delete untracked files with git clean.
2. Unzip outside the repo. Open CMD in the XTEA_Lite folder.
   python install_xtea_lite.py "D:\SEP490_IC_Design\Project\SEP490_G93_IC_Design_Project"
   Only when the DRY RUN is OK:
   python install_xtea_lite.py "D:\SEP490_IC_Design\Project\SEP490_G93_IC_Design_Project" --apply
   If it says STOP, do not force the install; check the mismatched files. Backups are created outside the repo.
3. Run the tests:
   python test_firmware.py
   python run_lite_tests.py "D:\SEP490_IC_Design\Project\SEP490_G93_IC_Design_Project"
   iverilog and vvp must be in PATH. The RTL test runner uses the active Gowin FileList, the 3 ISA20 testbenches in Code/tb and the new Lite testbench. Do not run the Stage3 run_repo_tests.py (it needs I2C).
4. If everything passes, open Gowin and select the top uart_cpu_isa20_interactive_top; clock constraint 50 MHz (20 ns); Synthesize and read the report; Place & Route; check Setup/Hold and the new bitstream. Only load the new bitstream if the build succeeds. There are no P&R results for the Lite version yet.
5. Tera Term: 115200, 8N1, no flow control, local echo. Wait for the FPGA reply before typing the next command.
   ENC Hieu2026
   CIPHER=0x0063C0F8 0xF9688708
   DEC 0x0063C0F8 0xF9688708
   TEXT=Hieu2026
   ENC abc123
   CIPHER=0x8E910C77 0x0D59E2B9
   DEC 0x8E910C77 0x0D59E2B9
   TEXT=abc123
   TEST20, FIB 10, SUM 10 and ADD 15 3 still need testing.

Design: ENC takes 1-8 ASCII characters A-Z/a-z/0-9 with zero padding. DEC takes two 32-bit words, high first then low, the same order CIPHER prints. Ciphertext can be entered again after reset or on another computer if the FPGA runs the same firmware. Ciphertext is not stored on the board. No dynamic key, EEPROM, I2C, MAC or SAVE/LOAD/ERASE. The public fixed demo key is 00010203 04050607 08090A0B 0C0D0E0F. This is not a security product; do not use real passwords or data. The ASCII check in DEC is not authentication. XTEA runs 32 cycles (64 half-rounds) as RV32I machine code; the key stays in registers; data RAM is not used for key/cipher storage. ROM is 256 words (217 used by firmware), RAM stays 128 words.

Four files change: isa20_interactive_engine.v, isa20_interactive_parser.v, isa20_interactive_tx.v and program_multi_mmio.mem. CPU/datapath/ALU/Register File/Memory modules, CST/SDC/top and the Gowin project are not changed by the installer. Assembly source: xtea_lite.S. Build: build_lite.py. Firmware test: test_firmware.py and test_firmware_results.txt. 1022 machine-code runs and 6 legacy firmware tests were run on the RV32I model, and source anchors were checked against GitHub. RTL tests on Icarus, synthesis and P&R had not been run in that environment. A dry run and RTL tests on the user machine are required.
