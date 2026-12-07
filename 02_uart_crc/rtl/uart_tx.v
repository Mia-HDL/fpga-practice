// ============================================================
// uart_tx.v : UART 发送器 (8N1, LSB first)
// 目标工具: Intel Quartus (Verilog-2001, 可直接 .v 综合)
//
// 波特率: BIT_CYC = CLK_FREQ / BAUD
//   50,000,000 / 115,200 = 434.03 -> 434, 误差 +0.006%
//
// 使用: 给 start 一个单周期高脉冲即发送 data; busy=1 期间忽略新的 start
// ============================================================
module uart_tx #(
    parameter CLK_FREQ = 50_000_000,
    parameter BAUD     = 115200
)(
    input  wire       clk,
    input  wire       rst_n,        // 低电平复位, 同步释放由上层保证
    input  wire [7:0] data,
    input  wire       start,
    output reg        busy,
    output reg        tx            // 空闲保持高
);

    localparam BIT_CYC = CLK_FREQ / BAUD;

    localparam S_IDLE  = 2'd0,
               S_START = 2'd1,
               S_DATA  = 2'd2,
               S_STOP  = 2'd3;

    reg [1:0]  state;
    reg [15:0] cyc_cnt;
    reg [2:0]  bit_idx;
    reg [7:0]  shreg;

    // 位周期计数器: 0 -> BIT_CYC-1 循环
    wire bit_tick = (cyc_cnt == BIT_CYC - 1);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state   <= S_IDLE;
            tx      <= 1'b1;
            busy    <= 1'b0;
            cyc_cnt <= 16'd0;
            bit_idx <= 3'd0;
            shreg   <= 8'd0;
        end else begin
            case (state)
                S_IDLE: begin
                    tx <= 1'b1;
                    if (start) begin
                        shreg   <= data;
                        cyc_cnt <= 16'd0;
                        bit_idx <= 3'd0;
                        busy    <= 1'b1;
                        state   <= S_START;
                    end
                end

                S_START: begin            // 起始位 = 0
                    tx <= 1'b0;
                    if (bit_tick) begin
                        cyc_cnt <= 16'd0;
                        state   <= S_DATA;
                    end else
                        cyc_cnt <= cyc_cnt + 16'd1;
                end

                S_DATA: begin             // D0..D7, LSB 先发
                    tx <= shreg[bit_idx];
                    if (bit_tick) begin
                        cyc_cnt <= 16'd0;
                        if (bit_idx == 3'd7)
                            state <= S_STOP;
                        else
                            bit_idx <= bit_idx + 3'd1;
                    end else
                        cyc_cnt <= cyc_cnt + 16'd1;
                end

                S_STOP: begin             // 停止位 = 1
                    tx <= 1'b1;
                    if (bit_tick) begin
                        cyc_cnt <= 16'd0;
                        busy    <= 1'b0;
                        state   <= S_IDLE;
                    end else
                        cyc_cnt <= cyc_cnt + 16'd1;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule
