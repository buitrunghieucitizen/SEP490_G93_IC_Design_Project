
// =============================================================================
// Module  : program_counter
// Project : RISC-V 32-bit Single-Cycle CPU
// =============================================================================

module program_counter #(
    parameter IMEM_DEPTH = 256
)(
    input  wire        clk,
    input  wire        rst,
    input  wire [31:0] pc_next,
    output wire [31:0] pc_current
);

    localparam integer PC_STORAGE_BITS =
        $clog2(IMEM_DEPTH * 4 + 1);

    reg [PC_STORAGE_BITS-1:0] pc_storage;

    assign pc_current = pc_storage;

    always @(posedge clk) begin
        if (rst)
            pc_storage <= {PC_STORAGE_BITS{1'b0}};
        else
            pc_storage <= pc_next[PC_STORAGE_BITS-1:0];
    end

endmodule
