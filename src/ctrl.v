`timescale 1ns / 1ps

module ctrl(
    input  [6:0] Op,
    input  [6:0] Funct7,
    input  [2:0] Funct3,
    output       RegWrite,
    output       MemWrite,
    output [2:0] EXTOp,
    output [4:0] ALUOp,
    output       ALUSrc,
    output [2:0] DMType,
    output [1:0] WDSel,
    output [1:0] NPCOp
);
    // R 型：add、sub
    wire rtype   = ~Op[6] &  Op[5] &  Op[4] & ~Op[3] & ~Op[2] & Op[1] & Op[0]; // 0110011
    wire i_add   = rtype & (Funct7 == 7'b0000000) & (Funct3 == 3'b000);
    wire i_sub   = rtype & (Funct7 == 7'b0100000) & (Funct3 == 3'b000);

    // I 型 Load 指令：lb、lh、lw、lbu、lhu
    wire itype_l = ~Op[6] & ~Op[5] & ~Op[4] & ~Op[3] & ~Op[2] & Op[1] & Op[0]; // 0000011
    wire i_lb    = itype_l & (Funct3 == 3'b000);
    wire i_lh    = itype_l & (Funct3 == 3'b001);
    wire i_lw    = itype_l & (Funct3 == 3'b010);
    wire i_lbu   = itype_l & (Funct3 == 3'b100);
    wire i_lhu   = itype_l & (Funct3 == 3'b101);

    // I 型算术指令：addi
    wire itype_r = ~Op[6] & ~Op[5] &  Op[4] & ~Op[3] & ~Op[2] & Op[1] & Op[0]; // 0010011
    wire i_addi  = itype_r & (Funct3 == 3'b000);

    // S 型 Store 指令：sb、sh、sw
    wire stype   = ~Op[6] &  Op[5] & ~Op[4] & ~Op[3] & ~Op[2] & Op[1] & Op[0]; // 0100011
    wire i_sb    = stype & (Funct3 == 3'b000);
    wire i_sh    = stype & (Funct3 == 3'b001);
    wire i_sw    = stype & (Funct3 == 3'b010);

    // B 型：beq。J/I 跳转：jal、jalr（任务 3，最高加分档）
    wire i_beq   = (Op == 7'b1100011) && (Funct3 == 3'b000);
    wire i_jal   = (Op == 7'b1101111);
    wire i_jalr  = (Op == 7'b1100111) && (Funct3 == 3'b000);

    // 控制信号
    assign RegWrite  = rtype | itype_r | itype_l | i_jal | i_jalr;
    assign MemWrite  = stype;
    assign ALUSrc    = itype_r | stype | itype_l | i_jalr; // 0: RD2，1: immout。jalr 复用 ALU 算 rs1+imm
    // WDSel：00 = ALU，01 = DM，10 = PC+4（jal / jalr 链接）
    assign WDSel     = (i_jal | i_jalr) ? 2'b10 : (itype_l ? 2'b01 : 2'b00);
    // NPCOp：00 = PC+4，01 = beq（Zero 为真时跳转），10 = jal，11 = jalr
    assign NPCOp     = i_jalr ? 2'b11 :
                       i_jal  ? 2'b10 :
                       i_beq  ? 2'b01 :
                       2'b00;

    // ALUOp：5'b00011 = ADD，5'b00100 = SUB（与 2026 第五讲手册保持一致）
    assign ALUOp[4]  = 1'b0;
    assign ALUOp[3]  = 1'b0;
    assign ALUOp[2]  = i_sub | i_beq;
    assign ALUOp[1]  = i_add | i_addi | stype | itype_l | i_jalr;
    assign ALUOp[0]  = i_add | i_addi | stype | itype_l | i_jalr;

    // EXTOp：001 = S，010 = I，011 = B，100 = J
    assign EXTOp     = i_jal ? 3'b100 :
                       i_beq ? 3'b011 :
                       stype ? 3'b001 :
                       (itype_l | itype_r | i_jalr) ? 3'b010 :
                       3'b000;

    // DMType：000=lw/sw，001=lh/sh，010=lhu，011=lb/sb，100=lbu
    assign DMType[2] = i_lbu;
    assign DMType[1] = i_lb | i_sb | i_lhu;
    assign DMType[0] = i_lh | i_sh | i_lb | i_sb;

    // 保留对 i_lw/i_sw 的引用，避免未使用信号的警告
    wire _unused_ok = &{1'b0, i_lw, i_sw};
endmodule
