`timescale 1ns / 1ps

// Task 2: beq from coe/test_beq.coe (Test_all block 0).
module SCPU_BEQ_tb;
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
            $display("FAIL cyc=%0d PC=%h x1=%h x7=%h x8=%h x9=%h x10=%h : %s",
                     cyc, uut.PC, uut.U_RF.rf[1], uut.U_RF.rf[7],
                     uut.U_RF.rf[8], uut.U_RF.rf[9], uut.U_RF.rf[10], msg);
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

        for (cyc = 1; cyc <= 13; cyc = cyc + 1) begin
            @(posedge clk);
            #1;
            if (uut.PC !== (cyc * 32'd4))
                fail("sequential PC");
        end
        if (uut.PC !== 32'h0000_0034) fail("not on forward beq");

        // beq x0, x0, +16 taken: 0x34 -> 0x44. addi x10, 666 is skipped.
        @(posedge clk);
        #1;
        cyc = 14;
        if (uut.PC !== 32'h0000_0044) fail("beq +16 target");
        if (uut.U_RF.rf[10] !== 32'h0) fail("skipped path wrote x10");
        if (uut.U_RF.rf[7] !== 32'h0) fail("x7 before target");
        if (uut.U_RF.rf[1] !== 32'h1) fail("x1");

        @(posedge clk);
        #1;
        cyc = 15;
        if (uut.PC !== 32'h0000_0048) fail("pc after addi x7");
        if (uut.U_RF.rf[7] !== 32'h1) fail("x7 first increment");

        repeat (4) @(posedge clk);
        #1;
        cyc = 19;
        if (uut.PC !== 32'h0000_0058) fail("not on beq x9, x8");
        if (uut.U_RF.rf[8] !== 32'h8) fail("x8");
        if (uut.U_RF.rf[9] !== 32'h9) fail("x9");

        // 9 != 8, fall through to 0x5C.
        @(posedge clk);
        #1;
        cyc = 20;
        if (uut.PC !== 32'h0000_005c) fail("beq x9,x8 should not be taken");

        // beq x7, x7, -24 taken: 0x5C -> 0x44.
        @(posedge clk);
        #1;
        cyc = 21;
        if (uut.PC !== 32'h0000_0044) fail("beq -24 target");
        if (uut.U_RF.rf[10] !== 32'h0) fail("x10");

        @(posedge clk);
        #1;
        cyc = 22;
        if (uut.PC !== 32'h0000_0048) fail("loop did not continue");
        if (uut.U_RF.rf[7] !== 32'h2) fail("x7 second increment");
        if (uut.U_RF.rf[2] !== 32'h1) fail("x2");
        if (uut.U_RF.rf[3] !== 32'h3) fail("x3");
        if (uut.prog_end !== 1'b0) fail("program halted inside beq loop");

        if (errors == 0) begin
            $display("PASS beq: 0x34->0x44 taken; 0x58 not taken -> 0x5C; 0x5C->0x44; x7=2 x8=8 x9=9 x10=0");
        end else begin
            $display("FAILED beq with %0d errors.", errors);
            $fatal(1);
        end
        $finish;
    end
endmodule
