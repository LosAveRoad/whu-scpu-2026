`timescale 1ns / 1ps

module SCPU_TOP(
    input         clk,
    input         rstn,
    input  [15:0] sw_i,
    output [7:0]  disp_an_o,
    output [7:0]  disp_seg_o
);
    wire rst = ~rstn;

    // 1. 时钟分频：SW[15]=1 -> 2^27 分频（慢速），SW[15]=0 -> 2^25 分频（快速）
    reg [31:0] clkdiv;
    always @(posedge clk or posedge rst) begin
        if (rst) clkdiv <= 32'b0;
        else     clkdiv <= clkdiv + 1'b1;
    end

    wire Clk_CPU = sw_i[15] ? clkdiv[27] : clkdiv[25];

    // 2. 字节编址的 PC。ROM 字地址为 PC[10:2]（深度 512，适配完整的 276 条 Test_all.coe）。
    reg [31:0] PC;
    reg        prog_end;
    reg        sw9_d;
    reg        sw8_d;

    // SW[9] 上升沿（或 SW[9]=1 复位后首拍）跳到 Test_all.coe 的 jal 入口 0x300
    // SW[8] 上升沿（或 SW[8]=1 复位后首拍）跳到 Test_all.coe 的 jalr 入口 0x37C
    wire jump_jal  = sw_i[9] && !sw9_d;
    wire jump_jalr = sw_i[8] && !sw8_d;
    wire sw_jump   = jump_jal || jump_jalr;

    wire [31:0] instr;
    dist_mem_im U_IM(
        .a   (PC[10:2]),
        .spo (instr)
    );

    // 指令字段
    wire [6:0]  Op     = instr[6:0];
    wire [6:0]  Funct7 = instr[31:25];
    wire [2:0]  Funct3 = instr[14:12];
    wire [4:0]  rs1    = instr[19:15];
    wire [4:0]  rs2    = instr[24:20];
    wire [4:0]  rd     = instr[11:7];
    wire [11:0] iimm   = instr[31:20];
    wire [11:0] simm   = {instr[31:25], instr[11:7]};
    wire [12:0] bimm   = {instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
    wire [20:0] jimm   = {instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};

    // 3. 控制单元
    wire       RegWrite, MemWrite, ALUSrc;
    wire [2:0] EXTOp, DMType;
    wire [4:0] ALUOp;
    wire [1:0] WDSel, NPCOp;

    ctrl U_CTRL(
        .Op       (Op),
        .Funct7   (Funct7),
        .Funct3   (Funct3),
        .RegWrite (RegWrite),
        .MemWrite (MemWrite),
        .EXTOp    (EXTOp),
        .ALUOp    (ALUOp),
        .ALUSrc   (ALUSrc),
        .DMType   (DMType),
        .WDSel    (WDSel),
        .NPCOp    (NPCOp)
    );

    // 4. 立即数扩展
    wire [31:0] immout;
    EXT U_EXT(
        .iimm   (iimm),
        .simm   (simm),
        .bimm   (bimm),
        .jimm   (jimm),
        .EXTOp  (EXTOp),
        .immout (immout)
    );

    // 5. 寄存器堆。prog_end 或开关切入口周期冻结写入。
    wire [31:0] RD1, RD2, WD, rf_dbg_data;
    wire        rf_wr = RegWrite && !prog_end && !sw_jump;
    reg  [5:0]  reg_addr;
    reg  [31:0] reg_data;

    RF U_RF(
        .clk        (Clk_CPU),
        .rst        (rst),
        .RFWr       (rf_wr),
        .sw_i       (sw_i),
        .A1         (rs1),
        .A2         (rs2),
        .A3         (rd),
        .WD         (WD),
        .debug_addr (reg_addr[4:0]),
        .RD1        (RD1),
        .RD2        (RD2),
        .debug_data (rf_dbg_data)
    );

    // 6. ALU 及 ALUSrc 多路选择器
    wire signed [31:0] B_in   = ALUSrc ? immout : RD2;
    wire signed [31:0] aluout;
    wire        [7:0]  Zero;

    alu U_alu(
        .A     (RD1),
        .B     (B_in),
        .ALUOp (ALUOp),
        .C     (aluout),
        .Zero  (Zero)
    );

    // 7. 数据存储器
    wire [31:0] dout;
    wire [7:0]  dm_dbg_data;
    reg  [4:0]  dmem_addr;
    reg  [31:0] dmem_data;

    dm U_DM(
        .clk        (Clk_CPU),
        .DMWr       (MemWrite && !sw_i[1] && !prog_end && !sw_jump),
        .addr       (aluout[5:0]),
        .din        (RD2),
        .DMType     (DMType),
        .debug_addr (dmem_addr[3:0]),
        .dout       (dout),
        .debug_data (dm_dbg_data)
    );

    // 8. 下一条 PC：顺序执行、beq 跳转、jal 或 jalr。空 ROM（instr==0）会回退一条指令并保持，
    //    从而任务 1 的镜像停留在 lw x6，
    //    而不是绕回 64 字的 ROM 并重新执行程序。
    wire [31:0] pc_plus4  = PC + 32'd4;
    wire [31:0] pc_target = PC + immout;
    wire [31:0] pc_jalr   = {aluout[31:1], 1'b0}; // jalr: (rs1 + imm) & ~1
    wire [31:0] NPC       = (NPCOp == 2'b11) ? pc_jalr :
                            (NPCOp == 2'b10) ? pc_target :
                            ((NPCOp == 2'b01) && Zero[0]) ? pc_target :
                            pc_plus4;

    always @(posedge Clk_CPU or posedge rst) begin
        if (rst) begin
            PC       <= 32'b0;
            prog_end <= 1'b0;
            sw9_d    <= 1'b0;
            sw8_d    <= 1'b0;
        end else if (!sw_i[1]) begin
            sw9_d <= sw_i[9];
            sw8_d <= sw_i[8];
            if (jump_jal) begin
                PC       <= 32'h0000_0300;
                prog_end <= 1'b0;
            end else if (jump_jalr) begin
                PC       <= 32'h0000_037C;
                prog_end <= 1'b0;
            end else if (!prog_end) begin
                if (instr == 32'b0) begin
                    prog_end <= 1'b1;
                    if (PC >= 32'd4)
                        PC <= PC - 32'd4;
                end else begin
                    PC <= NPC;
                end
            end
        end
    end

    // 9. 写回多路选择器：00 ALU，01 DM，10 PC+4
    assign WD = (WDSel == 2'b10) ? pc_plus4 :
                (WDSel == 2'b01) ? dout :
                aluout;

    // 10. 模块循环显示状态机（对齐 2026 手册：SW[13]=RF，SW[12]=ALU，SW[11]=DM）
    // 10.1 SW[13]=1：循环显示 RF 32 个寄存器（x0..x31），结尾显示 FFFFFFFF
    always @(posedge Clk_CPU or posedge rst) begin
        if (rst) begin
            reg_addr <= 6'd0;
            reg_data <= 32'h0;
        end else if (sw_i[13]) begin
            if (reg_addr == 6'd32) begin
                reg_data <= 32'hFFFF_FFFF;
                reg_addr <= 6'd0;
            end else begin
                reg_data <= rf_dbg_data;
                reg_addr <= reg_addr + 6'd1;
            end
        end else begin
            reg_addr <= 6'd0;
            reg_data <= 32'h0;
        end
    end

    // 10.2 SW[12]=1：循环显示 ALU 的 A -> B -> C -> Zero -> FFFFFFFF
    reg [2:0]  alu_addr;
    reg [31:0] alu_disp_data;
    always @(posedge Clk_CPU or posedge rst) begin
        if (rst) begin
            alu_addr      <= 3'd0;
            alu_disp_data <= 32'h0;
        end else if (sw_i[12]) begin
            case (alu_addr)
                3'd0:    alu_disp_data <= RD1;
                3'd1:    alu_disp_data <= B_in;
                3'd2:    alu_disp_data <= aluout;
                3'd3:    alu_disp_data <= {24'b0, Zero};
                default: alu_disp_data <= 32'hFFFF_FFFF;
            endcase
            alu_addr <= (alu_addr == 3'd4) ? 3'd0 : (alu_addr + 3'd1);
        end else begin
            alu_addr      <= 3'd0;
            alu_disp_data <= 32'h0;
        end
    end

    // 10.3 SW[11]=1：循环显示 DM 前 16 字节单元（dmem[0..15]），结尾显示 FFFFFFFF
    always @(posedge Clk_CPU or posedge rst) begin
        if (rst) begin
            dmem_addr <= 5'd0;
            dmem_data <= 32'h0;
        end else if (sw_i[11]) begin
            if (dmem_addr == 5'd16) begin
                dmem_data <= 32'hFFFF_FFFF;
                dmem_addr <= 5'd0;
            end else begin
                dmem_data <= {24'b0, dm_dbg_data};
                dmem_addr <= dmem_addr + 5'd1;
            end
        end else begin
            dmem_addr <= 5'd0;
            dmem_data <= 32'h0;
        end
    end

    // 11. 七段数码管显示多路选择器（SW[0]=0 时 SW[14]=ROM，SW[13]=RF，SW[12]=ALU，SW[11]=DM，SW[10]=PC）
    reg [31:0] disp_data;
    always @(*) begin
        if (sw_i[0] == 1'b0) begin
            if      (sw_i[14]) disp_data = instr;
            else if (sw_i[13]) disp_data = reg_data;
            else if (sw_i[12]) disp_data = alu_disp_data;
            else if (sw_i[11]) disp_data = dmem_data;
            else if (sw_i[10]) disp_data = PC;
            else               disp_data = instr;
        end else begin
            disp_data = 32'h0;
        end
    end

    seg7x16 u_seg7x16(
        .clk       (clk),
        .reset     (rst),
        .disp_mode (sw_i[0]),
        .i_data    ({32'b0, disp_data}),
        .o_seg     (disp_seg_o),
        .o_sel     (disp_an_o)
    );
endmodule
