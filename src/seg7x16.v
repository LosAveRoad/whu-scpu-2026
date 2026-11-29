`timescale 1ns / 1ps

// 精简版 NEXYS4 8 位七段数码管控制器
module seg7x16(
    input             clk,
    input             reset,
    input             disp_mode,
    input      [63:0] i_data,
    output reg [7:0]  o_seg,
    output reg [7:0]  o_sel
);
    // 18 位计数器：cnt[17:15] 每 2^15 拍加 1，作为当前扫描位（0~7 循环）
    // 所有逻辑都在 clk 同一时钟域内，不使用派生时钟
    reg [17:0] cnt;

    always @(posedge clk or posedge reset) begin
        if (reset) cnt <= 18'b0;
        else       cnt <= cnt + 1'b1;
    end

    wire [2:0] seg7_addr = cnt[17:15];

    always @(*) begin
        o_sel = ~(8'b0000_0001 << seg7_addr);
    end

    reg [3:0] seg_data_r;
    always @(*) begin
        case (seg7_addr)
            3'd0: seg_data_r = i_data[3:0];
            3'd1: seg_data_r = i_data[7:4];
            3'd2: seg_data_r = i_data[11:8];
            3'd3: seg_data_r = i_data[15:12];
            3'd4: seg_data_r = i_data[19:16];
            3'd5: seg_data_r = i_data[23:20];
            3'd6: seg_data_r = i_data[27:24];
            3'd7: seg_data_r = i_data[31:28];
            default: seg_data_r = 4'h0;
        endcase
    end

    // 低电平有效的七段编码（gfedcba + dp）
    always @(*) begin
        if (disp_mode) begin
            o_seg = 8'hFF;
        end else begin
            case (seg_data_r)
                4'h0: o_seg = 8'hC0;
                4'h1: o_seg = 8'hF9;
                4'h2: o_seg = 8'hA4;
                4'h3: o_seg = 8'hB0;
                4'h4: o_seg = 8'h99;
                4'h5: o_seg = 8'h92;
                4'h6: o_seg = 8'h82;
                4'h7: o_seg = 8'hF8;
                4'h8: o_seg = 8'h80;
                4'h9: o_seg = 8'h90;
                4'hA: o_seg = 8'h88;
                4'hB: o_seg = 8'h83;
                4'hC: o_seg = 8'hC6;
                4'hD: o_seg = 8'hA1;
                4'hE: o_seg = 8'h86;
                4'hF: o_seg = 8'h8E;
                default: o_seg = 8'hFF;
            endcase
        end
    end
endmodule
