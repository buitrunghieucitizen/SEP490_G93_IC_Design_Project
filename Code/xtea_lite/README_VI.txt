XTEA LITE - RISC-V 32-bit Single-Cycle (ISA20)
Baseline: GitHub commit 7f6feb9450e3bbd470c114055865585ab60e4875.

1. Dong Gowin. Sao luu source hien tai. Khoi phuc src va Project_Capstone.gprj tu commit tren bang git restore (xem huong dan trong chat). Khong xoa file chua theo doi bang git clean.
2. Giai nen ZIP ra ngoai repo. Mo CMD trong thu muc XTEA_Lite.
   python install_xtea_lite.py "D:\SEP490_IC_Design\Project\SEP490_G93_IC_Design_Project"
   Chi khi DRY RUN OK:
   python install_xtea_lite.py "D:\SEP490_IC_Design\Project\SEP490_G93_IC_Design_Project" --apply
   Neu STOP: khong ep cai; kiem tra file mismatch. Backup duoc tao ngoai repo.
3. Chay test:
   python test_firmware.py
   python run_lite_tests.py "D:\SEP490_IC_Design\Project\SEP490_G93_IC_Design_Project"
   Can iverilog va vvp trong PATH. RTL test runner su dung FileList active cua Gowin va 3 TB ISA20 trong Code/tb + TB Lite moi. Khong chay run_repo_tests.py cua Stage3 (can I2C).
4. Neu tat ca PASS, mo Gowin, chon dung top uart_cpu_isa20_interactive_top; clock constraint 50MHz (20ns); Synthesize, xem report; Place & Route; kiem tra Setup/Hold va bitstream moi. Chi nap bitstream moi neu build thanh cong. Chua co ket qua P&R cua ban Lite.
5. Tera Term: 115200, 8N1, no flow control, local echo. Moi lenh cho FPGA tra loi roi moi nhap lenh tiep.
   ENC Hieu2026
   CIPHER=0x0063C0F8 0xF9688708
   DEC 0x0063C0F8 0xF9688708
   TEXT=Hieu2026
   ENC abc123
   CIPHER=0x8E910C77 0x0D59E2B9
   DEC 0x8E910C77 0x0D59E2B9
   TEXT=abc123
   TEST20, FIB 10, SUM 10, ADD 15 3 van can kiem thu.

Thiet ke: ENC nhan 1-8 ky tu ASCII A-Z/a-z/0-9, zero padding. DEC nhan hai word 32-bit, high truoc low sau, giong thu tu in CIPHER. Co the nhap lai ciphertext sau reset hoac doi may tinh neu FPGA da nap lai cung firmware. Khong luu ciphertext tren board. Khong KEY dong, khong EEPROM, I2C, MAC, SAVE/LOAD/ERASE. Khoa DEMO cong khai co dinh 00010203 04050607 08090A0B 0C0D0E0F. Khong phai san pham bao mat; khong dung mat khau/dulieu that. Kiem tra ASCII khi DEC khong phai xac thuc. XTEA 32 chu ky (64 half-rounds), chay bang ma may RV32I; key nam trong thanh ghi; khong dung data RAM lam vung luu key/cipher. ROM 256 word (217 word firmware su dung), RAM 128 word giu nguyen.

Thay doi 4 file: isa20_interactive_engine.v, isa20_interactive_parser.v, isa20_interactive_tx.v, program_multi_mmio.mem. CPU/datapath/ALU/Register File/Memory module, CST/SDC/top/Gowin project khong thay doi boi installer. Source assembly: xtea_lite.S. Build: build_lite.py. Test firmware: test_firmware.py va test_firmware_results.txt. Da chay 1022 machine-code runs va 6 legacy firmware tests tren mo hinh RV32I; da doi chieu cac anchor source voi GitHub. Chua chay test RTL tren Icarus trong moi truong hien tai, chua synthesize hay P&R. Dry run va test RTL tren may nguoi dung la bat buoc.
