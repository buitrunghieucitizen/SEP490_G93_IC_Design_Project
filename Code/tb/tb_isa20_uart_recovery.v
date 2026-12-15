`timescale 1ns/1ps
module tb_isa20_uart_recovery;
 reg clk=0;always #10 clk=~clk;
 reg reset_n=0,busy=0,rx_valid=0;reg [7:0] rx_data=0;
 wire [5:0] id;wire [31:0] a,b;wire valid,error,parsing;
 integer accepted=0,rejected=0;
 reg [5:0] last_id;reg [31:0] last_a,last_b;
 isa20_interactive_parser dut(.clk(clk),.reset_n(reset_n),.busy(busy),.rx_data(rx_data),.rx_valid(rx_valid),.id(id),.a(a),.b(b),.valid(valid),.error(error),.parsing(parsing));
 always @(negedge clk)begin if(valid)begin accepted=accepted+1;last_id=id;last_a=a;last_b=b;end if(error)rejected=rejected+1;end
 task chr;input [7:0] c;begin @(negedge clk);#1;rx_data=c;rx_valid=1;@(negedge clk);#1;rx_valid=0;end endtask
 task send_text;input [8*64-1:0] s;integer j;begin for(j=63;j>=0;j=j-1)if(s[j*8+:8]!=0)chr(s[j*8+:8]);end endtask
 task pause;input integer n;begin repeat(n)@(posedge clk);#1;end endtask
 task good;input [8*64-1:0] s;input [5:0] op;input [31:0] va,vb;integer ac,er;
 begin ac=accepted;er=rejected;send_text(s);chr(13);pause(150);
 if(accepted!=ac+1||rejected!=er||last_id!==op||last_a!==va||last_b!==vb)$fatal(1,"FAIL %0s: id=%d a=%h b=%h accepted=%d rejected=%d",s,last_id,last_a,last_b,accepted-ac,rejected-er);
 $display("PASS %0s",s);end endtask
 task bad;input [8*64-1:0] s;integer ac,er;begin ac=accepted;er=rejected;send_text(s);chr(13);pause(150);if(accepted!=ac||rejected!=er+1)$fatal(1,"Expected error for %0s",s);end endtask
 initial begin
 pause(4);reset_n=1;pause(2);
 send_text("garbage");pause(410);if(accepted!=0||rejected!=0)$fatal(1,"Partial input emitted response");chr(8'h15);
 good("XOR 15 3",5,15,3);
 send_text("junk");chr(8'h15);good("XOR 15 3",5,15,3);
 send_text("junk");chr(8'h03);good("ADD 4 5",1,4,5);
 chr(0);chr(8'hff);chr(8'h11);chr(8'h15);good("XOR 15 3",5,15,3);
 chr(27);send_text("[A");chr(27);send_text("[<0;4;8M");chr(8'h15);good("XOR 15 3",5,15,3);
 chr(27);send_text("OP");chr(8'h15);good("FIB 10",25,10,0);
 send_text("ADD 1 ");chr(27);send_text("[D");chr(8'h15);good("ADD 1 2",1,1,2);
 send_text("XOR 15 ");pause(200);good("3",5,15,3);
 begin:busy_drop_check integer ac,er;ac=accepted;er=rejected;busy=1;send_text("ADD 1");busy=0;pause(410);if(accepted!=ac||rejected!=er)$fatal(1,"Busy-time input was not dropped: accepted=%d rejected=%d",accepted-ac,rejected-er);$display("PASS busy-time input dropped");end chr(8'h15);good("STATUS",29,0,0);
 busy=1;send_text("ADD 1");busy=0;chr(8'h15);good("STATUS",29,0,0);
 send_text("ABCDEFGHIJKLMNOPQRSTUVWXYZABCDEFGHIJKLMNOPQRSTUVWXYZ");pause(410);chr(8'h15);good("XOR 15 3",5,15,3);
 bad("XOR 15");good("XOR 15 3",5,15,3);
 bad("ADD 1 2 3");good("SRA -16 2",8,-16,2);
 good("AND 0xFFFFFFFF 15",3,32'hffffffff,15);good("15+7",21,15,7);good("TEST20",26,0,0);
 chr(10);chr(13);pause(150);if(rejected!=2)$fatal(1,"Unexpected errors: %d",rejected);
 $display("PASS tb_isa20_uart_recovery: accepted=%d rejected=%d",accepted,rejected);$finish;
 end
 initial begin #2000000;$fatal(1,"Timeout");end
endmodule
