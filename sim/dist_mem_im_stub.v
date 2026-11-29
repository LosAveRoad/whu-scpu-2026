`timescale 1ns / 1ps

// Behavioral ROM stub for iverilog. Do not add this file to the Vivado project.
// Default image: coe/test_2026.coe
// -DTEST_ALL:    coe/Test_all.coe  (full 276-word image, depth 512)
// -DTEST_BEQ:    coe/test_beq.coe  (Test_all block 0, already at address 0)
// -DTEST_JAL:    coe/test_jal.coe  (Test_all block 6 relocated to address 0)
// -DTEST_JALR:   coe/test_jalr.coe (Test_all block 7 relocated to address 0)
module dist_mem_im(
    input  [8:0]  a,
    output [31:0] spo
);
    reg [31:0] mem [0:511];
    integer i;
`ifdef TEST_ALL
    integer fd;
    integer idx;
    integer r;
    reg [8*80-1:0] line;
    reg [31:0] word;
`endif

    initial begin
        for (i = 0; i < 512; i = i + 1)
            mem[i] = 32'b0;

`ifdef TEST_ALL
        fd = $fopen("coe/Test_all.coe", "r");
        if (fd == 0) begin
            $display("ERROR: failed to open coe/Test_all.coe");
            $fatal(1);
        end
        // Skip header line 1 (memory_initialization_radix=16;)
        r = $fgets(line, fd);
        // Line 2 starts with memory_initialization_vector=000000B3
        r = $fscanf(fd, "memory_initialization_vector=%h\n", word);
        idx = 0;
        if (r == 1) begin
            mem[idx] = word;
            idx = idx + 1;
        end
        while (!$feof(fd) && idx < 512) begin
            r = $fscanf(fd, "%h", word);
            if (r == 1) begin
                mem[idx] = word;
                idx = idx + 1;
            end else begin
                r = $fgets(line, fd);
            end
        end
        $fclose(fd);
`elsif TEST_JAL
        mem[ 0] = 32'h000000b3; mem[ 1] = 32'h00108093; mem[ 2] = 32'h00000133; mem[ 3] = 32'h00710113;
        mem[ 4] = 32'h000001b3; mem[ 5] = 32'h00318193; mem[ 6] = 32'h10102023; mem[ 7] = 32'h102020a3;
        mem[ 8] = 32'h10302123; mem[ 9] = 32'h10002203; mem[10] = 32'h10102283; mem[11] = 32'h10202303;
        mem[12] = 32'h000003b3; mem[13] = 32'h010000ef; mem[14] = 32'h00000533; mem[15] = 32'h29a50513;
        mem[16] = 32'hff638393; mem[17] = 32'h00138393; mem[18] = 32'h00000433; mem[19] = 32'h00840413;
        mem[20] = 32'h000004b3; mem[21] = 32'h00948493; mem[22] = 32'hfedff0ef; mem[23] = 32'h000f8fb3;
        mem[24] = 32'h001f8f93; mem[25] = 32'h00000013; mem[26] = 32'h00000013; mem[27] = 32'h00000013;
        mem[28] = 32'h00000013; mem[29] = 32'h00000013; mem[30] = 32'h00000013; mem[31] = 32'h000000b3;
`elsif TEST_JALR
        mem[ 0] = 32'h000000b3; mem[ 1] = 32'h00108093; mem[ 2] = 32'h00000133; mem[ 3] = 32'h00810113;
        mem[ 4] = 32'h000001b3; mem[ 5] = 32'h00318193; mem[ 6] = 32'h10102023; mem[ 7] = 32'h102020a3;
        mem[ 8] = 32'h10302123; mem[ 9] = 32'h10002203; mem[10] = 32'h10102283; mem[11] = 32'h10202303;
        mem[12] = 32'h000003b3; mem[13] = 32'h044000e7; mem[14] = 32'h00000533; mem[15] = 32'h29a50513;
        mem[16] = 32'hff638393; mem[17] = 32'h00138393; mem[18] = 32'h00000433; mem[19] = 32'h00840413;
        mem[20] = 32'h000004b3; mem[21] = 32'h00948493; mem[22] = 32'h044000e7; mem[23] = 32'h000f8fb3;
        mem[24] = 32'h001f8f93; mem[25] = 32'h00000013; mem[26] = 32'h00000013; mem[27] = 32'h00000013;
        mem[28] = 32'h00000013; mem[29] = 32'h00000013; mem[30] = 32'h00000013; mem[31] = 32'h00000013;
`elsif TEST_BEQ
        mem[ 0] = 32'h000000b3; mem[ 1] = 32'h00108093; mem[ 2] = 32'h00000133; mem[ 3] = 32'h00110113;
        mem[ 4] = 32'h000001b3; mem[ 5] = 32'h00318193; mem[ 6] = 32'h10102023; mem[ 7] = 32'h102020a3;
        mem[ 8] = 32'h10302123; mem[ 9] = 32'h10002203; mem[10] = 32'h10102283; mem[11] = 32'h10202303;
        mem[12] = 32'h000003b3; mem[13] = 32'h00000863; mem[14] = 32'h00000533; mem[15] = 32'h29a50513;
        mem[16] = 32'hff638393; mem[17] = 32'h00138393; mem[18] = 32'h00000433; mem[19] = 32'h00840413;
        mem[20] = 32'h000004b3; mem[21] = 32'h00948493; mem[22] = 32'hfa8484e3; mem[23] = 32'hfe7384e3;
        mem[24] = 32'h000f8fb3; mem[25] = 32'h001f8f93; mem[26] = 32'h00000013; mem[27] = 32'h00000013;
        mem[28] = 32'h00000013; mem[29] = 32'h00000013; mem[30] = 32'h00000013; mem[31] = 32'h00000013;
`else
        mem[ 0] = 32'h000000b3; // add  x1, x0, x0
        mem[ 1] = 32'h00108093; // addi x1, x1, 1
        mem[ 2] = 32'h00000133; // add  x2, x0, x0
        mem[ 3] = 32'h00210113; // addi x2, x2, 2
        mem[ 4] = 32'h000001b3; // add  x3, x0, x0
        mem[ 5] = 32'h00318193; // addi x3, x3, 3
        mem[ 6] = 32'h001020a3; // sw   x1, 1(x0)
        mem[ 7] = 32'h00202123; // sw   x2, 2(x0)
        mem[ 8] = 32'h003021a3; // sw   x3, 3(x0)
        mem[ 9] = 32'h00102203; // lw   x4, 1(x0) -> 0x00030201
        mem[10] = 32'h00202283; // lw   x5, 2(x0) -> 0x00000302
        mem[11] = 32'h00302303; // lw   x6, 3(x0) -> 0x00000003
`endif
    end

    assign spo = mem[a];
endmodule
