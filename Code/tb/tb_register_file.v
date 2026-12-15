// =============================================================================
// Testbench : tb_register_file (Verilog-2001)
// Project   : RISC-V 32-bit Single-Cycle CPU - SEP490_G93
// Branch    : Phuoc (Tester)
// DUT       : register_file.v - 32 registers of 32 bits,
//             2 asynchronous read ports, 1 synchronous write port.
//             x0 always reads 0 and cannot be written.
//
// Run:
//   iverilog -g2001 -Wall -s tb_register_file -o out/tb_register_file.vvp \
//       src/register_file.v tb/tb_register_file.v
//   vvp out/tb_register_file.vvp
//
// Note: reads are asynchronous, check after #1;
//        writes are synchronous, wait for a clock edge before reading back.
// =============================================================================

`timescale 1ns/1ps

module tb_register_file;
    reg        clk, rst, reg_write;
    reg  [4:0]  rs1_addr, rs2_addr, rd_addr;
    reg  [31:0] rd_data;
    wire [31:0] rs1_data, rs2_data;
    integer errors, tests, i;

    register_file dut (
        .clk(clk), .rst(rst),
        .rs1_addr(rs1_addr), .rs2_addr(rs2_addr),
        .rs1_data(rs1_data), .rs2_data(rs2_data),
        .rd_addr(rd_addr), .rd_data(rd_data), .reg_write(reg_write)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    initial begin
        $dumpfile("out/waveform_register_file.vcd");
        $dumpvars(0, tb_register_file.clk, tb_register_file.rst,
                  tb_register_file.rs1_addr, tb_register_file.rs2_addr,
                  tb_register_file.rs1_data, tb_register_file.rs2_data,
                  tb_register_file.rd_addr, tb_register_file.rd_data,
                  tb_register_file.reg_write);
    end

    // Check one read port.
    task check_read;
        input [4:0]  addr;
        input [31:0] expected;
        input        is_rs1; // 1: read via rs1, 0: read via rs2
        begin
            tests = tests + 1;
            if (is_rs1) begin
                rs1_addr = addr; #1;
                if (rs1_data !== expected) begin
                    $display("FAIL read x%0d (rs1) got=%08h expected=%08h",
                             addr, rs1_data, expected);
                    errors = errors + 1;
                end else
                    $display("PASS read x%0d actual=%08h expected=%08h",
                             addr, rs1_data, expected);
            end else begin
                rs2_addr = addr; #1;
                if (rs2_data !== expected) begin
                    $display("FAIL read x%0d (rs2) got=%08h expected=%08h",
                             addr, rs2_data, expected);
                    errors = errors + 1;
                end else
                    $display("PASS read x%0d actual=%08h expected=%08h",
                             addr, rs2_data, expected);
            end
        end
    endtask

    // Write one register: set data, wait one clock edge, clear reg_write.
    task write_reg;
        input [4:0]  addr;
        input [31:0] data;
        begin
            rd_addr = addr; rd_data = data; reg_write = 1'b1;
            @(posedge clk); #1;
            reg_write = 1'b0;
        end
    endtask

    // Synchronous reset: hold rst for 2 cycles.
    task do_reset;
        begin
            rst = 1'b1; reg_write = 1'b0;
            @(posedge clk); #1;
            @(posedge clk); #1;
            rst = 1'b0;
        end
    endtask

    initial begin
        errors = 0; tests = 0;
        rst = 1'b1; reg_write = 1'b0;
        rs1_addr = 0; rs2_addr = 0; rd_addr = 0; rd_data = 0;

        // 1. Reset: all registers go to 0.
        do_reset();
        check_read(5'd0,  32'd0, 1'b1);
        check_read(5'd1,  32'd0, 1'b1);
        check_read(5'd31, 32'd0, 1'b0);

        // 2. Write then read back on both read ports.
        write_reg(5'd1, 32'd5);
        check_read(5'd1, 32'd5, 1'b1);
        write_reg(5'd2, 32'h12345678);
        check_read(5'd2, 32'h12345678, 1'b0);
        // Read two registers at the same time.
        rs1_addr = 5'd1; rs2_addr = 5'd2; #1;
        tests = tests + 1;
        if (rs1_data !== 32'd5 || rs2_data !== 32'h12345678) begin
            $display("FAIL dual read got=%08h/%08h expected=00000005/12345678",
                     rs1_data, rs2_data);
            errors = errors + 1;
        end else
            $display("PASS dual read x1=00000005 x2=12345678");

        // 3. Gia tri bien.
        write_reg(5'd31, 32'hFFFFFFFF);
        check_read(5'd31, 32'hFFFFFFFF, 1'b1);
        write_reg(5'd10, 32'h80000000);
        check_read(5'd10, 32'h80000000, 1'b0);

        // 4. Write x0: x0 still reads 0.
        write_reg(5'd0, 32'hFFFFFFFF);
        check_read(5'd0, 32'd0, 1'b1);
        check_read(5'd0, 32'd0, 1'b0);

        // 5. reg_write = 0: no write happens.
        rd_addr = 5'd1; rd_data = 32'd99; reg_write = 1'b0;
        @(posedge clk); #1;
        check_read(5'd1, 32'd5, 1'b1);

        // 6. Write all of x1..x31 with distinct values, read them all back.
        for (i = 1; i < 32; i = i + 1)
            write_reg(i[4:0], i * 32'd100);
        for (i = 1; i < 32; i = i + 1)
            check_read(i[4:0], i * 32'd100, 1'b1);

        // 7. Reset again: everything returns to 0.
        do_reset();
        check_read(5'd1,  32'd0, 1'b1);
        check_read(5'd31, 32'd0, 1'b0);

        if (errors == 0)
            $display("tb_register_file: PASS (%0d checks)", tests);
        else
            $display("tb_register_file: FAIL (%0d/%0d errors)", errors, tests);
        $finish;
    end

    initial begin
        #20000;
        $display("tb_register_file: FAIL timeout");
        $finish;
    end
endmodule
