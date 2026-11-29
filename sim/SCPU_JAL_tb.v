`timescale 1ns / 1ps

// Task 3: jal from coe/test_jal.coe (block relocated to address 0).
module SCPU_JAL_tb;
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

    task fail;
        input [255:0] msg;
        begin
            $display("FAIL cyc=%0d PC=%h x1=%h x7=%h x10=%h : %s",
                     cyc, uut.PC, uut.U_RF.rf[1], uut.U_RF.rf[7], uut.U_RF.rf[10], msg);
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

        // Prefix is sequential: after cycle k (1..13) PC == k*4, sitting on the jal.
        for (cyc = 1; cyc <= 13; cyc = cyc + 1) begin
            @(posedge clk);
            #1;
            if (uut.PC !== (cyc * 32'd4))
                fail("sequential PC");
        end
        if (uut.PC !== 32'h0000_0034) fail("not on first jal");

        // jal x1, +16: 0x34 -> 0x44, link x1 = 0x38. Skip addi x10, 666.
        @(posedge clk);
        #1;
        cyc = 14;
        if (uut.PC !== 32'h0000_0044) fail("jal +16 target");
        if (uut.U_RF.rf[1] !== 32'h0000_0038) fail("jal +16 link");
        if (uut.U_RF.rf[10] !== 32'h0) fail("skipped addi x10, 666 wrote x10");
        if (uut.U_RF.rf[7] !== 32'h0) fail("x7 changed before target addi");

        @(posedge clk);
        #1;
        cyc = 15;
        if (uut.PC !== 32'h0000_0048) fail("pc after target addi");
        if (uut.U_RF.rf[7] !== 32'h1) fail("x7 after first loop entry");

        // Run until the backward jal retires: cycles 16..20 land on 0x4c,50,54,58, then 0x44.
        repeat (4) @(posedge clk);
        #1;
        cyc = 19;
        if (uut.PC !== 32'h0000_0058) fail("not on jal -20");
        if (uut.U_RF.rf[8] !== 32'h8) fail("x8");
        if (uut.U_RF.rf[9] !== 32'h9) fail("x9");

        @(posedge clk);
        #1;
        cyc = 20;
        if (uut.PC !== 32'h0000_0044) fail("jal -20 target");
        if (uut.U_RF.rf[1] !== 32'h0000_005c) fail("jal -20 link");
        if (uut.U_RF.rf[10] !== 32'h0) fail("x10 nonzero after loop");

        @(posedge clk);
        #1;
        cyc = 21;
        if (uut.PC !== 32'h0000_0048) fail("loop did not continue");
        if (uut.U_RF.rf[7] !== 32'h2) fail("x7 did not increment on second pass");
        if (uut.U_RF.rf[2] !== 32'h7) fail("x2");
        if (uut.U_RF.rf[3] !== 32'h3) fail("x3");
        if (uut.prog_end !== 1'b0) fail("program halted inside jal loop");

        if (errors == 0) begin
            $display("PASS jal: 0x34->0x44 x1=00000038; 0x58->0x44 x1=0000005C; x7=2 x8=8 x9=9 x10=0");
        end else begin
            $display("FAILED jal with %0d errors.", errors);
            $fatal(1);
        end
        $finish;
    end
endmodule
