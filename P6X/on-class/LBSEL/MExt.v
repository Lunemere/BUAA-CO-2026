`timescale 1ns / 1ps
`include "Defines.vh"

// M-stage hook for instructions whose write-back depends on memory data (see the add-instruction manual, section 10).
// The Controller branch must set DestWhen = DEST_M whenever this module changes the write-back,
// so nothing forwards the value before W, and LateMask to exactly the registers it might write.
module MExt(
    input [2:0] MOp,
    input [31:0] Instr,
    input [31:0] PC,
    input [31:0] Addr,          // M_Result: ALU result, usually the memory address
    input [31:0] MemData,       // word/half/byte already read by DM at Addr
    input [31:0] Rs,            // forwarded rs / rt values (Tuse must still be declared)
    input [31:0] Rt,
    output reg WriteOK,         // 0: cancel the register write
    output reg SetDest,         // 1: write register Dest instead of Controller RegAddr
    output reg [4:0] Dest,
    output reg SetData,         // 1: write Data instead of the normal ResultSel value
    output reg [31:0] Data,
    output reg StoreOK,         // 0: cancel this instruction's memory write
    output reg SetStore,        // 1: store StoreData instead of Rt
    output reg [31:0] StoreData
);
    wire [4:0] rs = Instr[25:21];
    wire [4:0] rt = Instr[20:16];
    wire [4:0] rd = Instr[15:11];
    wire [15:0] imm16 = Instr[15:0];
    reg [1:0] k;
    reg [7:0] b;

    always @(*) begin
        WriteOK = 1'b1;
        SetDest = 1'b0;
        Dest = 5'd0;
        SetData = 1'b0;
        Data = 32'd0;
        StoreOK = 1'b1;
        SetStore = 1'b0;
        StoreData = 32'd0;
        k = Rt[1:0];
        // CHECKLIST:
        //   * Dest needs SetDest = 1'b1; Data needs SetData = 1'b1; StoreData needs SetStore = 1'b1
        //   * Rs/Rt/MemData are UNSIGNED: write $signed(...) for >>>, <, >, <=, >=
        //   * Controller: any change to the register write-back -> DestWhen = DEST_M + exact LateMask
        //   * Controller: Rs/Rt used here -> Tuse = USE_M (or earlier); stores need MemWr = 1
        case (MOp)
            // `MOP_XXX: begin
            //     SetDest = 1'b1; Dest = ...;
            // end
            `MOP_LBSEL: begin
                b = MemData[8 * k +: 8];
                SetDest = 1'b1;
                SetData = 1'b1;
                Data = {{24{b[7]}}, b};
                if (b[7]) begin
                    Dest = rs;
                end
                else begin
                    Dest = rt;
                end
            end
            default: ;
        endcase
    end
endmodule
