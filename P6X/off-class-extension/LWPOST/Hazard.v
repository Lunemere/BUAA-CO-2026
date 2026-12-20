`timescale 1ns / 1ps
`include "Defines.vh"

// Only register numbers and timing are handled here; no specific instruction names appear.
module Hazard(
    input [4:0] E_RegAddr2, M_RegAddr2, W_RegAddr2,
    input [4:0] D_A1, D_A2,
    input [1:0] D_TuseRs, D_TuseRt,
    input [4:0] E_A1, E_A2, E_RegAddr, // E_A1 indicate the addr of rd1
    input [1:0] E_Tnew,
    input E_Late,                    // E destination not known yet: may be any register set in E_LateMask
    input [31:0] E_LateMask,
    input [4:0] M_A1, M_A2, M_RegAddr,
    input [1:0] M_Tnew,
    input M_Late,
    input [31:0] M_LateMask,
    input [4:0] W_RegAddr,
    output Stall,
    output [2:0] D_FwdRs, D_FwdRt,
    output [2:0] E_FwdRs, E_FwdRt,
    output [2:0] M_FwdRs, M_FwdRt
);
    function NeedStall;
        input [4:0] source;
        input [1:0] use_time;
        input [4:0] e_addr, m_addr, e_addr2;
        input [1:0] e_time, m_time;
        input e_late, m_late;
        input [31:0] e_mask, m_mask;
        reg e_maybe, m_maybe;
        begin
            // A late writer (destination still unknown) might write any register in its mask.
            // Its RegAddr input is 0, so forwarding never selects it; it only adds stalls here.
            e_maybe = e_late && e_mask[source];
            m_maybe = m_late && m_mask[source];
            if (source == 0 || use_time == `USE_NONE)
                NeedStall = 1'b0;
            // Only look at the most recent known writer, avoiding unnecessary stalls caused by older instructions.
            else if (source == e_addr)
                NeedStall = use_time < e_time;
            else if (source == e_addr2)
                NeedStall = use_time < 2'd1;
            // An E late writer may or may not write source, so the older M writer still counts.
            else
                NeedStall = (e_maybe && use_time < e_time) ||
                            ((source == m_addr || m_maybe) && use_time < m_time);
        end
    endfunction

    function [2:0] Forward;
        input [4:0] source, e_addr, m_addr, w_addr;
        input [4:0] e_addr2, m_addr2, w_addr2;
        input [1:0] e_time, m_time;
        begin
            Forward = `FWD_ORIGINAL;
            if (source != 0) begin
                // When the newer value is not ready yet, the older value with the same number must not be selected.
                if (source == e_addr)
                    Forward = (e_time == 0) ? `FWD_E : `FWD_ORIGINAL;
                else if (source == e_addr2)
                    Forward = `FWD_ORIGINAL; // E result 2 is not latched yet.
                else if (source == m_addr)
                    Forward = (m_time == 0) ? `FWD_M : `FWD_ORIGINAL;
                else if (source == m_addr2)
                    Forward = `FWD_M2;
                else if (source == w_addr)
                    Forward = `FWD_W;
                else if (source == w_addr2)
                    Forward = `FWD_W2;
            end
        end
    endfunction

    assign Stall = NeedStall(D_A1, D_TuseRs, E_RegAddr, M_RegAddr, E_RegAddr2, E_Tnew, M_Tnew,
                             E_Late, M_Late, E_LateMask, M_LateMask) |
                   NeedStall(D_A2, D_TuseRt, E_RegAddr, M_RegAddr, E_RegAddr2, E_Tnew, M_Tnew,
                             E_Late, M_Late, E_LateMask, M_LateMask); // judge when the rs or rt will be used
    assign D_FwdRs = Forward(D_A1, E_RegAddr, M_RegAddr, W_RegAddr, E_RegAddr2, M_RegAddr2, W_RegAddr2, E_Tnew, M_Tnew);
    assign D_FwdRt = Forward(D_A2, E_RegAddr, M_RegAddr, W_RegAddr, E_RegAddr2, M_RegAddr2, W_RegAddr2, E_Tnew, M_Tnew);
    assign E_FwdRs = Forward(E_A1, 5'd0, M_RegAddr, W_RegAddr, 5'd0, M_RegAddr2, W_RegAddr2, 2'd0, M_Tnew);
    assign E_FwdRt = Forward(E_A2, 5'd0, M_RegAddr, W_RegAddr, 5'd0, M_RegAddr2, W_RegAddr2, 2'd0, M_Tnew);
    assign M_FwdRs = Forward(M_A1, 5'd0, 5'd0, W_RegAddr, 5'd0, 5'd0, W_RegAddr2, 2'd0, 2'd0);
    assign M_FwdRt = Forward(M_A2, 5'd0, 5'd0, W_RegAddr, 5'd0, 5'd0, W_RegAddr2, 2'd0, 2'd0);
endmodule
