`timescale 1ns / 1ps

module RF(
    input         clk,
    input         rst,
    input         RFWr,
    input  [15:0] sw_i,
    input  [4:0]  A1,
    input  [4:0]  A2,
    input  [4:0]  A3,
    input  [31:0] WD,
    input  [4:0]  debug_addr,
    output [31:0] RD1,
    output [31:0] RD2,
    output [31:0] debug_data
);
    reg [31:0] rf [31:0];
    integer i;

    // 组合逻辑读；x0 硬连线为 0
    assign RD1        = (A1 != 5'b0) ? rf[A1] : 32'b0;
    assign RD2        = (A2 != 5'b0) ? rf[A2] : 32'b0;
    assign debug_data = (debug_addr != 5'b0) ? rf[debug_addr] : 32'b0;

    // 在 clk 上升沿同步写入（复位在顶层处理；此处 rst=1 时复位）
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            for (i = 0; i < 32; i = i + 1) begin
                rf[i] <= 32'b0;
            end
        end else if (RFWr && (!sw_i[1]) && (A3 != 5'b0)) begin
            rf[A3] <= WD;
        end
    end
endmodule
