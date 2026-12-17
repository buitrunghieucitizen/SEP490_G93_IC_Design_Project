// =============================================================================
// Module  : register_file
// Project : RISC-V 32-bit Single-Cycle CPU
// Language: Verilog-2001
//
// Structure: 32 x 32-bit register array, two asynchronous read ports,
// one synchronous write port. x0 is architecturally hardwired to zero.
// =============================================================================

module register_file (
    input  wire        clk,        // Clock
    input  wire        rst,        // Synchronous reset
    // Read ports (asynchronous)
    input  wire [4:0]  rs1_addr,   // Source register 1 address (instr[19:15])
    input  wire [4:0]  rs2_addr,   // Source register 2 address (instr[24:20])
    output wire [31:0] rs1_data,   // Source register 1 data
    output wire [31:0] rs2_data,   // Source register 2 data
    // Write port (synchronous)
    input  wire [4:0]  rd_addr,    // Destination register address (instr[11:7])
    input  wire [31:0] rd_data,    // Data to write
    input  wire        reg_write   // Write enable (from control_unit)
);

    // -------------------------------------------------------------------------
    // Register array. Physical mapping depends on synthesis and target device.
    // -------------------------------------------------------------------------
    reg [31:0] regfile [0:31];

    // -------------------------------------------------------------------------
    // Synchronous write on the rising clock edge
    // IMPORTANT: never write x0, it must stay 0
    // -------------------------------------------------------------------------
    integer i;
    always @(posedge clk) begin
        if (rst) begin
            // Synchronous reset clears all registers
            // Clear all registers on the synchronous CPU reset.
            for (i = 0; i < 32; i = i + 1)
                regfile[i] <= 32'd0;
        end else begin
            if (reg_write && (rd_addr != 5'd0))
                regfile[rd_addr] <= rd_data;
        end
    end

    // -------------------------------------------------------------------------
    // Asynchronous reads required by this single-cycle datapath.
    // x0 always reads as zero, independently of the stored array element.
    // -------------------------------------------------------------------------
    assign rs1_data = (rs1_addr == 5'd0) ? 32'd0 : regfile[rs1_addr];
    assign rs2_data = (rs2_addr == 5'd0) ? 32'd0 : regfile[rs2_addr];

endmodule
