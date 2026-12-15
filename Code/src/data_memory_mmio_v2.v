
// Data memory plus MMIO region for UART inputs and CPU result.
// Verilog-2001, asynchronous read, synchronous write.
//
// Memory Optimization V1:
// - Narrow physical RAM index
// - Simplify RAM write enable
// - Preserve full 32-bit address validation
// - Preserve single-cycle CPU architecture
//
// Memory map:
// 0x0000..0x01FF : 128 x 32-bit local RAM
// 0x1000 : operand A
// 0x1004 : operand B
// 0x1008 : command ID
// 0x100C : command ready
// 0x1010 : CPU result

module data_memory_mmio_v2 #(
    parameter MEM_SIZE = 128
)(
    input  wire        clk,
    input  wire        rst,

    input  wire [31:0] addr,
    input  wire [31:0] wr_data,

    input  wire        mem_write,
    input  wire        mem_read,

    input  wire [31:0] operand_a,
    input  wire [31:0] operand_b,
    input  wire [2:0]  command_id,
    input  wire        command_ready,

    output reg  [31:0] result_data,
    output reg         result_strobe,

    output wire [31:0] rd_data,
    output wire        addr_misaligned,
    output wire        addr_out_of_range
);

    // ==========================================
    // 1. LOCAL DATA RAM
    // ==========================================

    localparam integer RAM_INDEX_BITS =
        (MEM_SIZE > 1) ? $clog2(MEM_SIZE) : 1;

    reg [31:0] mem [0:MEM_SIZE-1];

    // 128 words require only 7 index bits.
    // Default configuration: addr[8:2].

    wire [RAM_INDEX_BITS-1:0] ram_index =
        addr[RAM_INDEX_BITS+1:2];

    // Full 32-bit range validation.
    // Do not allow invalid addresses to wrap
    // into the physical RAM.

    wire in_ram = (addr < (MEM_SIZE * 4));

    // ==========================================
    // 2. MMIO ADDRESS DECODER
    // ==========================================

    wire io_a =
        (addr == 32'h00001000);

    wire io_b =
        (addr == 32'h00001004);

    wire io_op =
        (addr == 32'h00001008);

    wire io_ready =
        (addr == 32'h0000100C);

    wire io_result =
        (addr == 32'h00001010);

    wire io_valid =
        io_a ||
        io_b ||
        io_op ||
        io_ready ||
        io_result;

    // ==========================================
    // 3. ADDRESS VALIDATION
    // ==========================================

    assign addr_misaligned =
        (addr[1:0] != 2'b00);

    assign addr_out_of_range =
        !in_ram && !io_valid;

    wire addr_valid =
        !addr_misaligned &&
        !addr_out_of_range;

    // ==========================================
    // 4. OPTIMIZED RAM WRITE ENABLE
    // ==========================================
    //
    // in_ram already guarantees that the
    // address is inside local RAM.
    //
    // No additional MMIO range check is
    // required for a local RAM write.

    wire ram_write =
        mem_write &&
        in_ram &&
        !addr_misaligned;

    // ==========================================
    // 5. MMIO READ DATA
    // ==========================================

    reg [31:0] io_read_data;

    always @* begin

        io_read_data = 32'd0;

        if (io_a)
            io_read_data = operand_a;

        else if (io_b)
            io_read_data = operand_b;

        else if (io_op)
            io_read_data = {29'd0, command_id};

        else if (io_ready)
            io_read_data = {31'd0, command_ready};

    end

    // ==========================================
    // 6. ASYNCHRONOUS MEMORY READ
    // ==========================================
    //
    // Preserve single-cycle LW execution.

    assign rd_data =
        (mem_read && addr_valid)
        ? (in_ram
            ? mem[ram_index]
            : io_read_data)
        : 32'd0;

    // ==========================================
    // 7. SYNCHRONOUS RAM WRITE
    // ==========================================

    always @(posedge clk) begin

        if (ram_write)
            mem[ram_index] <= wr_data;

    end

    // ==========================================
    // 8. MMIO RESULT REGISTER
    // ==========================================

    always @(posedge clk) begin

        if (rst) begin

            result_data   <= 32'd0;
            result_strobe <= 1'b0;

        end

        else begin

            result_strobe <= 1'b0;

            if (mem_write &&
                addr_valid &&
                io_result) begin

                result_data   <= wr_data;
                result_strobe <= 1'b1;

            end

        end

    end

endmodule
