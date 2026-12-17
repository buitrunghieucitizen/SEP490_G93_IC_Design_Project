# SEP490 G93 — Bổ sung bộ kiểm thử ISA20

## Mục đích

Khôi phục khả năng chạy lại testbench cho Hình 6.4 (trace) và Hình 6.6 (ISA20 Interactive), không thay đổi RTL, không cần GNU Toolchain hay build FPGA.

## 1. Copy file

Giải nén ZIP và merge thư mục `Code/` vào thư mục gốc của repository `SEP490_G93_IC_Design_Project`. Các file mới:

- `Code/tb/instruction_vectors.vh`: 20 lời gọi `check_demo` đúng interface của CPU testbench; SW trước LW. Không đổi file `uart_vectors.vh` đã có.
- `Code/tb/tools/generate_trace.py`: sinh Golden Reference Trace theo semantics của ISA20, dựa trên mô hình ISS hiện có; mặc định gọi assembler `asm20.py` trên `MULTIPROGRAM.S`, so sánh ROM đã dịch với ROM RTL trước khi sinh trace.
- `Code/tb/vectors/expected_trace.txt`: trace đã sinh từ ROM GitHub hiện tại, 115 bước.
- `Code/tb/tools/run_isa20_tests.py`: chạy 4 testbench gốc, lưu log compile và simulation, kiểm tra marker PASS và coverage.
- `Code/tb/run_isa20_tests.ps1`: wrapper PowerShell.

Không cần thay đổi file `.v` nào. File trace dùng ROM TEST20 (không phải UART vectors). Script tạo trace riêng, không thay đổi `verify_iss.py`.

## 2. Chạy trên Windows

Mở PowerShell tại thư mục gốc repo. Kiểm tra `py --version`, `iverilog -V`, `vvp -V`. Cần Python 3 và Icarus Verilog đã cài, không cần pip.

Nếu Icarus có trong PATH:

```powershell
powershell -ExecutionPolicy Bypass -File .\Code\tb\run_isa20_tests.ps1
```

Nếu Icarus không nằm trong PATH (ví dụ đường dẫn trong script regression cũ của nhóm):

```powershell
powershell -ExecutionPolicy Bypass -File .\Code\tb\run_isa20_tests.ps1 -Iverilog "E:\down\iverilog\bin\iverilog.exe" -Vvp "E:\down\iverilog\bin\vvp.exe"
```

Thay đường dẫn theo máy thực tế. Script mặc định sử dụng `Code/src` và chạy với working directory `Code`, để `$readmemh("src/program_multi_mmio.mem")` tìm đúng ROM. Nếu muốn dùng đúng RTL trong project Gowin, thêm `-RtlRoot ".\Project_Capstone"`. Nếu muốn chạy thêm UART 115200 baud, thêm `-RealUart` (chạy lâu hơn). Cụm UART mặc định dùng tốc độ mô phỏng nhanh theo testbench gốc.

Có thể chạy Python trực tiếp:

```powershell
py .\Code\tb\tools\run_isa20_tests.py
```

Chỉ sinh trace, không cần Icarus:

```powershell
py .\Code\tb\tools\generate_trace.py
```

Nếu source Assembly không khớp ROM, script dừng thay vì sinh đáp án từ ROM lỗi thời. Không tự ý bỏ kiểm tra này.

## 3. Kết quả cần lấy cho report

Mặc định trong `Code/out/isa20_interactive/` (hoặc `Project_Capstone/out/isa20_interactive/` nếu dùng -RtlRoot):

- Hình 6.4: `tb_isa20_trace.log`, `trace.vcd`.
- Hình 6.6: `tb_isa20_interactive_cpu.log`, `tb_isa20_interactive_parser.log`, `tb_isa20_interactive_uart.log`, `cpu.vcd`.
- `generate_trace.log` ghi lại quá trình sinh Golden Reference Trace.
- Các file `.compile.log` chứa thông báo biên dịch; file `.vvp` là output simulator.

Testbench parser và UART gốc không gọi `$dumpfile`, vì vậy script không tự tạo VCD cho hai testbench này. Dùng log nếu Hình 6.6 trình bày kết quả PASS của ba testbench. Mở VCD bằng GTKWave khi cần waveform.

Kết quả **mong đợi sau khi thực sự chạy RTL**:

```text
PASS tb_isa20_trace steps=115 mask=fffff result=20
PASS tb_isa20_interactive_cpu: ... checks, coverage=fffff
PASS tb_isa20_interactive_parser: ... directed cases
PASS tb_isa20_interactive_uart: ... exact serial replies REAL_UART=0
ALL ISA20 TESTS PASSED
```

Không dùng các dòng minh họa này thay cho log thực tế. Nếu compile/simulation fail, script dừng, lưu log tại đường dẫn đã nêu.

## 4. Trace format

Mỗi dòng gồm 10 trường HEX, không có header, đúng `$fscanf` của `tb_isa20_trace.v`:

`PC INSTR NEXT_PC RD WB STORE STORE_ADDR STORE_DATA MMIO_RESULT SLOT`

RD=0 nghĩa là không có ghi thanh ghi khác x0. STORE=1 nếu ghi RAM/MMIO. MMIO_RESULT=1 ở bước SW vào 0x1010; dòng cuối ghi 0x14 (20). SLOT=0..19 (hex 00..13) theo thứ tự instruction trong testbench. PC trace bắt đầu 0, không phải 0xC như CPU Interactive. Đầu vào mô phỏng: command_id=6, A=0, B=0, ready=1. RAM chưa khởi tạo; mô hình từ chối đọc RAM chưa ghi.

## 5. Kiểm tra đã thực hiện / giới hạn

- `instruction_vectors.vh`: 20 vector, ID 1..20, dựa trên đáp án `uart_vectors.vh` hiện có.
- Trace đã sinh từ bản sao ROM 256 words có Git blob SHA `706f74b05adeb7206aeff3e1b293f0f06aa40615`, khớp `Code/src/program_multi_mmio.mem` trên main tại thời điểm kiểm tra.
- Python reference: 115 steps, đủ 20 loại lệnh, đúng 1 lần ghi MMIO, kết quả 20; negative control SLL -> SRL cho -6. Kiểm tra định dạng 10 trường và tính liên tục PC: PASS.
- Python syntax check: PASS.
- Chưa chạy assembler mode của script với bản repo đầy đủ trên máy này. Trace sẵn có được sinh từ ROM đã đối chiếu Git blob, không phải từ kết quả simulation.
- Chưa chạy Icarus Verilog, PowerShell hoặc phần cứng FPGA trong môi trường tạo gói; các trạng thái PASS trên là kiểm tra mô hình Python và cấu trúc file, không phải RTL PASS.
- Gói chỉ bổ sung file; chưa commit/push GitHub. Cần chạy trên repo local và commit các file mới sau khi xác nhận.
