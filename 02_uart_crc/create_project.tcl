# ============================================================
# uart_crc 工程生成脚本 (Intel Quartus)
#
# 用法一 (GUI):
#   Quartus -> Tools -> Tcl Scripts... -> Add -> 选本文件 -> Run
# 用法二 (命令行):
#   quartus_sh -t create_project.tcl
#
# 运行后会在本脚本所在目录生成 uart_crc.qpf / uart_crc.qsf
# 器件默认 Cyclone IV E EP4CE6E22C8, 按自己板子改下面的 DEVICE
# ============================================================

set script_dir [file dirname [info script]]
cd $script_dir

set prj_name  "uart_crc"
set top_name  "uart_crc_top"
set device_family "Cyclone IV E"
set device_part   "EP4CE6E22C8"

# 新建或覆盖工程
project_new $prj_name -overwrite

# 基本设置
set_global_assignment -name FAMILY              $device_family
set_global_assignment -name DEVICE              $device_part
set_global_assignment -name TOP_LEVEL_ENTITY    $top_name
set_global_assignment -name PROJECT_OUTPUT_DIRECTORY output_files

# 源文件
set_global_assignment -name VERILOG_FILE [file join $script_dir rtl/uart_tx.v]
set_global_assignment -name VERILOG_FILE [file join $script_dir rtl/uart_rx.v]
set_global_assignment -name VERILOG_FILE [file join $script_dir rtl/uart_crc_tx.v]
set_global_assignment -name VERILOG_FILE [file join $script_dir rtl/uart_crc_rx.v]
set_global_assignment -name VERILOG_FILE [file join $script_dir rtl/uart_crc_top.v]

# 仿真文件 (仅用于 RTL 仿真, 不参与综合)
set_global_assignment -name VERILOG_FILE [file join $script_dir tb/tb_uart_crc.v]

# 时序约束
set_global_assignment -name SDC_FILE [file join $script_dir constraints/uart_crc.sdc]

# 仿真工具设置 (若装了 ModelSim-Intel FPGA Edition)
set_global_assignment -name EDA_SIMULATION_TOOL "ModelSim-Altera (Verilog)"
set_global_assignment -name EDA_TIME_SCALE "1 ps"
set_global_assignment -name EDA_OUTPUT_DATA_FORMAT "VERILOG HDL"
set_global_assignment -name EDA_TEST_BENCH_MODULE_NAME tb_uart_crc

# 引脚分配: 默认不自动分配, 请参考 constraints/pins.qsf.example
# 如需一键套用, 取消下面几行注释并改成自己板子的引脚号:
# source [file join $script_dir constraints/pins.qsf.example]

project_close
put "工程生成完成: [file join $script_dir ${prj_name}.qpf]"
