`timescale 1ns/1ps

module tb_regfile;

    logic clk;
    logic we;
    logic [4:0] rs1_addr, rs2_addr, rd_addr;
    logic [31:0] rd_data;
    logic [31:0] rs1_data, rs2_data;

    regfile dut (
        .clk(clk),
        .we(we),
        .rs1_addr(rs1_addr),
        .rs2_addr(rs2_addr),
        .rd_addr(rd_addr),
        .rd_data(rd_data),
        .rs1_data(rs1_data),
        .rs2_data(rs2_data)
    );

    // 100 MHz clock
    initial clk = 0;
    always #5 clk = ~clk;

    task write_reg(input [4:0] a, input [31:0] d);
        begin
            we = 1;
            rd_addr = a;
            rd_data = d;
            @(posedge clk);
            #1;
            we = 0;
        end
    endtask

    initial begin
        // defaults
        we = 0;
        rs1_addr = 0;
        rs2_addr = 0;
        rd_addr  = 0;
        rd_data  = 0;

        // --- Test 1: write x5, read back on rs1 ---
        write_reg(5'd5, 32'hDEAD_BEEF);
        rs1_addr = 5'd5;
        #1;
        if (rs1_data !== 32'hDEAD_BEEF) $fatal("FAIL: x5 readback wrong: %h", rs1_data);

        // --- Test 2: write x6, read back on rs2 ---
        write_reg(5'd6, 32'h1234_5678);
        rs2_addr = 5'd6;
        #1;
        if (rs2_data !== 32'h1234_5678) $fatal("FAIL: x6 readback wrong: %h", rs2_data);

        // --- Test 3: x0 ignores writes ---
        write_reg(5'd0, 32'hFFFF_FFFF);
        rs1_addr = 5'd0;
        rs2_addr = 5'd0;
        #1;
        if (rs1_data !== 32'h0 || rs2_data !== 32'h0) $fatal("FAIL: x0 not hardwired to 0");

        // --- Test 4: read two regs at once ---
        rs1_addr = 5'd5;
        rs2_addr = 5'd6;
        #1;
        if (rs1_data !== 32'hDEAD_BEEF) $fatal("FAIL: rs1 two-read wrong");
        if (rs2_data !== 32'h1234_5678) $fatal("FAIL: rs2 two-read wrong");

        $display("PASS: regfile basic tests passed");
        $finish;
    end

endmodule

