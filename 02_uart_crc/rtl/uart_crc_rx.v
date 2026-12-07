// ============================================================
// uart_crc_rx.v : 解帧接收器
// 依次收 7 字节: 帧头 -> 4 字节负载 -> CRC -> 帧尾
//   * 帧头不是 0x55 的字节直接丢掉, 自动重新找帧头 (抗线路噪声)
//   * CRC 与本地重算值不符, 或帧尾不是 0xAA -> frame_ok=0
//   * 一帧结束一定产生 frame_done 脉冲, frame_ok 同时有效
// ============================================================
module uart_crc_rx #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD     = 115200
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        rx,
    output reg  [31:0] rx_payload,     // [7:0] = 第 1 个收到的数据字节
    output reg         frame_done,
    output reg         frame_ok
);

    localparam HEAD_BYTE = 8'h55;
    localparam TAIL_BYTE = 8'hAA;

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

    // ---- 底层 UART 接收器 ----
    wire       rx_done;
    wire [7:0] rx_data;

    uart_rx #(.CLK_FREQ(CLK_FREQ), .BAUD(BAUD)) u_rx (
        .clk     (clk),
        .rst_n   (rst_n),
        .rx      (rx),
        .rx_data (rx_data),
        .rx_done (rx_done)
    );

    // ---- 解帧状态机 ----
    localparam S_HEAD = 2'd0,
               S_DATA = 2'd1,
               S_CRC  = 2'd2,
               S_TAIL = 2'd3;

    reg [1:0] state;
    reg [1:0] cnt;
    reg [7:0] crc_local;
    reg [7:0] crc_recv;
    reg [7:0] r0, r1, r2, r3;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= S_HEAD;
            cnt        <= 2'd0;
            crc_local  <= 8'd0;
            crc_recv   <= 8'd0;
            r0 <= 8'd0; r1 <= 8'd0; r2 <= 8'd0; r3 <= 8'd0;
            rx_payload <= 32'd0;
            frame_done <= 1'b0;
            frame_ok   <= 1'b0;
        end else begin
            frame_done <= 1'b0;
            case (state)
                S_HEAD: begin
                    if (rx_done && rx_data == HEAD_BYTE) begin
                        cnt       <= 2'd0;
                        crc_local <= 8'd0;
                        state     <= S_DATA;
                    end
                end

                S_DATA: begin
                    if (rx_done) begin
                        case (cnt)
                            2'd0: r0 <= rx_data;
                            2'd1: r1 <= rx_data;
                            2'd2: r2 <= rx_data;
                            default: r3 <= rx_data;
                        endcase
                        crc_local <= crc8_byte(crc_local, rx_data);
                        if (cnt == 2'd3)
                            state <= S_CRC;
                        else
                            cnt <= cnt + 2'd1;
                    end
                end

                S_CRC: begin
                    if (rx_done) begin
                        crc_recv <= rx_data;
                        state    <= S_TAIL;
                    end
                end

                S_TAIL: begin
                    if (rx_done) begin
                        rx_payload <= {r3, r2, r1, r0};
                        frame_ok   <= (rx_data == TAIL_BYTE) &&
                                      (crc_recv == crc_local);
                        frame_done <= 1'b1;
                        state      <= S_HEAD;
                    end
                end

                default: state <= S_HEAD;
            endcase
        end
    end

endmodule
