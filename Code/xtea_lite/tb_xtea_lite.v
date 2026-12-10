`timescale 1ns/1ps
// Parser + CPU/ROM/RAM + UART reply formatter. Feed RX bytes directly;
// check the bytes accepted by the serial transmitter (not physical UART RX).
module tb_xtea_lite;
 reg clk=0; always #10 clk=~clk;
 reg reset_n=0;
 reg [7:0] rx_data=0; reg rx_valid=0;
 wire [5:0] id; wire [31:0] a,b;
 wire valid,error,parsing,busy,done,tx_busy,tx;
 wire [2:0] kind,flags;
 wire [31:0] word,pc_before,pc_after,wb,value;
 isa20_interactive_parser parser(.clk(clk),.reset_n(reset_n),.busy(busy||done||valid||error||tx_busy),.rx_data(rx_data),.rx_valid(rx_valid),.id(id),.a(a),.b(b),.valid(valid),.error(error),.parsing(parsing));
 isa20_interactive_engine dut(.clk(clk),.reset_n(reset_n),.request(valid),.parse_error(error),.id(id),.a(a),.b(b),.busy(busy),.done(done),.kind(kind),.word(word),.pc_before(pc_before),.pc_after(pc_after),.wb(wb),.value(value),.flags(flags));
 isa20_interactive_tx #(.CLK_HZ(1000000),.BAUD(100000)) formatter(.clk(clk),.reset_n(reset_n),.start(done),.kind(kind),.word(word),.pc_before(pc_before),.pc_after(pc_after),.wb(wb),.value(value),.bcd(32'd0),.flags(flags),.tx(tx),.busy(tx_busy));
 reg [7:0] captured[0:255]; integer count=0;
 always @(posedge clk) if(reset_n && formatter.launch)begin
  captured[count]=formatter.ch; count=count+1;
 end
 task send_byte(input [7:0] c);
 begin @(negedge clk);rx_data=c;rx_valid=1;@(negedge clk);rx_valid=0;end
 endtask
 task cmd(input string line,input [2:0] want_kind,input [31:0] want_low,want_high,input string reply);
 integer j,t;
 begin
  @(negedge clk);count=0;
  for(j=0;j<line.len();j=j+1)send_byte(line[j]);
  send_byte(13);
  t=0;while(!done && t<110000)begin @(negedge clk);t=t+1;end
  if(!done || kind!==want_kind)begin $display("FAIL %s kind=%d done=%b",line,kind,done);$fatal(1);end
  if(want_kind==7 && (wb!==want_low || value!==want_high))begin $display("FAIL %s wb=%h value=%h",line,wb,value);$fatal(1);end
  if(want_kind==1 && value!==want_high) $fatal(1,"Legacy value mismatch");
  @(negedge clk);t=0;
  while(tx_busy && t<100000)begin @(negedge clk);t=t+1;end
  if(tx_busy)$fatal(1,"TX timeout");
  if(reply.len()!=0)begin
   if(count!=reply.len()+4 || captured[0]!==13 || captured[1]!==10 || captured[count-2]!==13 || captured[count-1]!==10) $fatal(1,"Bad response framing for %s, count=%d",line,count);
   for(j=0;j<reply.len();j=j+1) if(captured[j+2]!==reply[j])$fatal(1,"Wrong response byte for %s at %d",line,j);
  end
 end
 endtask
 initial begin
  repeat(4)@(negedge clk);reset_n=1;
  cmd("DEC 0",2,0,0,"");
  cmd("SAVE 0",2,0,0,"");
  cmd("ENC Hieu2026",7,32'hf9688708,32'h0063c0f8,"CIPHER=0x0063C0F8 0xF9688708");
  cmd("DEC 0x0063C0F8 0xF9688708",7,32'h75656948,32'h36323032,"TEXT=Hieu2026");
  cmd("enc 000Abc",7,32'h5b3d8776,32'hc66ac354,"CIPHER=0xC66AC354 0x5B3D8776");
  cmd("DEC 0xC66AC354 0x5B3D8776",7,32'h41303030,32'h00006362,"TEXT=000Abc");
  cmd("ENC A",7,32'h559400f4,32'h946e21cb,"CIPHER=0x946E21CB 0x559400F4");
  cmd("ENC a",7,32'ha8748fe0,32'hed6fabeb,"CIPHER=0xED6FABEB 0xA8748FE0");
  cmd("ENC 123456789",2,0,0,"");
  cmd("ENC",2,0,0,"");
  cmd("ENC a-b",2,0,0,"");
  cmd("ENC ab cd",2,0,0,"");
  cmd("LOAD 0",2,0,0,"");
  cmd("ERASE 0",2,0,0,"");
  cmd("SUM 10",1,0,55,"");
  cmd("FIB 10",1,0,55,"");
  cmd("TEST20",1,0,20,"");
  @(negedge clk);reset_n=0;repeat(4)@(negedge clk);reset_n=1;
  cmd("DEC 0x0063C0F8 0xF9688708",7,32'h75656948,32'h36323032,"TEXT=Hieu2026");
  $display("PASS XTEA Lite parser/engine/formatter integration");$finish;
 end
endmodule
