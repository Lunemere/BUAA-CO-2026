`timescale 1ns / 1ps
`include "Defines.vh"

// Only register numbers and timing are handled here; no specific instruction names appear.
module Hazard(
    input [4:0] D_A1, D_A2,
    input [1:0] D_TuseRs, D_TuseRt,
    input [4:0] E_A1, E_A2, E_RegAddr, // E_A1 indicate the addr of rd1
    input [1:0] E_Tnew,
    input E_IsLBGET,
    input [4:0] M_A1, M_A2, M_RegAddr,
    input [1:0] M_Tnew,
    input M_IsLBGET,
    input [4:0] W_RegAddr,
    output Stall,
    output [1:0] D_FwdRs, D_FwdRt,
    output [1:0] E_FwdRs, E_FwdRt,
    output [1:0] M_FwdRs, M_FwdRt
);
    function NeedStall;
        input [4:0] source;
        input [1:0] use_time;
        input [4:0] e_addr, m_addr;
        input [1:0] e_time, m_time;
        begin
            // Only look at the most recent writer, avoiding unnecessary stalls caused by older instructions.
            if (source == 0 || use_time == `USE_NONE)
                NeedStall = 1'b0;
            else if (source == e_addr)
                NeedStall = use_time < e_time;
            else if (source == m_addr)
                NeedStall = use_time < m_time;
            else
                NeedStall = 1'b0;
        end
    endfunction

    function [1:0] Forward;
        input [4:0] source, e_addr, m_addr, w_addr;
        input [1:0] e_time, m_time;
        begin
            Forward = `FWD_ORIGINAL;
            if (source != 0) begin
                // When the newer value is not ready yet, the older value with the same number must not be selected.
                if (source == e_addr)
                    Forward = (e_time == 0) ? `FWD_E : `FWD_ORIGINAL;
                else if (source == m_addr)
                    Forward = (m_time == 0) ? `FWD_M : `FWD_ORIGINAL;
                else if (source == w_addr)
                    Forward = `FWD_W;
            end
        end
    endfunction

    wire LGBETStall1 = (((D_TuseRs != `USE_NONE) && ((D_A1 == (E_IsLBGET ? E_A1 : 5'd0) | D_A1 == (E_IsLBGET ? E_A2 : 5'd0)))) |
                        ((D_TuseRt != `USE_NONE) && ((D_A2 == (E_IsLBGET ? E_A1 : 5'd0) | D_A2 == (E_IsLBGET ? E_A2 : 5'd0))))) && E_IsLBGET;
    wire LGBETStall2 = (((D_TuseRs != `USE_NONE) && ((D_A1 == (M_IsLBGET ? M_A1 : 5'd0) | D_A1 == (M_IsLBGET ? M_A2 : 5'd0)))) |
                        ((D_TuseRt != `USE_NONE) && ((D_A2 == (M_IsLBGET ? M_A1 : 5'd0) | D_A2 == (M_IsLBGET ? M_A2 : 5'd0))))) && M_IsLBGET;

    wire LGBETStall = LGBETStall1 | LGBETStall2;

    assign Stall = NeedStall(D_A1, D_TuseRs, E_RegAddr, M_RegAddr, E_Tnew, M_Tnew) |
                   NeedStall(D_A2, D_TuseRt, E_RegAddr, M_RegAddr, E_Tnew, M_Tnew) | LGBETStall; // judge when the rs or rt will be used
    assign D_FwdRs = Forward(D_A1, E_RegAddr, M_RegAddr, W_RegAddr, E_Tnew, M_Tnew);
    assign D_FwdRt = Forward(D_A2, E_RegAddr, M_RegAddr, W_RegAddr, E_Tnew, M_Tnew);
    assign E_FwdRs = Forward(E_A1, 5'd0, M_RegAddr, W_RegAddr, 2'd0, M_Tnew);
    assign E_FwdRt = Forward(E_A2, 5'd0, M_RegAddr, W_RegAddr, 2'd0, M_Tnew);
    assign M_FwdRs = Forward(M_A1, 5'd0, 5'd0, W_RegAddr, 2'd0, 2'd0);
    assign M_FwdRt = Forward(M_A2, 5'd0, 5'd0, W_RegAddr, 2'd0, 2'd0);
endmodule
