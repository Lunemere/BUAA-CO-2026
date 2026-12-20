`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    19:06:28 11/03/2026 
// Design Name: 
// Module Name:    Controller 
// Project Name: 
// Target Devices: 
// Tool versions: 
// Description: 
//
// Dependencies: 
//
// Revision: 
// Revision 0.01 - File Created
// Additional Comments: 
//
//////////////////////////////////////////////////////////////////////////////////
module Controller(
    input [5:0] OpCode,
    input [5:0] Funct,
    output [2:0] NPC_Sel,
    output RFWr,
    output [3:0] type,
    output EXTOp,
    output ALUSrc,
    output RegDst,
    output Mem2Reg,
    output MemWr,
    output Addr2Reg
    );
	 
	 parameter or_type = 4'b0001,
			  beq_type = 4'b0010,
			  lui_type = 4'b0011,
			  sw_type = 4'b0100,
			  lw_type = 4'b0101,
			  sub_type = 4'b0110,
			  add_type = 4'b0111,
			  j_type = 4'b1001,
			  and_type = 4'b1010,
			  jal_type = 4'b1011,
			  jr_type = 4'b1100,
			  ofbal_type = 4'b1101;
	 
	 wire ori = (OpCode == 6'h0d) ? 1'b1 : 1'b0;
	 wire beq = (OpCode == 6'h04) ? 1'b1 : 1'b0;
	 wire lui = (OpCode == 6'h0f) ? 1'b1 : 1'b0;
	 wire sw  = (OpCode == 6'h2b) ? 1'b1 : 1'b0;
	 wire lw  = (OpCode == 6'h23) ? 1'b1 : 1'b0;
	 wire j   = (OpCode == 6'h02) ? 1'b1 : 1'b0;
	 wire jal = (OpCode == 6'h03) ? 1'b1 : 1'b0;
	 wire ofbal = (OpCode == 6'h1a) ? 1'b1 : 1'b0;
	 
	 wire sub = (OpCode == 6'h0 && Funct == 6'h22) ? 1'b1 : 1'b0;
	 wire add = (OpCode == 6'h0 && Funct == 6'h20) ? 1'b1 : 1'b0;
	 wire and1 = (OpCode == 6'h0 && Funct == 6'h24) ? 1'b1 : 1'b0;	// to avoid the keyword
	 wire jr = (OpCode == 6'h0 && Funct == 6'h08) ? 1'b1 : 1'b0;
	 
	 
	 assign NPC_Sel = (ofbal) ? 3'h4 :
							(jr) ? 3'h3 :
							(j | jal) ? 3'h2 :
							(beq) ? 3'h1 : 3'h0;
	 assign RFWr = (ori | lui | lw | sub | add | and1 | jal | ofbal) ? 1'b1 : 1'b0;
	 assign EXTOp = (sw | lw) ? 1'b1 : 1'b0;
	 assign ALUSrc = (ori | lui | sw | lw) ? 1'b1 : 1'b0;
	 assign RegDst = (jal | and1 | sub | add | ofbal) ? 1'b1 : 1'b0;
	 assign MemWr = (sw) ? 1'b1 : 1'b0;
	 assign Mem2Reg = (lw) ? 1'b1 : 1'b0;
	 assign Addr2Reg = (jal | ofbal) ? 1'b1 : 1'b0;
	 assign type = (ori) ? or_type :
						(beq) ? beq_type :
						(lui) ? lui_type :
						(sw) ? sw_type :
						(lw) ? lw_type :
						(sub) ? sub_type :
						(add) ? add_type :
						(j) ? j_type :
						(and1) ? and_type :
						(jal) ? jal_type :
						(jr) ? jr_type : 
						(ofbal) ? ofbal_type : 4'b0;


endmodule
