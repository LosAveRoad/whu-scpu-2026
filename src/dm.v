`timescale 1ns / 1ps

module dm(
    input             clk,
    input             DMWr,
    input      [5:0]  addr,
    input      [31:0] din,
    input      [2:0]  DMType,
    input      [3:0]  debug_addr,
    output reg [31:0] dout,
    output     [7:0]  debug_data
);
    reg [7:0] dmem [127:0];
    integer i;

    assign debug_data = dmem[{2'b00, debug_addr}];

    initial begin
        for (i = 0; i < 128; i = i + 1) begin
            dmem[i] = 8'b0;
        end
    end

    // 同步写入（小端序）
    always @(posedge clk) begin
        if (DMWr) begin
            case (DMType)
                3'b000: begin // sw（存字）
                    dmem[addr]     <= din[7:0];
                    dmem[addr + 1] <= din[15:8];
                    dmem[addr + 2] <= din[23:16];
                    dmem[addr + 3] <= din[31:24];
                end
                3'b001: begin // sh（存半字）
                    dmem[addr]     <= din[7:0];
                    dmem[addr + 1] <= din[15:8];
                end
                3'b011: begin // sb（存字节）
                    dmem[addr]     <= din[7:0];
                end
                default: ;
            endcase
        end
    end

    // 组合逻辑读（小端序）
    always @(*) begin
        case (DMType)
            3'b000: dout = {dmem[addr + 3], dmem[addr + 2], dmem[addr + 1], dmem[addr]};     // lw（取字）
            3'b001: dout = {{16{dmem[addr + 1][7]}}, dmem[addr + 1], dmem[addr]};            // lh（取半字，符号扩展）
            3'b010: dout = {16'b0, dmem[addr + 1], dmem[addr]};                              // lhu（取半字，无符号扩展）
            3'b011: dout = {{24{dmem[addr][7]}}, dmem[addr]};                                // lb（取字节，符号扩展）
            3'b100: dout = {24'b0, dmem[addr]};                                              // lbu（取字节，无符号扩展）
            default: dout = 32'b0;
        endcase
    end
endmodule
