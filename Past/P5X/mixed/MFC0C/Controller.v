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
	input [4:0] Rs,
	input [15:0] imm16,
	input Req,			// indicate the error state
    output [2:0] NPC_Sel,
    output RFWr,
    output [5:0] type,
    output EXTOp,
    output ALUSrc,
    output RegDst,
    output Reg31,
    output Mem2Reg,
    output MemWr,
    output Addr2Reg,
	output CP0Wr,
	output EXLClr,
	output CP02Reg,
	output RI,
	output IsLoad,
	output IsStore,
	output Syscall,
	output CauseClr
    );
	
	parameter or_type = 6'b000001,
			beq_type = 6'b000010,
			lui_type = 6'b000011,
			sw_type = 6'b000100,
			lw_type = 6'b000101,
			sub_type = 6'b000110,
			add_type = 6'b000111,
			j_type = 6'b001001,
			and_type = 6'b001010,
			jal_type = 6'b001011,
			jr_type = 6'b001100,
			syscall_type = 6'b001101,
			mfc0_type = 6'b001110,
			mtc0_type = 6'b001111,
			eret_type = 6'b010000,
			nop_type = 6'b010001;
	
	wire ori = (OpCode == 6'h0d) ? 1'b1 : 1'b0;
	wire beq = (OpCode == 6'h04) ? 1'b1 : 1'b0;
	wire lui = (OpCode == 6'h0f) ? 1'b1 : 1'b0;
	wire sw  = (OpCode == 6'h2b) ? 1'b1 : 1'b0;
	wire lw  = (OpCode == 6'h23) ? 1'b1 : 1'b0;
	wire j   = (OpCode == 6'h02) ? 1'b1 : 1'b0;
	wire jal = (OpCode == 6'h03) ? 1'b1 : 1'b0;
	
	wire sub = (OpCode == 6'h0 && Funct == 6'h22) ? 1'b1 : 1'b0;
	wire add = (OpCode == 6'h0 && Funct == 6'h20) ? 1'b1 : 1'b0;
	wire and1 = (OpCode == 6'h0 && Funct == 6'h24) ? 1'b1 : 1'b0;	// to avoid the keyword
	wire jr = (OpCode == 6'h0 && Funct == 6'h08) ? 1'b1 : 1'b0;
	wire syscall = (OpCode == 6'h0 && Funct == 6'h0c);
	wire mfc0 = (OpCode == 6'h10 && Rs == 5'h0);
	wire mfc0c = (OpCode == 6'h1f && Rs == 5'h0 && imm16 == 16'h0);
	wire mtc0 = (OpCode == 6'h10 && Rs == 5'h4);
	wire eret = (OpCode == 6'h10 && Funct == 6'h18);
	wire nop = (OpCode == 6'h0 && Funct == 6'h0);
	
	
	assign NPC_Sel = (Req) ? 3'h5 :
					(eret) ? 3'h4 :
					(jr) ? 3'h3 :
					(j | jal) ? 3'h2 :
					(beq) ? 3'h1 : 3'h0;
	
	assign RFWr = (ori | lui | lw | sub | add | and1 | jal | mfc0 | mfc0c) ? 1'b1 : 1'b0;
	assign EXTOp = (sw | lw) ? 1'b1 : 1'b0;
	assign ALUSrc = (ori | lui | sw | lw) ? 1'b1 : 1'b0;
	assign RegDst = (jal | and1 | sub | add) ? 1'b1 : 1'b0;
	// Exception properties are decoded before Req masks any writes.
	assign IsLoad = lw;
	assign IsStore = sw;
	assign Reg31 = jal;
	assign MemWr = (sw) ? 1'b1 : 1'b0;
	assign Mem2Reg = (lw) ? 1'b1 : 1'b0;
	assign Addr2Reg = (jal) ? 1'b1 : 1'b0;
	assign CP0Wr = (mtc0) ? 1'b1 : 1'b0;
	assign EXLClr = (eret) ? 1'b1 : 1'b0;
	assign CP02Reg = (mfc0 | mfc0c) ? 1'b1 : 1'b0;
	assign RI = ~(ori | beq | lui | sw | lw | sub | add | j | and1 | jal | jr |
				syscall | mfc0 | mfc0c | mtc0 | eret | nop);
	assign Syscall = syscall;
	assign CauseClr = mfc0c;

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
					(syscall) ? syscall_type :
					(mfc0 | mfc0c) ? mfc0_type :
					(mtc0) ? mtc0_type :
					(eret) ? eret_type :
					(nop) ? nop_type : 6'b000000;


endmodule
