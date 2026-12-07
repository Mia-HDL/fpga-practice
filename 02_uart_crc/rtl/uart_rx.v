// ============================================================
// uart_rx.v : UART 接收器 (8N1, LSB first)
// 目标工具: Intel Quartus (Verilog-2001)
//
// 特点:
//   1) 异步 rx 先两级同步, 防亚稳态
//   2) 起始位下降沿触发, 在 1/2 位处复查 (低) -> 滤毛刺
//   3) 每个数据位在 1/4、1/2、3/4 位处采样, 三取二判决
//      (与 TX 共用 BIT_CYC=434, 不引入 16x 整除的累积误差)
//   4) 停止位在 1/2 位处检查; 不是高则整帧丢弃
// ============================================================
module uart_rx #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD     = 115200
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       rx,
    output reg  [7:0] rx_data,
    output reg        rx_done        // 单周期脉冲
);

    localparam BIT_CYC = CLK_FREQ / BAUD;          // 434
    localparam SMP_1   = BIT_CYC / 4;              // 108
    localparam SMP_2   = BIT_CYC / 2;              // 217
    localparam SMP_3   = (BIT_CYC * 3) / 4;        // 325

    // ---- 两级同步 + 下降沿检测 ----
    reg [1:0] sync_ff;
    reg       rx_d;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sync_ff <= 2'b11;
            rx_d    <= 1'b1;
        end else begin
            sync_ff <= {sync_ff[0], rx};
            rx_d    <= sync_ff[1];
        end
    end
    wire rx_s      = sync_ff[1];
    wire fall_edge = rx_d & ~rx_s;

    localparam S_IDLE  = 2'd0,
               S_START = 2'd1,
               S_DATA  = 2'd2,
               S_STOP  = 2'd3;

    reg [1:0]  state;
    reg [15:0] cyc_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shreg;
    reg        s1, s2, s3;      // 一个位内的三次采样
    reg        start_ok;
    reg        stop_ok;

    wire bit_end = (cyc_cnt == BIT_CYC - 1);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state     <= S_IDLE;
            cyc_cnt   <= 16'd0;
            bit_idx   <= 3'd0;
            shreg     <= 8'd0;
            s1        <= 1'b0;
            s2        <= 1'b0;
            s3        <= 1'b0;
            start_ok  <= 1'b0;
            stop_ok   <= 1'b0;
            rx_data   <= 8'd0;
            rx_done   <= 1'b0;
        end else begin
            rx_done <= 1'b0;
            case (state)
                S_IDLE: begin
                    if (fall_edge) begin
                        cyc_cnt  <= 16'd0;
                        start_ok <= 1'b1;
                        stop_ok  <= 1'b0;   // 每帧重置停止位检查标志
                        state    <= S_START;
                    end
                end

                S_START: begin
                    // 位中点复查起始位必须仍为低
                    if (cyc_cnt == SMP_2 && rx_s == 1'b1)
                        start_ok <= 1'b0;
                    if (bit_end) begin
                        cyc_cnt <= 16'd0;
                        bit_idx <= 3'd0;
                        if (start_ok)
                            state <= S_DATA;
                        else
                            state <= S_IDLE;      // 毛刺, 放弃
                    end else
                        cyc_cnt <= cyc_cnt + 16'd1;
                end

                S_DATA: begin
                    if      (cyc_cnt == SMP_1) s1 <= rx_s;
                    else if (cyc_cnt == SMP_2) s2 <= rx_s;
                    else if (cyc_cnt == SMP_3) s3 <= rx_s;

                    if (bit_end) begin
                        // 三取二: 至少两票为高即判 1
                        shreg[bit_idx] <= (s1 & s2) | (s1 & s3) | (s2 & s3);
                        cyc_cnt <= 16'd0;
                        if (bit_idx == 3'd7)
                            state <= S_STOP;
                        else
                            bit_idx <= bit_idx + 3'd1;
                    end else
                        cyc_cnt <= cyc_cnt + 16'd1;
                end

                S_STOP: begin
                    if (cyc_cnt == SMP_2 && rx_s == 1'b1)
                        stop_ok <= 1'b1;
                    if (bit_end) begin
                        cyc_cnt <= 16'd0;
                        if (stop_ok) begin
                            rx_data <= shreg;
                            rx_done <= 1'b1;
                        end
                        // 帧错误: 不产生 rx_done, 数据丢弃
                        state <= S_IDLE;
                    end else
                        cyc_cnt <= cyc_cnt + 16'd1;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
