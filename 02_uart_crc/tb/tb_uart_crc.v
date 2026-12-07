// ============================================================
// tb_uart_crc.v : 自校验 testbench (ModelSim / Questa / Quartus RTL Simulation)
// 时间单位 1 ns, 50 MHz 时钟
//
// 验证点:
//   A. DUT 自发自收回环: 典型值 / 全 0 / 全 F -> frame_ok=1
//   B. CRC 注错帧 -> frame_ok=0
//   C. 注错后下一帧 -> 能恢复, frame_ok=1
//   D. 线路噪声字节 -> 接收端跳过噪声重新找帧头
//   E. 外部主机发错 CRC -> 接收端报错
// ============================================================
`timescale 1ns / 1ps

module tb_uart_crc;

    reg clk = 1'b0;
    always #10 clk = ~clk;              // 20 ns = 50 MHz

    reg         rst_n      = 1'b0;
    reg [31:0]  payload    = 32'd0;
    reg         start      = 1'b0;
    reg         err_inject = 1'b0;

    wire        tx_serial;
    wire        tx_busy;
    wire [31:0] rx_payload;
    wire        frame_done;
    wire        frame_ok;

    // ---- 外部主机模型: 用于向 DUT.rx 注入任意字节 ----
    reg        use_host   = 1'b0;
    reg [7:0]  host_data  = 8'd0;
    reg        host_start = 1'b0;
    wire       host_busy;
    wire       host_tx;

    // 接收通道选择: 0 = DUT 自发自收, 1 = 外部主机注入
    wire dut_rx = use_host ? host_tx : tx_serial;

    // ---- DUT ----
    uart_crc_top #(.CLK_FREQ(50_000_000), .BAUD(115200)) dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .payload    (payload),
        .start      (start),
        .err_inject (err_inject),
        .tx         (tx_serial),
        .busy       (tx_busy),
        .rx         (dut_rx),
        .rx_payload (rx_payload),
        .frame_done (frame_done),
        .frame_ok   (frame_ok)
    );

    // ---- 主机 UART 发送器 ----
    uart_tx #(.CLK_FREQ(50_000_000), .BAUD(115200)) u_host (
        .clk   (clk),
        .rst_n (rst_n),
        .data  (host_data),
        .start (host_start),
        .busy  (host_busy),
        .tx    (host_tx)
    );

    integer pass = 0;
    integer fail = 0;

    // ---------------- CRC-8 参考模型 (与 DUT 独立实现) ----------------
    function [7:0] crc8_step;
        input [7:0] crc;
        input [7:0] data;
        integer i;
        reg [7:0] c;
        begin
            c = crc ^ data;
            for (i = 0; i < 8; i = i + 1)
                c = c[7] ? ({c[6:0], 1'b0} ^ 8'h07) : {c[6:0], 1'b0};
            crc8_step = c;
        end
    endfunction

    function [7:0] tb_crc;
        input [31:0] p;
        begin
            tb_crc = crc8_step(crc8_step(crc8_step(crc8_step(
                     8'h00, p[7:0]), p[15:8]), p[23:16]), p[31:24]);
        end
    endfunction

    // ---------------- 判分 ----------------
    task check_result(input [31:0] p, input exp_ok, input [255:0] name);
        begin
            #1;
            if ((frame_ok === exp_ok) && (rx_payload === p)) begin
                pass = pass + 1;
                $display("[PASS] %0s  p=%h  exp_ok=%b  got_ok=%b  rx=%h",
                         name, p, exp_ok, frame_ok, rx_payload);
            end else begin
                fail = fail + 1;
                $display("[FAIL] %0s  p=%h  exp_ok=%b  got_ok=%b  rx=%h",
                         name, p, exp_ok, frame_ok, rx_payload);
            end
        end
    endtask

    // ---------------- A/B/C: DUT 自发自收 ----------------
    task loopback_frame(input [31:0] p, input inj, input exp_ok, input [255:0] name);
        begin
            use_host = 1'b0;
            wait (tx_busy == 1'b0);
            @(negedge clk);
            payload    <= p;
            err_inject <= inj;
            @(negedge clk);
            start      <= 1'b1;
            @(negedge clk);
            start      <= 1'b0;
            err_inject <= 1'b0;
            @(posedge frame_done);
            check_result(p, exp_ok, name);
        end
    endtask

    // ---------------- 主机发单字节 ----------------
    task host_byte(input [7:0] d);
        begin
            wait (host_busy == 1'b0);
            @(negedge clk);
            host_data <= d;
            @(negedge clk);
            host_start <= 1'b1;
            @(negedge clk);
            host_start <= 1'b0;
            wait (host_busy == 1'b1);
            wait (host_busy == 1'b0);
        end
    endtask

    // ---------------- D/E: 主机注入帧 ----------------
    task host_frame(input [31:0] p, input inj, input noise, input exp_ok, input [255:0] name);
        reg [7:0] crc_v;
        begin
            use_host = 1'b1;
            if (noise) begin
                host_byte(8'h12);       // 线路噪声, 不应被当作帧头
                host_byte(8'h34);
            end
            crc_v = tb_crc(p) ^ (inj ? 8'h04 : 8'h00);
            host_byte(8'h55);
            host_byte(p[7:0]);
            host_byte(p[15:8]);
            host_byte(p[23:16]);
            host_byte(p[31:24]);
            host_byte(crc_v);
            host_byte(8'hAA);
            @(posedge frame_done);
            check_result(p, exp_ok, name);
        end
    endtask

    // ---------------- 主流程 ----------------
    initial begin
        repeat (5) @(negedge clk);
        rst_n = 1'b1;
        repeat (2) @(negedge clk);

        loopback_frame(32'h12345678, 1'b0, 1'b1, "A1 loopback typical");
        loopback_frame(32'h00000000, 1'b0, 1'b1, "A2 loopback all-zero");
        loopback_frame(32'hFFFFFFFF, 1'b0, 1'b1, "A3 loopback all-ones");
        loopback_frame(32'hCAFEBABE, 1'b1, 1'b0, "B  CRC injected error");
        loopback_frame(32'hDEADBEEF, 1'b0, 1'b1, "C  recover after error");

        host_frame(32'hA5A5A5A5, 1'b0, 1'b1, 1'b1, "D  noise then good frame");
        host_frame(32'h13579BDF, 1'b1, 1'b0, 1'b0, "E  host sends bad CRC");

        $display("");
        $display("==========================================");
        $display("  SUMMARY: pass=%0d   fail=%0d", pass, fail);
        if (fail == 0) $display("  ALL TESTS PASSED");
        else           $display("  *** TEST FAILED ***");
        $display("==========================================");
        $finish;
    end

    initial begin
        #20_000_000;   // 20 ms 超时保护
        $display("[TIMEOUT] 仿真超时");
        $finish;
    end

endmodule
