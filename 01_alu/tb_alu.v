`timescale 1ns/1ps
module tb_alu;
    parameter WIDTH = 8;

    reg clk, rst_n;
    reg [2:0] op;
    reg [WIDTH-1:0] a, b;
    wire [WIDTH-1:0] y;
    wire zero;

    integer errors = 0;
    localparam ADD=3'd0, SUB=3'd1, AND_=3'd2, OR_=3'd3,
               XOR_=3'd4, SLT=3'd5, SLL=3'd6, SRL=3'd7;

    alu #(.WIDTH(WIDTH)) u_alu (
        .clk(clk), .rst_n(rst_n), .op(op),
        .a(a), .b(b), .y(y), .zero(zero)
    );

    always #5 clk = ~clk;

    // 自检测任务：施加激励 + 比对期望值
    task check;
        input [2:0] op_i;
        input [WIDTH-1:0] a_i, b_i, exp;
        begin
            op = op_i; a = a_i; b = b_i;
            @(posedge clk);
            #1;
            if (y !== exp) begin
                $display("FAIL op=%0d a=%h b=%h: got %h, expect %h", op_i, a_i, b_i, y, exp);
                errors = errors + 1;
            end else
                $display("PASS op=%0d a=%h b=%h -> %h", op_i, a_i, b_i, y);
        end
    endtask

    initial begin
        $dumpfile("dump.vcd");
        $dumpvars;

        clk = 0; rst_n = 0; op = 0; a = 0; b = 0;
        repeat(2) @(posedge clk);
        rst_n = 1;
        @(posedge clk);

        check(ADD,  8'd10, 8'd3,  8'd13);
        check(SUB,  8'd10, 8'd3,  8'd7);
        check(AND_, 8'hF0, 8'h3C, 8'h30);
        check(OR_,  8'hF0, 8'h0F, 8'hFF);
        check(XOR_, 8'hFF, 8'h0F, 8'hF0);
        check(SLT,  8'd8,  8'd9,  8'd1);
        check(SLT,  8'hFF, 8'h01, 8'd1);
        check(SLT,  8'h01, 8'hFF, 8'd0);
        check(SLL,  8'd1,  8'd1,  8'd2);
        check(SRL,  8'd1,  8'd8,  8'd4);

        if (errors == 0) $display("==== ALL TESTS PASSED ====");
        else $display("==== %0d TEST(S) FAILED ====", errors);
        $finish;
    end
endmodule
