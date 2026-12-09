// Runs a bounded instruction demo on the SAME datapath as the v2 program.
// Captures the committed writeback and actual PC after the instruction edge.
module isa20_interactive_engine #(parameter MEM_FILE="src/program_multi_mmio.mem") (
 input wire clk,reset_n, input wire request,parse_error,
 input wire [5:0] id, input wire [31:0] a,b,
 output wire busy,output reg done,output reg [2:0] kind,
 output reg [31:0] word,pc_before,pc_after,wb,value,
 output reg [2:0] flags
);
 localparam IDLE=0,RESET_DEMO=1,DEMO_RUN=2,CHECK_NEXT=3,READBACK=4,
 RESET_RETURN=5,LEGACY=6,RESET_FAULT=7;
 localparam K_DEMO=0,K_LEGACY=1,K_ERROR=2,K_HELP=3,K_STATUS=4,K_CLEAR=5,K_FAULT=6;
 localparam RESET_CRYPTO=8,CRYPTO=9;
 reg [3:0] state;
 reg [5:0] crypto_op;
 reg [15:0] slot_valid;
 reg stage_valid, got_low;
 function valid_password;
 input [63:0] data;
 integer j;
 reg [7:0] c;
 reg zero_seen;
 begin
  valid_password=1'b1;
  zero_seen=1'b0;
  for(j=0;j<8;j=j+1)begin
   c=data[j*8+:8];
   if(c==0)begin
    if(j==0)valid_password=1'b0;
    zero_seen=1'b1;
   end else if(zero_seen || !((c>=8'h30 && c<=8'h39)||(c>=8'h41 && c<=8'h5a)||(c>=8'h61 && c<=8'h7a)))valid_password=1'b0;
  end
 end
 endfunction

 reg [4:0] op;reg [31:0] lat_a,lat_b;
 reg [2:0] legacy_id;reg [16:0] cycles;
 wire [31:0] encoded;wire enc_valid;
 isa20_encoder enc(.id(id[4:0]),.a(a),.b(b),.word(encoded),.valid(enc_valid));
 wire demo_mode=(state==RESET_DEMO||state==DEMO_RUN||state==CHECK_NEXT||state==READBACK);
 wire demo_hold=(state==CHECK_NEXT);
 wire cpu_rst=!reset_n||state==RESET_DEMO||state==RESET_RETURN||state==RESET_FAULT||state==RESET_CRYPTO;
 wire [31:0] cpu_pc,cpu_instr,cpu_wb,cpu_result;
 wire commit,result_strobe,ill,mis,acc,halted;
 assign busy=(state!=IDLE);
 cpu_isa20_interactive #(.MEM_FILE(MEM_FILE)) u_cpu(
  .clk(clk),.rst(cpu_rst),.demo_mode(demo_mode),.demo_hold(demo_hold),.demo_word(word),
  .demo_wb(cpu_wb),.demo_commit(commit),.operand_a(lat_a),.operand_b(lat_b),
  .command_id(legacy_id),.command_ready(state==LEGACY||state==CRYPTO),.result_data(cpu_result),.result_strobe(result_strobe),
  .illegal_instr(ill),.misaligned(mis),.access_fault(acc),.halted(halted),
  .debug_pc(cpu_pc),.debug_instr(cpu_instr),.decode_illegal_debug());
 always @(posedge clk or negedge reset_n)begin
  if(!reset_n)begin state<=IDLE;done<=0;kind<=K_STATUS;word<=0;pc_before<=0;pc_after<=0;wb<=0;value<=0;flags<=0;op<=0;lat_a<=0;lat_b<=0;legacy_id<=0;cycles<=0;crypto_op<=0;slot_valid<=0;stage_valid<=0;got_low<=0;end
  else begin
   done<=0;
   case(state)
    IDLE:begin
     if(parse_error)begin kind<=K_ERROR;done<=1;end
     else if(request)begin
      if(id>=1 && id<=20 && enc_valid)begin
       op<=id;lat_a<=a;lat_b<=b;word<=encoded;pc_before<=12;pc_after<=0;wb<=0;value<=0;flags<=0;cycles<=0;state<=RESET_DEMO;
      end else if(id>=21 && id<=26)begin
       legacy_id<=id-5'd20;lat_a<=a;lat_b<=b;cycles<=0;state<=LEGACY;
      end else if(id>=31 && id<=35)begin
       if((id==31 && !valid_password({b,a})) || (id>=32 && a>15) ||
          (id==32 && !stage_valid) || ((id==33||id==34) && !slot_valid[a[3:0]]))begin
        kind<=K_ERROR;done<=1;
       end else begin
        crypto_op<=id;legacy_id<=3'd7;lat_a<=a;lat_b<=(id==31)?(b|32'h80000000):({26'd0,id}-32'd31);
        got_low<=0;cycles<=0;wb<=0;value<=0;flags<=0;
        if(id==31)stage_valid<=0;
        if(id==32||id==35)slot_valid[a[3:0]]<=0;
        state<=RESET_CRYPTO;
       end
      end else if(id==28)begin kind<=K_HELP;done<=1;end
      else if(id==29)begin kind<=K_STATUS;done<=1;end
      else if(id==30)begin value<=0;kind<=K_CLEAR;done<=1;end
      else begin kind<=K_ERROR;done<=1;end
     end
    end
    RESET_DEMO:state<=DEMO_RUN;
    DEMO_RUN:begin
     cycles<=cycles+1'b1;
     if(halted || cycles==17'd100000)begin flags<={ill,mis,acc};pc_after<=cpu_pc;kind<=K_FAULT;state<=RESET_FAULT;end
     else if(cpu_pc==12)begin
      // At this rising edge, the actual instruction commits or faults.
      pc_before<=cpu_pc;wb<=cpu_wb;
      if(op==13 && commit)state<=READBACK;else state<=CHECK_NEXT;
     end
    end
    CHECK_NEXT:begin
     pc_after<=cpu_pc;flags<={ill,mis,acc};
     if(halted)begin kind<=K_FAULT;state<=RESET_FAULT;end
     else begin
      value<=(op==15||op==16)?((cpu_pc!=16)?32'd1:32'd0):wb;
      kind<=K_DEMO;state<=RESET_RETURN;
     end
    end
    READBACK:begin
     pc_after<=cpu_pc; // actual PC after SW, before readback LW
     if(cpu_pc==16 && commit)begin value<=cpu_wb;kind<=K_DEMO;state<=RESET_RETURN;end
     else begin flags<={ill,mis,acc};kind<=K_FAULT;state<=RESET_FAULT;end
    end
    RESET_RETURN:begin done<=1;state<=IDLE;end
    RESET_FAULT:begin done<=1;state<=IDLE;end
    LEGACY:begin
     cycles<=cycles+1'b1;
     if(result_strobe)begin value<=cpu_result;kind<=K_LEGACY;done<=1;state<=IDLE;end
     else if(halted || cycles==17'd100000)begin word<=cpu_instr;pc_before<=cpu_pc;pc_after<=cpu_pc;wb<=0;value<=0;flags<={ill,mis,acc};kind<=K_FAULT;state<=RESET_FAULT;end
    end
    RESET_CRYPTO:state<=CRYPTO;
    CRYPTO:begin
     cycles<=cycles+1'b1;
     if(halted || cycles==17'd100000)begin
      flags<={ill,mis,acc};word<=cpu_instr;pc_before<=cpu_pc;pc_after<=cpu_pc;
      kind<=K_FAULT;state<=RESET_FAULT;
     end else if(result_strobe)begin
      if(!got_low)begin wb<=cpu_result;got_low<=1;end
      else begin
       word<={26'd0,crypto_op};pc_before<=0;pc_after<=cpu_pc;
       if(crypto_op==34)begin
        value<=cpu_result;
        // Validate ASCII and zero padding, not cryptographic authentication.
        if(!valid_password({cpu_result,wb}))kind<=K_ERROR;
        else kind<=3'd7;
       end else begin
        value<=cpu_result;kind<=3'd7;
        if(crypto_op==31)stage_valid<=1;
        if(crypto_op==32)slot_valid[lat_a[3:0]]<=1;
       end
       state<=RESET_RETURN;
      end
     end
    end
    default:state<=IDLE;
   endcase
  end
 end
endmodule
