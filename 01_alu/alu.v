// 可综合 ALU：组合逻辑算结果，时序逻辑存结果
module alu #(parameter WIDTH = 8) (
    input  wire             clk,
    input  wire             rst_n,   // 低有效异步复位
    input  wire [2:0]       op,
    input  wire [WIDTH-1:0] a,
    input  wire [WIDTH-1:0] b,
    output reg  [WIDTH-1:0] y,
    output reg              zero
);
    localparam ADD=3'd0, SUB=3'd1, AND_=3'd2, OR_=3'd3,
               XOR_=3'd4, SLT=3'd5, SLL=3'd6, SRL=3'd7;

    reg [WIDTH-1:0] y_next;

    // 组合逻辑：算什么，用阻塞赋值 =
    always @(*) begin
        case (op)
            ADD:  y_next = a + b;
            SUB:  y_next = a - b;
            AND_: y_next = a & b;
            OR_:  y_next = a | b;
            XOR_: y_next = a ^ b;
            SLT:  y_next = ($signed(a) < $signed(b))
                           ? {{WIDTH-1{1'b0}}, 1'b1}
                           : {WIDTH{1'b0}};
            SLL:  y_next = b << a[2:0];
            SRL:  y_next = b >> a[2:0];
            default: y_next = {WIDTH{1'b0}};
        endcase
    end

    // 时序逻辑：什么时候存，用非阻塞赋值 <=
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            y    <= {WIDTH{1'b0}};
            zero <= 1'b0;
        end else begin
            y    <= y_next;
            zero <= (y_next == {WIDTH{1'b0}});    // 零标志：结果为 0 时拉高，等价于 ~|y_next
        end
    end
endmodule
