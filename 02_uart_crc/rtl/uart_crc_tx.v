// ============================================================
// uart_crc_tx.v : 组帧发送器
// 帧格式 (共 7 字节, 字节内 LSB 先发):
//   [0]   帧头 0x55
//   [1]   payload[7:0]
//   [2]   payload[15:8]
//   [3]   payload[23:16]
//   [4]   payload[31:24]
//   [5]   CRC-8 (poly=0x07, init=0x00, 仅对 [1..4] 计算)
//   [6]   帧尾 0xAA
//
// err_inject=1: 发送的 CRC 字节翻转 bit2, 用于验证接收端检错能力
//
// FSM 关键: S_SEND -> S_ARM -> S_WAIT
//   S_ARM 等 tx_busy 真正拉高后才进入 S_WAIT 等它变低,
//   否则会把 "发送器还没启动" 误判为 "本字节已发完", 导致漏字节。
// ============================================================
module uart_crc_tx #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD     = 115200
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] payload,
    input  wire        start,          // 单周期脉冲
    input  wire        err_inject,
    output wire        busy,
    output wire        tx
);

    localparam HEAD_BYTE = 8'h55;
    localparam TAIL_BYTE = 8'hAA;
    localparam ERR_MASK  = 8'h04;

    // ---- CRC-8 逐字节函数 (收发两端必须一致) ----
    function [7:0] crc8_byte;
        input [7:0] crc;
        input [7:0] data;
        integer i;
        reg [7:0] c;
        begin
            c = crc ^ data;
            for (i = 0; i < 8; i = i + 1) begin
                if (c[7])
                    c = {c[6:0], 1'b0} ^ 8'h07;
                else
                    c = {c[6:0], 1'b0};
            end
            crc8_byte = c;
        end
    endfunction

    wire [7:0] crc_w = crc8_byte(
                           crc8_byte(
                               crc8_byte(
                                   crc8_byte(8'h00, payload[7:0]),
                                   payload[15:8]),
                               payload[23:16]),
                           payload[31:24]);

    // ---- 待发字节寄存器 (不用数组, Quartus 综合更干净) ----
    reg [7:0] b0, b1, b2, b3, b4, b5, b6;
    reg [2:0] idx;
    reg [7:0] tx_data;

    always @(*) begin
        case (idx)
            3'd0: tx_data = b0;
            3'd1: tx_data = b1;
            3'd2: tx_data = b2;
            3'd3: tx_data = b3;
            3'd4: tx_data = b4;
            3'd5: tx_data = b5;
            default: tx_data = b6;
        endcase
    end

    // ---- 底层 UART 发送器 ----
    reg        tx_start;
    wire       tx_busy;

    uart_tx #(.CLK_FREQ(CLK_FREQ), .BAUD(BAUD)) u_tx (
        .clk   (clk),
        .rst_n (rst_n),
        .data  (tx_data),
        .start (tx_start),
        .busy  (tx_busy),
        .tx    (tx)
    );

    // ---- 组帧状态机 ----
    localparam S_IDLE = 2'd0,
               S_SEND = 2'd1,
               S_ARM  = 2'd2,
               S_WAIT = 2'd3;

    reg [1:0] state;

    assign busy = (state != S_IDLE);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state    <= S_IDLE;
            idx      <= 3'd0;
            tx_start <= 1'b0;
            b0 <= 8'd0; b1 <= 8'd0; b2 <= 8'd0; b3 <= 8'd0;
            b4 <= 8'd0; b5 <= 8'd0; b6 <= 8'd0;
        end else begin
            case (state)
                S_IDLE: begin
                    tx_start <= 1'b0;
                    if (start) begin
                        b0 <= HEAD_BYTE;
                        b1 <= payload[7:0];
                        b2 <= payload[15:8];
                        b3 <= payload[23:16];
                        b4 <= payload[31:24];
                        b5 <= err_inject ? (crc_w ^ ERR_MASK) : crc_w;
                        b6 <= TAIL_BYTE;
                        idx   <= 3'd0;
                        state <= S_SEND;
                    end
                end

                S_SEND: begin
                    tx_start <= 1'b1;
                    state    <= S_ARM;
                end

                S_ARM: begin
                    if (tx_busy) begin      // 确认发送器已真正启动
                        tx_start <= 1'b0;
                        state    <= S_WAIT;
                    end
                end

                S_WAIT: begin
                    if (!tx_busy) begin
                        if (idx == 3'd6)
                            state <= S_IDLE;
                        else begin
                            idx   <= idx + 3'd1;
                            state <= S_SEND;
                        end
                    end
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
