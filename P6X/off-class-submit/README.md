# P6X off-class-submit

从 [加指令手册](加指令手册.md) 开始，了解考场上一条新指令应该改哪里。流水线、转发、阻塞和思考题说明见 [设计说明](设计说明.md)。

正式 CPU 支持指导书的 10 条指令，并保留原工程的 `and`、`j`。已准备常见运算、分支和字节／半字访存通路，但这些额外指令的译码需按题面添加。

## 验证

```bash
python3 tests/run.py
```

脚本编译当前 RTL，执行模块测试、整核对拍和临时副本中的加指令练习。

`python3 tests/fuzz_hooks.py` 在临时副本里用 D/E/M 三级钩子（`DExt.v`、ALU 的 `SetDest`、`MExt.v`）加入 asbj、lwdr 等四条指令并随机对拍，写法见加指令手册第 10 节。

`python3 tests/practice.py 题目名` 自测《模拟第二场》的六道题（结果 + 周期数），`--list` 列出题目。自己的新指令已经占用了示例编码时，使用 `python3 tests/run.py --no-extensions`。

`test.asm` 与 `code.txt` 是同一段含数据相关、分支延迟槽和调用返回的示例。平时替换 code.txt 后，可直接在 ISE 以 `testbench_mips` 为仿真顶层运行。程序末尾是 `beq $0,$0,test_end; nop`，testbench 默认运行 20000 ns 后结束。

Icarus 单独运行示例：

```bash
iverilog -g2005 -I . -s testbench_mips -o /tmp/p6x-demo.vvp *.v
vvp /tmp/p6x-demo.vvp
```

`python3 tests/run.py --write-smoke` 会重新生成示例并覆盖 test.asm/code.txt；普通回归不会覆盖这两个文件。

## 文件分工与本次修改

| 文件 | 内容 |
| --- | --- |
| `Controller.v` | 按指令名识别编码，每条指令独立填写控制信号和源操作数使用阶段 |
| `mips.v` | 重写为五级流水线，接入转发、阻塞、延迟槽、提前结果及条件写回 |
| `ALU.v` | 以运算编号选择公式，保留完整 E 指令输入和条件写回输出 |
| `NPC.v` | 在 D 级判断分支，分别使用正确的 F/D 地址，准备常见条件 |
| `PC.v` | 增加保持使能，复位优先 |
| `GRF.v` | 增加内部转发，保护零寄存器，将写入日志移到模块内 |
| `DM.v` | 改为 3072 字，准备字节／半字通路，将写入日志移到模块内 |
| `IM.v` | 保持 4096 字，从 code.txt 读程序，未加载部分预填 nop |
| `Hazard.v`（新增） | 根据源／目的编号和 Tuse/Tnew 产生阻塞及转发选择 |
| `Defines.vh`（新增） | 共用的运算、选择和时间含义常量 |
| `EXT.v` | 按单比特 `EXTOp` 选择零扩展或符号扩展 |
| `off-class.xise` | 加入 Hazard 和公共头文件 |
| `testbench_alu/controller/npc/pc/grf/dm/mips.v` | 更新接口；前六个有检查，整核示例仿真可自动结束 |
| `testbench_ext.v`、`testbench_im.v` | 立即数扩展和取指的波形测试台 |
| `tests/run.py`、`tests/tb_regression.v`（新增） | 编码与独立参考模型、冒险组合测试、周期检查、扩展演练 |
| `test.asm`、`code.txt`（新增） | 可直接运行的基础指令示例 |
| 本 README、加指令手册、设计说明（新增） | 使用方式、考试修改步骤、设计与验证边界 |

当前验证环境是 Icarus Verilog；ISE 工程文件已更新，但没有实际运行 ISE 综合或官方评测。
