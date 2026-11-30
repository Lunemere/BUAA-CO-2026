// ============================================================================
// INTERFACE CHEAT SHEET  (full version: the interface .md next to the P6X manual)
// ----------------------------------------------------------------------------
// Pick ONE route per instruction:
//   plain ALU/mem op, branch with 1 condition + 1 target -> Controller only
//                                     (+ a case in ALU.v / NPC.v)
//   branch with several outcomes (where/clear slot/write) -> DExt.v   (D)
//   destination chosen by the ALU result                  -> ALU SetDest (E)
//   write/dest/data/store chosen by memory data           -> MExt.v   (M)
//
// Controller outputs (default = nop):
//   A1/A2      rs/rt   source register NUMBERS; every "Rs"/"Rt" value below
//                      is the forwarded value of A1/A2
//   TuseRs/Rt  NONE    earliest use of A1/A2: USE_D/USE_E/USE_M/USE_NONE
//   ALUOp      ADD     ASel A_RS (op1: RS/SHAMT/PC/ZERO)
//   ALUSrc     0       op2: 0=Rt 1=imm      EXTOp 0: 0=zero 1=sign extend
//   RegAddr    0       destination, 0 = no write
//   ResultSel  ALU     EARLY (Tnew 0) / ALU (Tnew 1) / MEM (Tnew 2)
//   EarlyData  PC+8    value for RESULT_EARLY       Tnew: automatic, never set
//   MemWr 0, MemSize WORD, LoadUnsigned 0           (load = RESULT_MEM)
//   NPC_Sel SEQ, CmpOp EQ, SlotMode KEEP, LinkOnlyTaken 0   (plain branches)
//   DOp/MOp    NONE    which case of DExt.v / MExt.v
//   DestWhen   FIXED   FIXED / DEST_E (ALU decides) / DEST_M (MExt decides)
//   LateMask   all     bit i = register i may be written by a late destination.
//                      CYCLES ARE GRADED: list the exact set, e.g. 32'hffff0000,
//                      (32'd1 << rd) | (32'd1 << rt).  $0 bit is ignored.
//
// Hook outputs (defaults change nothing)       -> what Controller must set
//   DExt: Rs Rt SignImm PC4 PC8 BranchPC JumpPC F_PC available
//     Jump/NextPC        take NextPC            -> keep NPC_Sel/CmpOp/SlotMode
//     ClearSlot          kill delay slot (no Jump: continue at PC+8)
//     WriteOK=0          no register write
//     SetDest/Dest       write Dest instead of RegAddr
//     SetData/Data       write Data             -> ResultSel = RESULT_EARLY
//     reading Rs/Rt                             -> Tuse = USE_D
//   ALU:  WriteOK=0      no register write      -> ResultSel != EARLY
//         SetDest/Dest   choose destination     -> DEST_E + LateMask
//   MExt: MemData Addr Rs Rt Instr available (Rs/Rt need Tuse <= USE_M)
//     WriteOK/SetDest/SetData   change write-back -> DEST_M (+ LateMask)
//     StoreOK/SetStore/StoreData change DM write  -> MemWr = 1
//
// Priority: next PC = DExt.Jump ? DExt.NextPC : NPC;  clear slot = SlotMode || DExt.ClearSlot
//   dest: each stage may cancel (WriteOK=0) or replace (SetDest) the previous one
//   data: MExt.SetData > ResultSel (EARLY uses DExt.Data if SetData)
//   DM write: MemWr && MExt.StoreOK, data = SetStore ? StoreData : Rt
// New macros go before the final endif line, same width (5'd16, not 4'd16).
// ============================================================================

`ifndef P6X_DEFINES_VH
`define P6X_DEFINES_VH

// Operation names are kept separate from instruction names: several instructions can share one operation.
`define ALU_ADD  5'd0
`define ALU_SUB  5'd1
`define ALU_OR   5'd2
`define ALU_AND  5'd3
`define ALU_XOR  5'd4
`define ALU_NOR  5'd5
`define ALU_SLT  5'd6
`define ALU_SLTU 5'd7
`define ALU_SLL  5'd8
`define ALU_SRL  5'd9
`define ALU_SRA  5'd10

`define A_RS    3'd0
`define A_SHAMT 3'd1
`define A_PC    3'd2
`define A_ZERO  3'd3

`define RESULT_ALU   3'd0
`define RESULT_MEM   3'd1
`define RESULT_EARLY 3'd2

`define NPC_SEQ    3'd0
`define NPC_BRANCH 3'd1
`define NPC_IMM    3'd2
`define NPC_REG    3'd3

// Delay-slot policy for the instruction in D.
`define SLOT_KEEP            3'd0
`define SLOT_CLEAR_IF_FALSE  3'd1
`define SLOT_CLEAR_IF_TRUE   3'd2
`define SLOT_CLEAR_ALWAYS    3'd3

`define CMP_EQ     4'd0
`define CMP_NE     4'd1
`define CMP_LTZ    4'd2
`define CMP_LEZ    4'd3
`define CMP_GTZ    4'd4
`define CMP_GEZ    4'd5
`define CMP_ALWAYS 4'd6

`define MEM_WORD 3'd0
`define MEM_HALF 3'd1
`define MEM_BYTE 3'd2

// Tuse: counting from the D stage, how many more cycles until the operand must be used.
`define USE_D    2'd0
`define USE_E    2'd1
`define USE_M    2'd2
`define USE_NONE 2'd3

`define FWD_ORIGINAL 3'd0
`define FWD_W        3'd1
`define FWD_M        3'd2
`define FWD_E        3'd3

// When the real destination register is known (exam hooks; see the add-instruction manual, section 10).
// FIXED: RegAddr from Controller (DExt may still override it in D).
// E: ALU decides via SetDest/WriteOK.  M: MExt decides via SetDest/WriteOK/SetData.
// Until it is known, Hazard treats every register set in LateMask as possibly written.
`define DEST_FIXED 2'd0
`define DEST_E     2'd1
`define DEST_M     2'd2

// Stage hooks: one number per custom instruction, 0 means unused.
`define DOP_NONE 3'd0
`define MOP_NONE 3'd0

`define FWD_M2 3'd4
`define FWD_W2 3'd5
`endif
