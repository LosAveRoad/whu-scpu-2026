`timescale 1ns / 1ps

module SCPU_TOP_tb;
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

    // 40 ns clock period (20 ns high, 20 ns low)
    initial clk = 1'b0;
    always #20 clk = ~clk;

    integer errors = 0;

    initial begin
        $dumpfile("scpu_sim.vcd");
        $dumpvars(0, SCPU_TOP_tb);

        sw_i = 16'h0000;
        rstn = 1'b1;
        #5;
        rstn = 1'b0;
        #20;
        rstn = 1'b1;

        // Run through 12 instructions + margin
        repeat (14) @(posedge clk);
        #1;

        if (uut.U_RF.rf[1] !== 32'h00000001) begin $display("FAIL x1=%h", uut.U_RF.rf[1]); errors = errors + 1; end
        if (uut.U_RF.rf[2] !== 32'h00000002) begin $display("FAIL x2=%h", uut.U_RF.rf[2]); errors = errors + 1; end
        if (uut.U_RF.rf[3] !== 32'h00000003) begin $display("FAIL x3=%h", uut.U_RF.rf[3]); errors = errors + 1; end
        if (uut.U_RF.rf[4] !== 32'h00030201) begin $display("FAIL x4=%h", uut.U_RF.rf[4]); errors = errors + 1; end
        if (uut.U_RF.rf[5] !== 32'h00000302) begin $display("FAIL x5=%h", uut.U_RF.rf[5]); errors = errors + 1; end
        if (uut.U_RF.rf[6] !== 32'h00000003) begin $display("FAIL x6=%h", uut.U_RF.rf[6]); errors = errors + 1; end
        if (uut.PC !== 32'h0000_002c || uut.prog_end !== 1'b1) begin
            $display("FAIL halt PC=%h prog_end=%b", uut.PC, uut.prog_end);
            errors = errors + 1;
        end

        // 1) Verify SW[13]=1 cycles RF x0..x31 + FFFFFFFF
        sw_i = 16'b0010_0000_0000_0000;
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000000) begin $display("FAIL SW13 x0=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000001) begin $display("FAIL SW13 x1=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000002) begin $display("FAIL SW13 x2=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000003) begin $display("FAIL SW13 x3=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00030201) begin $display("FAIL SW13 x4=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000302) begin $display("FAIL SW13 x5=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000003) begin $display("FAIL SW13 x6=%h", uut.disp_data); errors = errors + 1; end
        repeat (26) @(posedge clk); #1;
        if (uut.disp_data !== 32'hFFFF_FFFF) begin $display("FAIL SW13 end=%h", uut.disp_data); errors = errors + 1; end

        // 2) Verify SW[12]=1 cycles ALU A -> B -> C -> Zero -> FFFFFFFF (on halted lw x6, 3(x0))
        sw_i = 16'b0001_0000_0000_0000;
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000000) begin $display("FAIL SW12 A=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000003) begin $display("FAIL SW12 B=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000003) begin $display("FAIL SW12 C=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000000) begin $display("FAIL SW12 Zero=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'hFFFF_FFFF) begin $display("FAIL SW12 end=%h", uut.disp_data); errors = errors + 1; end

        // 3) Verify SW[11]=1 cycles DM[0..15] + FFFFFFFF
        sw_i = 16'b0000_1000_0000_0000;
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000000) begin $display("FAIL SW11 dm0=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000001) begin $display("FAIL SW11 dm1=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000002) begin $display("FAIL SW11 dm2=%h", uut.disp_data); errors = errors + 1; end
        @(posedge clk); #1; if (uut.disp_data !== 32'h00000003) begin $display("FAIL SW11 dm3=%h", uut.disp_data); errors = errors + 1; end
        repeat (13) @(posedge clk); #1;
        if (uut.disp_data !== 32'hFFFF_FFFF) begin $display("FAIL SW11 end=%h", uut.disp_data); errors = errors + 1; end

        if (errors == 0) begin
            $display("PASS: All 12 COE instructions + SW[13]/SW[12]/SW[11] cyclic displays verified!");
        end else begin
            $display("FAILED with %0d errors.", errors);
            $fatal(1);
        end
        $finish;
    end
endmodule
