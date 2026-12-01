# 01 ALU 设计与验证

## 练了什么
- 8 位可综合 ALU：加、减、与、或、异或、有符号比较、左移、右移
- 组合 + 时序两段式设计：组合用阻塞赋值 `=`，时序用非阻塞赋值 `<=`
- 参数化 `parameter WIDTH`、复制拼接 `{WIDTH{1'b0}}`、有符号比较 `$signed()`

## 验证方法
- testbench 用 `task check` 自检测，10 组测试用例
- 输入用 reg 驱动，输出用 wire 接收；`#5` 生成 10ns 时钟
- `$dumpfile/$dumpvars` 生成 VCD 波形文件，EDA Playground 的 EPWave 读取并显示波形

## 结果
10 组测试全部通过，`errors = 0`：
- 加减：`10+3=13`、`10-3=7`
- 逻辑：`F0&3C=30`、`F0|0F=FF`、`FF^0F=F0`
- 有符号比较：`-1 < 1` 为 1，`1 < -1` 为 0
- 移位：`1<<1=2`、`8>>1=4`
<img width="1908" height="894" alt="image" src="https://github.com/user-attachments/assets/0b4fab63-0d4a-477d-8fa0-7c63559cc4f9" />

## 小结
ALU 采用组合+时序两段式设计，组合逻辑完成运算，时序逻辑在时钟沿锁存结果；
testbench 采用自检测机制，通过 task 复用激励并统计错误数。
