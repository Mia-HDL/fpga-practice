# ModelSim / Questa-Intel 仿真脚本
# 在 uart_crc 目录下执行: vsim -do sim/sim.do

transcript file sim/run.log
if {[file exists work]} {vdel -lib work -all}
vlib work
vmap work work

vlog -sv ../tb/tb_uart_crc.v ../rtl/uart_tx.v ../rtl/uart_rx.v \
     ../rtl/uart_crc_tx.v ../rtl/uart_crc_rx.v ../rtl/uart_crc_top.v

vsim -voptargs=+acc work.tb_uart_crc

# 观察波形
add wave -radix hex /tb_uart_crc/clk
add wave -radix hex /tb_uart_crc/rst_n
add wave -radix hex /tb_uart_crc/payload
add wave /tb_uart_crc/start
add wave /tb_uart_crc/err_inject
add wave /tb_uart_crc/tx_serial
add wave /tb_uart_crc/dut_rx
add wave /tb_uart_crc/tx_busy
add wave /tb_uart_crc/frame_done
add wave /tb_uart_crc/frame_ok
add wave -radix hex /tb_uart_crc/rx_payload
add wave -radix bin /tb_uart_crc/dut/u_crc_tx/state
add wave -radix bin /tb_uart_crc/dut/u_crc_rx/state

run -all
quit -f
