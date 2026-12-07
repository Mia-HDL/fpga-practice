# ============================================================
# uart_crc.sdc — 基础时序约束
# 时钟 50 MHz (周期 20 ns), 对应 create_project.tcl 的约定
# ============================================================

create_clock -name clk -period 20.000 [get_ports clk]
derive_clock_uncertainty

# 输入/输出延迟: 板级保守值, 按实际 PCB 调整
# 排除 clk 与异步复位
set_input_delay  -clock clk -max 4.0 [get_ports {rst_n payload[*] start err_inject rx}] -add_delay
set_input_delay  -clock clk -min 0.5 [get_ports {rst_n payload[*] start err_inject rx}] -add_delay

set_output_delay -clock clk -max 4.0 [get_ports {tx busy rx_payload[*] frame_done frame_ok}] -add_delay
set_output_delay -clock clk -min 0.5 [get_ports {tx busy rx_payload[*] frame_done frame_ok}] -add_delay

# 异步复位不做同步时序分析
set_false_path -from [get_ports rst_n]
