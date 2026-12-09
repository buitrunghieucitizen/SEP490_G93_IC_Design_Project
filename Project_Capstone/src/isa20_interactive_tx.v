// UART reply formatter. Full 32-bit hexadecimal telemetry is never clipped by LED.
// Serial output only; enable local echo in Tera Term. One request at a time.
module isa20_interactive_tx #(parameter CLK_HZ=50000000,BAUD=115200)(
 input wire clk,reset_n,start,input wire [2:0] kind,
 input wire [31:0] word,pc_before,pc_after,wb,value,bcd,input wire [2:0] flags,
 output wire tx,busy);
 localparam [1527:0] help_text=1528'h0d0a4144442053554220414e44204f5220584f5220534c4c2053524c20535241204144444920414e4449204f524920584f5249205357204c572042455120424e45204a414c204a414c52204c55492041554950433b2053554d20464942205445535432302053544154555320434c4541520d0a454e432070617373776f72642028312d3820412d5a20612d7a20302d39293b205341564520736c6f743b204c4f414420736c6f743b2044454320736c6f743b20455241534520736c6f740d0a;
 wire [63:0] password_data={value,wb};
 reg [3:0] password_len;
 integer p;
 always @* begin
  password_len=0;
  for(p=0;p<8;p=p+1) if(password_data[p*8+:8]!=0) password_len=p+1;
 end
 reg active; reg [7:0] index;wire serial_busy;reg [7:0] ch,last;
 wire launch=active&&!serial_busy;
 assign busy=active||serial_busy;
 uart_tx #(.CLK_HZ(CLK_HZ),.BAUD(BAUD)) u_tx(.clk(clk),.reset_n(reset_n),.data_in(ch),.data_start(launch),.tx(tx),.busy(serial_busy));
 function [7:0] hx;input [3:0] n;begin hx=(n<10)?8'd48+{4'd0,n}:8'd55+{4'd0,n};end endfunction
 function [7:0] dec;input [3:0] n;begin dec=(n<10)?8'd48+{4'd0,n}:8'h45;end endfunction
 reg [2:0] high_digit; integer k;
 always @* begin high_digit=0;for(k=0;k<8;k=k+1)if(bcd[k*4+:4]!=0 && bcd[k*4+:4]!=4'ha)high_digit=k;end
 wire negative=(bcd[31:28]==4'ha);
 wire [7:0] decimal_start=negative?8'd11:8'd10;
 wire [7:0] decimal_end=decimal_start+{5'd0,high_digit};
 wire [2:0] digit_sel=high_digit-(index-decimal_start);
 always @* begin ch=8'h20;last=0;case(kind)
  3'd0:begin last=8'd69;case(index)
   8'd0:ch=8'h0d;
   8'd1:ch=8'h0a;
   8'd2:ch=8'h57;
   8'd3:ch=8'h4f;
   8'd4:ch=8'h52;
   8'd5:ch=8'h44;
   8'd6:ch=8'h3d;
   8'd7:ch=hx(word[28+:4]);
   8'd8:ch=hx(word[24+:4]);
   8'd9:ch=hx(word[20+:4]);
   8'd10:ch=hx(word[16+:4]);
   8'd11:ch=hx(word[12+:4]);
   8'd12:ch=hx(word[8+:4]);
   8'd13:ch=hx(word[4+:4]);
   8'd14:ch=hx(word[0+:4]);
   8'd15:ch=8'h20;
   8'd16:ch=8'h50;
   8'd17:ch=8'h43;
   8'd18:ch=8'h3d;
   8'd19:ch=hx(pc_before[28+:4]);
   8'd20:ch=hx(pc_before[24+:4]);
   8'd21:ch=hx(pc_before[20+:4]);
   8'd22:ch=hx(pc_before[16+:4]);
   8'd23:ch=hx(pc_before[12+:4]);
   8'd24:ch=hx(pc_before[8+:4]);
   8'd25:ch=hx(pc_before[4+:4]);
   8'd26:ch=hx(pc_before[0+:4]);
   8'd27:ch=8'h20;
   8'd28:ch=8'h4e;
   8'd29:ch=8'h45;
   8'd30:ch=8'h58;
   8'd31:ch=8'h54;
   8'd32:ch=8'h3d;
   8'd33:ch=hx(pc_after[28+:4]);
   8'd34:ch=hx(pc_after[24+:4]);
   8'd35:ch=hx(pc_after[20+:4]);
   8'd36:ch=hx(pc_after[16+:4]);
   8'd37:ch=hx(pc_after[12+:4]);
   8'd38:ch=hx(pc_after[8+:4]);
   8'd39:ch=hx(pc_after[4+:4]);
   8'd40:ch=hx(pc_after[0+:4]);
   8'd41:ch=8'h20;
   8'd42:ch=8'h57;
   8'd43:ch=8'h42;
   8'd44:ch=8'h3d;
   8'd45:ch=hx(wb[28+:4]);
   8'd46:ch=hx(wb[24+:4]);
   8'd47:ch=hx(wb[20+:4]);
   8'd48:ch=hx(wb[16+:4]);
   8'd49:ch=hx(wb[12+:4]);
   8'd50:ch=hx(wb[8+:4]);
   8'd51:ch=hx(wb[4+:4]);
   8'd52:ch=hx(wb[0+:4]);
   8'd53:ch=8'h20;
   8'd54:ch=8'h56;
   8'd55:ch=8'h41;
   8'd56:ch=8'h4c;
   8'd57:ch=8'h55;
   8'd58:ch=8'h45;
   8'd59:ch=8'h3d;
   8'd60:ch=hx(value[28+:4]);
   8'd61:ch=hx(value[24+:4]);
   8'd62:ch=hx(value[20+:4]);
   8'd63:ch=hx(value[16+:4]);
   8'd64:ch=hx(value[12+:4]);
   8'd65:ch=hx(value[8+:4]);
   8'd66:ch=hx(value[4+:4]);
   8'd67:ch=hx(value[0+:4]);
   8'd68:ch=8'h0d;
   8'd69:ch=8'h0a;
   default:ch=8'h20;endcase end
  3'd1:begin last=decimal_end+2;case(index)
   0:ch=8'h0d;1:ch=8'h0a;2:ch="R";3:ch="e";4:ch="s";5:ch="u";6:ch="l";7:ch="t";8:ch=":";9:ch=" ";
   default:begin if(index==10 && negative)ch="-";else if(index<=decimal_end)ch=dec(bcd[digit_sel*4+:4]);else if(index==decimal_end+1)ch=8'h0d;else ch=8'h0a;end
  endcase end
  3'd2:begin last=8'd36;case(index)
   8'd0:ch=8'h0d;
   8'd1:ch=8'h0a;
   8'd2:ch=8'h45;
   8'd3:ch=8'h52;
   8'd4:ch=8'h52;
   8'd5:ch=8'h4f;
   8'd6:ch=8'h52;
   8'd7:ch=8'h3a;
   8'd8:ch=8'h20;
   8'd9:ch=8'h49;
   8'd10:ch=8'h4e;
   8'd11:ch=8'h56;
   8'd12:ch=8'h41;
   8'd13:ch=8'h4c;
   8'd14:ch=8'h49;
   8'd15:ch=8'h44;
   8'd16:ch=8'h20;
   8'd17:ch=8'h43;
   8'd18:ch=8'h4f;
   8'd19:ch=8'h4d;
   8'd20:ch=8'h4d;
   8'd21:ch=8'h41;
   8'd22:ch=8'h4e;
   8'd23:ch=8'h44;
   8'd24:ch=8'h20;
   8'd25:ch=8'h4f;
   8'd26:ch=8'h52;
   8'd27:ch=8'h20;
   8'd28:ch=8'h4f;
   8'd29:ch=8'h50;
   8'd30:ch=8'h45;
   8'd31:ch=8'h52;
   8'd32:ch=8'h41;
   8'd33:ch=8'h4e;
   8'd34:ch=8'h44;
   8'd35:ch=8'h0d;
   8'd36:ch=8'h0a;
   default:ch=8'h20;endcase end
  3'd3:begin last=8'd190;ch=help_text[(190-index)*8+:8];end
  3'd4:begin last=8'd16;case(index)
   8'd0:ch=8'h0d;
   8'd1:ch=8'h0a;
   8'd2:ch=8'h53;
   8'd3:ch=8'h74;
   8'd4:ch=8'h61;
   8'd5:ch=8'h74;
   8'd6:ch=8'h75;
   8'd7:ch=8'h73;
   8'd8:ch=8'h3a;
   8'd9:ch=8'h20;
   8'd10:ch=8'h52;
   8'd11:ch=8'h45;
   8'd12:ch=8'h41;
   8'd13:ch=8'h44;
   8'd14:ch=8'h59;
   8'd15:ch=8'h0d;
   8'd16:ch=8'h0a;
   default:ch=8'h20;endcase end
  3'd5:begin last=8'd18;case(index)
   8'd0:ch=8'h0d;
   8'd1:ch=8'h0a;
   8'd2:ch=8'h44;
   8'd3:ch=8'h69;
   8'd4:ch=8'h73;
   8'd5:ch=8'h70;
   8'd6:ch=8'h6c;
   8'd7:ch=8'h61;
   8'd8:ch=8'h79;
   8'd9:ch=8'h20;
   8'd10:ch=8'h63;
   8'd11:ch=8'h6c;
   8'd12:ch=8'h65;
   8'd13:ch=8'h61;
   8'd14:ch=8'h72;
   8'd15:ch=8'h65;
   8'd16:ch=8'h64;
   8'd17:ch=8'h0d;
   8'd18:ch=8'h0a;
   default:ch=8'h20;endcase end
  3'd6:begin last=8'd56;case(index)
   8'd0:ch=8'h0d;
   8'd1:ch=8'h0a;
   8'd2:ch=8'h46;
   8'd3:ch=8'h41;
   8'd4:ch=8'h55;
   8'd5:ch=8'h4c;
   8'd6:ch=8'h54;
   8'd7:ch=8'h20;
   8'd8:ch=8'h57;
   8'd9:ch=8'h4f;
   8'd10:ch=8'h52;
   8'd11:ch=8'h44;
   8'd12:ch=8'h3d;
   8'd13:ch=hx(word[28+:4]);
   8'd14:ch=hx(word[24+:4]);
   8'd15:ch=hx(word[20+:4]);
   8'd16:ch=hx(word[16+:4]);
   8'd17:ch=hx(word[12+:4]);
   8'd18:ch=hx(word[8+:4]);
   8'd19:ch=hx(word[4+:4]);
   8'd20:ch=hx(word[0+:4]);
   8'd21:ch=8'h20;
   8'd22:ch=8'h50;
   8'd23:ch=8'h43;
   8'd24:ch=8'h3d;
   8'd25:ch=hx(pc_before[28+:4]);
   8'd26:ch=hx(pc_before[24+:4]);
   8'd27:ch=hx(pc_before[20+:4]);
   8'd28:ch=hx(pc_before[16+:4]);
   8'd29:ch=hx(pc_before[12+:4]);
   8'd30:ch=hx(pc_before[8+:4]);
   8'd31:ch=hx(pc_before[4+:4]);
   8'd32:ch=hx(pc_before[0+:4]);
   8'd33:ch=8'h20;
   8'd34:ch=8'h4e;
   8'd35:ch=8'h45;
   8'd36:ch=8'h58;
   8'd37:ch=8'h54;
   8'd38:ch=8'h3d;
   8'd39:ch=hx(pc_after[28+:4]);
   8'd40:ch=hx(pc_after[24+:4]);
   8'd41:ch=hx(pc_after[20+:4]);
   8'd42:ch=hx(pc_after[16+:4]);
   8'd43:ch=hx(pc_after[12+:4]);
   8'd44:ch=hx(pc_after[8+:4]);
   8'd45:ch=hx(pc_after[4+:4]);
   8'd46:ch=hx(pc_after[0+:4]);
   8'd47:ch=8'h20;
   8'd48:ch=8'h46;
   8'd49:ch=8'h4c;
   8'd50:ch=8'h41;
   8'd51:ch=8'h47;
   8'd52:ch=8'h53;
   8'd53:ch=8'h3d;
   8'd54:ch=hx({1'b0,flags});
   8'd55:ch=8'h0d;
   8'd56:ch=8'h0a;
   default:ch=8'h20;endcase end
  3'd7:begin
   if(word==34)begin
    last=8'd12+{4'd0,password_len};
    case(index)
     0:ch=13;1:ch=10;2:ch="P";3:ch="A";4:ch="S";5:ch="S";
     6:ch="W";7:ch="O";8:ch="R";9:ch="D";10:ch="=";
     default:begin
      if(index<8'd11+{4'd0,password_len})ch=password_data[(index-11)*8+:8];
      else if(index==8'd11+{4'd0,password_len})ch=13;
      else ch=10;
     end
    endcase
   end else if(word==35)begin
    last=9;
    case(index)
     0:ch=13;1:ch=10;2:ch="E";3:ch="R";4:ch="A";5:ch="S";6:ch="E";7:ch="D";8:ch=13;9:ch=10;
     default:ch=32;
    endcase
   end else begin
    last=26;
    case(index)
     0:ch=13;1:ch=10;2:ch="C";3:ch="I";4:ch="P";5:ch="H";6:ch="E";7:ch="R";8:ch="=";
     25:ch=13;26:ch=10;
     default:begin
      if(index<17)ch=hx(value[(16-index)*4+:4]);
      else ch=hx(wb[(24-index)*4+:4]);
     end
    endcase
   end
  end
 default:begin ch=8'h0a;last=0;end endcase end
 always @(posedge clk or negedge reset_n)begin
  if(!reset_n)begin active<=0;index<=0;end
  else if(start&&!busy)begin active<=1;index<=0;end
  else if(launch)begin if(index==last)active<=0;else index<=index+1'b1;end
 end
endmodule
