// ============================================================
// uart_crc_top.v : 顶层
// 把 tx 接板上的 USB-UART 桥 RX; 把桥的 TX 接到本模块 rx
// 两个方向独立工作, 全双工
// ============================================================
module uart_crc_top #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD     = 115200
)(
    input  wire        clk,        // 50 MHz
    input  wire        rst_n,      // 低有效复位

    // 发送侧
    input  wire [31:0] payload,
    input  wire        start,
    input  wire        err_inject,
    output wire        tx,
    output wire        busy,

    // 接收侧
    input  wire        rx,
    output wire [31:0] rx_payload,
    output wire        frame_done,
    output wire        frame_ok
);

    uart_crc_tx #(.CLK_FREQ(CLK_FREQ), .BAUD(BAUD)) u_crc_tx (
        .clk        (clk),
        .rst_n      (rst_n),
        .payload    (payload),
        .start      (start),
        .err_inject (err_inject),
        .busy       (busy),
        .tx         (tx)
    );

    uart_crc_rx #(.CLK_FREQ(CLK_FREQ), .BAUD(BAUD)) u_crc_rx (
        .clk        (clk),
        .rst_n      (rst_n),
        .rx         (rx),
        .rx_payload (rx_payload),
        .frame_done (frame_done),
        .frame_ok   (frame_ok)
    );

endmodule
