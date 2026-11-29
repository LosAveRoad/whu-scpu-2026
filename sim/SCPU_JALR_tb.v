`timescale 1ns / 1ps

// Task 3: jalr from coe/test_jalr.coe (Test_all block 7 relocated to address 0)
// plus corner-case verification (rs1 != x0, LSB clearing, negative imm, rd == rs1, rd == x0).
module SCPU_JALR_tb;
    reg         clk;
    reg         rstn;
    reg  [15:0] sw_i;
    wire [7:0]  disp_an_o;
    wire [7:0]  disp_seg_o;

    SCPU_TOP uut(
        .clk        (clk),
        .rstn       (rstn),
        .sw_i       (sw_i),
        .disp_an_o  (disp_an_o),
        .disp_seg_o (disp_seg_o)
    );

    // 仿真时让 CPU 直接使用 clk，每个周期执行一条指令（不走分频）
    initial force uut.Clk_CPU = clk;

    initial clk = 1'b0;
    always #20 clk = ~clk;

    integer errors;
    integer cyc;
    integer k;

    task fail;
        input [255:0] msg;
        begin
            $display("FAIL cyc=%0d PC=%h x1=%h x6=%h x7=%h x10=%h : %s",
                     cyc, uut.PC, uut.U_RF.rf[1], uut.U_RF.rf[6], uut.U_RF.rf[7], uut.U_RF.rf[10], msg);
            errors = errors + 1;
        end
    endtask

    initial begin
        errors = 0;
        sw_i   = 16'h0000;
        rstn   = 1'b1;
        #5;
        rstn = 1'b0;
        #20;
        rstn = 1'b1;

        // ------------------------------------------------------------------
        // Phase 1: coe/test_jalr.coe (Test_all block 7 relocated to PC = 0)
        // ------------------------------------------------------------------
        for (cyc = 1; cyc <= 13; cyc = cyc + 1) begin
            @(posedge clk);
            #1;
            if (uut.PC !== (cyc * 32'd4))
                fail("sequential PC");
        end
        if (uut.PC !== 32'h0000_0034) fail("not on first jalr");

        // jalr x1, 0x44(x0): 0x34 -> 0x44, link x1 = 0x38. Skip addi x10, 666.
        @(posedge clk);
        #1;
        cyc = 14;
        if (uut.PC !== 32'h0000_0044) fail("jalr forward target");
        if (uut.U_RF.rf[1] !== 32'h0000_0038) fail("jalr forward link");
        if (uut.U_RF.rf[10] !== 32'h0) fail("skipped addi x10, 666 wrote x10");
        if (uut.U_RF.rf[7] !== 32'h0) fail("x7 changed before target addi");

        @(posedge clk);
        #1;
        cyc = 15;
        if (uut.PC !== 32'h0000_0048) fail("pc after target addi");
        if (uut.U_RF.rf[7] !== 32'h1) fail("x7 after first loop entry");

        // Run until the second jalr at 0x58: cycles 16..19 land on 0x4c, 0x50, 0x54, 0x58.
        repeat (4) @(posedge clk);
        #1;
        cyc = 19;
        if (uut.PC !== 32'h0000_0058) fail("not on second jalr");
        if (uut.U_RF.rf[8] !== 32'h8) fail("x8");
        if (uut.U_RF.rf[9] !== 32'h9) fail("x9");

        // jalr x1, 0x44(x0): 0x58 -> 0x44, link x1 = 0x5C.
        @(posedge clk);
        #1;
        cyc = 20;
        if (uut.PC !== 32'h0000_0044) fail("jalr loop target");
        if (uut.U_RF.rf[1] !== 32'h0000_005c) fail("jalr loop link");
        if (uut.U_RF.rf[10] !== 32'h0) fail("x10 nonzero after loop");

        @(posedge clk);
        #1;
        cyc = 21;
        if (uut.PC !== 32'h0000_0048) fail("loop did not continue");
        if (uut.U_RF.rf[7] !== 32'h2) fail("x7 did not increment on second pass");
        if (uut.U_RF.rf[2] !== 32'h8) fail("x2");
        if (uut.U_RF.rf[3] !== 32'h3) fail("x3");
        if (uut.prog_end !== 1'b0) fail("program halted inside jalr loop");

        // ------------------------------------------------------------------
        // Phase 2: RISC-V jalr corner cases
        //   - rs1 != x0 + odd target LSB clearing: (0x10 + 5) & ~1 = 0x14
        //   - rd == rs1 + negative imm: jalr x6, -4(x6) -> PC=0x0C, x6=0x1C
        //   - rd == x0 (ret): jalr x0, 0(x6) -> PC=0x1C, x0 stays 0
        // ------------------------------------------------------------------
        for (k = 0; k < 64; k = k + 1)
            uut.U_IM.mem[k] = 32'h0;

        uut.U_IM.mem[0] = 32'h01000293; // 0x00: addi x5, x0, 0x10
        uut.U_IM.mem[1] = 32'h005280e7; // 0x04: jalr x1, 5(x5)    -> PC=0x14, x1=0x08
        uut.U_IM.mem[2] = 32'h06300513; // 0x08: addi x10, x0, 99  (skipped)
        uut.U_IM.mem[3] = 32'h00100593; // 0x0C: addi x11, x0, 1
        uut.U_IM.mem[4] = 32'h00030067; // 0x10: jalr x0, 0(x6)    -> PC=0x1C, x0=0
        uut.U_IM.mem[5] = 32'h01000313; // 0x14: addi x6, x0, 0x10
        uut.U_IM.mem[6] = 32'hffc30367; // 0x18: jalr x6, -4(x6)   -> PC=0x0C, x6=0x1C
        uut.U_IM.mem[7] = 32'h02a00613; // 0x1C: addi x12, x0, 42

        @(negedge clk);
        rstn = 1'b0;
        #10;
        rstn = 1'b1;

        // 0x00: addi x5, x0, 0x10
        @(posedge clk); #1; cyc = 101;
        if (uut.PC !== 32'h0000_0004 || uut.U_RF.rf[5] !== 32'h0000_0010)
            fail("phase2 setup x5");

        // 0x04: jalr x1, 5(x5) -> (0x10 + 5) & ~1 = 0x14, x1 = 0x08
        @(posedge clk); #1; cyc = 102;
        if (uut.PC !== 32'h0000_0014) fail("phase2 rs1+odd_imm LSB clear target");
        if (uut.U_RF.rf[1] !== 32'h0000_0008) fail("phase2 rs1+odd_imm link");

        // 0x14: addi x6, x0, 0x10
        @(posedge clk); #1; cyc = 103;
        if (uut.PC !== 32'h0000_0018 || uut.U_RF.rf[6] !== 32'h0000_0010)
            fail("phase2 setup x6");

        // 0x18: jalr x6, -4(x6) -> target uses old x6 (0x0C), x6 gets 0x1C
        @(posedge clk); #1; cyc = 104;
        if (uut.PC !== 32'h0000_000c) fail("phase2 rd==rs1 negative imm target");
        if (uut.U_RF.rf[6] !== 32'h0000_001c) fail("phase2 rd==rs1 link overwrite");

        // 0x0C: addi x11, x0, 1
        @(posedge clk); #1; cyc = 105;
        if (uut.PC !== 32'h0000_0010 || uut.U_RF.rf[11] !== 32'h1)
            fail("phase2 x11");

        // 0x10: jalr x0, 0(x6) -> PC=0x1C, x0 stays 0
        @(posedge clk); #1; cyc = 106;
        if (uut.PC !== 32'h0000_001c) fail("phase2 ret target");
        if (uut.U_RF.rf[0] !== 32'h0) fail("phase2 x0 modified");

        // 0x1C: addi x12, x0, 42
        @(posedge clk); #1; cyc = 107;
        if (uut.PC !== 32'h0000_0020 || uut.U_RF.rf[12] !== 32'd42)
            fail("phase2 x12");
        if (uut.U_RF.rf[10] !== 32'h0) fail("phase2 skipped x10 modified");

        if (errors == 0) begin
            $display("PASS jalr: block7 0x34->0x44(x1=38) 0x58->0x44(x1=5C); corner rs1+5->0x14 rd==rs1(-4)->0x0C(x6=1C) ret->0x1C(x12=42)");
        end else begin
            $display("FAILED jalr with %0d errors.", errors);
            $fatal(1);
        end
        $finish;
    end
endmodule
