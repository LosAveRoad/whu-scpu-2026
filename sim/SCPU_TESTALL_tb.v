`timescale 1ns / 1ps

// Full coe/Test_all.coe verification:
//   - SW[9]=0, SW[8]=0: Block 0 (beq) at PC=0x000
//   - SW[9]=1: jump directly to Block 6 (jal) at PC=0x300
//   - SW[8]=1: jump directly to Block 7 (jalr) at PC=0x37C
//   - SW[10]=1: display current PC on disp_data
module SCPU_TESTALL_tb;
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

    initial force uut.Clk_CPU = clk;

    initial clk = 1'b0;
    always #20 clk = ~clk;

    integer errors;
    integer cyc;

    task fail;
        input [255:0] msg;
        begin
            $display("FAIL cyc=%0d PC=%h disp=%h x1=%h x2=%h x7=%h x10=%h : %s",
                     cyc, uut.PC, uut.disp_data, uut.U_RF.rf[1], uut.U_RF.rf[2],
                     uut.U_RF.rf[7], uut.U_RF.rf[10], msg);
            errors = errors + 1;
        end
    endtask

    initial begin
        errors = 0;
        // SW[10]=1: display PC
        sw_i   = 16'b0000_0100_0000_0000;
        rstn   = 1'b1;
        #5;
        rstn = 1'b0;
        #20;
        rstn = 1'b1;

        // ------------------------------------------------------------------
        // Phase 1: Block 0 (beq) starting at 0x000
        // ------------------------------------------------------------------
        for (cyc = 1; cyc <= 13; cyc = cyc + 1) begin
            @(posedge clk); #1;
            if (uut.PC !== (cyc * 32'd4)) fail("block0 seq PC");
            if (uut.disp_data !== uut.PC) fail("SW[10] disp_data != PC");
        end
        // 0x34 beq x0, x0, +16 -> 0x44
        @(posedge clk); #1; cyc = 14;
        if (uut.PC !== 32'h0000_0044) fail("block0 beq +16");
        if (uut.disp_data !== 32'h0000_0044) fail("SW[10] disp_data after beq");

        // ------------------------------------------------------------------
        // Phase 2: Flip SW[9]=1 -> jump directly to Block 6 (jal) at 0x300
        // ------------------------------------------------------------------
        sw_i = 16'b0000_0110_0000_0000; // SW[10]=1 (PC), SW[9]=1 (jump jal)
        @(posedge clk); #1; cyc = 20;
        if (uut.PC !== 32'h0000_0300) fail("SW[9] did not jump to 0x300");
        if (uut.disp_data !== 32'h0000_0300) fail("SW[10] disp_data != 0x300");

        // Run 13 prefix instructions to reach 0x334 (jal x1, +16)
        repeat (13) @(posedge clk); #1; cyc = 33;
        if (uut.PC !== 32'h0000_0334) fail("jal block did not reach 0x334");
        if (uut.U_RF.rf[2] !== 32'h7) fail("jal block x2 != 7");

        // Execute 0x334: jal x1, +16 -> 0x344, x1 = 0x338
        @(posedge clk); #1; cyc = 34;
        if (uut.PC !== 32'h0000_0344) fail("jal +16 target != 0x344");
        if (uut.U_RF.rf[1] !== 32'h0000_0338) fail("jal +16 link != 0x338");
        if (uut.U_RF.rf[10] !== 32'h0) fail("jal skipped x10 modified");

        // Run 5 instructions (0x344..0x354) to reach 0x358 (jal x1, -20)
        repeat (5) @(posedge clk); #1; cyc = 39;
        if (uut.PC !== 32'h0000_0358) fail("jal block did not reach 0x358");
        if (uut.U_RF.rf[7] !== 32'h1) fail("jal block x7 != 1");

        // Execute 0x358: jal x1, -20 -> 0x344, x1 = 0x35C
        @(posedge clk); #1; cyc = 40;
        if (uut.PC !== 32'h0000_0344) fail("jal -20 target != 0x344");
        if (uut.U_RF.rf[1] !== 32'h0000_035c) fail("jal -20 link != 0x35C");

        @(posedge clk); #1; cyc = 41;
        if (uut.U_RF.rf[7] !== 32'h2) fail("jal loop x7 != 2");

        // ------------------------------------------------------------------
        // Phase 3: Flip SW[8]=1 -> jump directly to Block 7 (jalr) at 0x37C
        // ------------------------------------------------------------------
        sw_i = 16'b0000_0101_0000_0000; // SW[10]=1 (PC), SW[8]=1 (jump jalr)
        @(posedge clk); #1; cyc = 50;
        if (uut.PC !== 32'h0000_037c) fail("SW[8] did not jump to 0x37C");
        if (uut.disp_data !== 32'h0000_037c) fail("SW[10] disp_data != 0x37C");

        // Run 13 prefix instructions to reach 0x3B0 (jalr x1, 960(x0))
        repeat (13) @(posedge clk); #1; cyc = 63;
        if (uut.PC !== 32'h0000_03b0) fail("jalr block did not reach 0x3B0");
        if (uut.U_RF.rf[2] !== 32'h8) fail("jalr block x2 != 8");

        // Execute 0x3B0: jalr x1, 0x3C0(x0) -> 0x3C0, x1 = 0x3B4
        @(posedge clk); #1; cyc = 64;
        if (uut.PC !== 32'h0000_03c0) fail("jalr forward target != 0x3C0");
        if (uut.U_RF.rf[1] !== 32'h0000_03b4) fail("jalr forward link != 0x3B4");
        if (uut.U_RF.rf[10] !== 32'h0) fail("jalr skipped x10 modified");

        // Run 5 instructions (0x3C0..0x3D0) to reach 0x3D4 (jalr x1, 960(x0))
        repeat (5) @(posedge clk); #1; cyc = 69;
        if (uut.PC !== 32'h0000_03d4) fail("jalr block did not reach 0x3D4");
        if (uut.U_RF.rf[7] !== 32'h1) fail("jalr block x7 != 1");

        // Execute 0x3D4: jalr x1, 0x3C0(x0) -> 0x3C0, x1 = 0x3D8
        @(posedge clk); #1; cyc = 70;
        if (uut.PC !== 32'h0000_03c0) fail("jalr loop target != 0x3C0");
        if (uut.U_RF.rf[1] !== 32'h0000_03d8) fail("jalr loop link != 0x3D8");

        @(posedge clk); #1; cyc = 71;
        if (uut.U_RF.rf[7] !== 32'h2) fail("jalr loop x7 != 2");

        if (errors == 0) begin
            $display("PASS Test_all: beq(0x000) -> SW[9] jal(0x300: 334->344 x1=338, 358->344 x1=35C) -> SW[8] jalr(0x37C: 3B0->3C0 x1=3B4, 3D4->3C0 x1=3D8)");
        end else begin
            $display("FAILED Test_all with %0d errors.", errors);
            $fatal(1);
        end
        $finish;
    end
endmodule
