`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    01:06:53 11/11/2026 
// Design Name: 
// Module Name:    ExcUnit 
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
module ExcUnit(
    input AdELIM,
    input AdELDM,
    input AdESDM,
    input AdELALU,
    input AdESALU,
    input Overflow,
    input Syscall,
    input RI,
    input [5:0] type,
    input IsLoad,
    input IsStore,
    output reg [4:0] ExcCodeIn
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
        nop_type = 6'b010001,
		lhboc_type = 6'b010010;

    always @(*) begin
        if (AdELIM) begin
            ExcCodeIn = 5'h4;
        end
        else if (RI) begin
            ExcCodeIn = 5'ha;
        end
        else if (Syscall) begin
            ExcCodeIn = 5'h8;
        end
        else if ((IsLoad | type == lhboc_type) && (AdELDM | AdELALU)) begin
            ExcCodeIn = 5'h4;
        end
        else if (IsStore && (AdESDM | AdESALU)) begin
            ExcCodeIn = 5'h5;
        end
        else if (Overflow && (type == add_type | type == sub_type)) begin
            ExcCodeIn = 5'hc;
        end
        else begin
            ExcCodeIn = 5'h0;
        end
    end

endmodule
