# 2026 北航计组实验记录

本仓库记录 2026 年北京航空航天大学计算机组成原理实验课，收录部分往年题目及作者 Lunemere 的解答，并将持续更新 2026 年计组上机题目（高工），注意在 `P1` 以后除了标准上机题目，还有2 ~ 3道选择题，由于考后并未公开，所以此处无法记录，但是一般不难，由于课程组的相关要求，P4及以后的课上及课下不再会更新，该学期结束后会统一上传

> 往年题目均来自前任学长学姐博客以及个人记录，如有侵权，会立刻删除

## 仓库结构

目录结构如下（按实验阶段与年份整理，仅列出已公开归档的主要内容）：

```text
.
├── Tips/                       # 一些重要的小模块与技巧
│   ├── Initial Value/          # Logisim Register 赋初值技巧
│   ├── cpu_v1/                 # 面向指令编程的「绿框」写法参考
│   └── bao_demo/               # 独立指令模块（BAO）的绿框写法示例
├── Pre/                        # 2026 年 Pre（上机题面、思绪与汇编代码）
├── P0/                         # 2026 年 P0（Logisim 电路设计）
│   ├── off-class/              # 课下练习（P0_L0_CRC / FSM / GRF / Navigation / ftoi）
│   └── on-class/               # 课上上机题面与思绪
├── P1/                         # 2026 年 P1（Verilog 与状态机）
│   ├── off-class/              # 课下练习（P1.Q1 ~ P1.Q6）
│   └── on-class/               # 课上上机题面、思绪与 comment_filter 实现
├── P2/                         # 2026 年 P2（MIPS 汇编）
│   ├── off-class/              # 课下练习（P2.Q1 ~ P2.Q6）
│   └── on-class/               # 课上上机题面与思绪
├── P3/                         # 2026 年 P3（Logisim 单周期 CPU）
│   ├── off-class/              # 课下 cpu.circ、题面、模块规格、思考题与反汇编
│   └── on-class/               # 课上上机题面（含二开）与思绪
├── P4/                         # 2026 年 P4（Verilog 单周期 CPU）
│   ├── 单周期CPU设计文档.md    # 设计文档与思考题（同目录含 思考题.md）
│   ├── off-class/              # 课下模块设计与思绪
│   └── on-class/               # 课上上机题面
├── P5X/                        # 2026 年 P5X（Verilog 五级流水线 CPU）
│   ├── 设计文档.md             # 设计文档与思绪（同目录含 思绪.md）
│   ├── off-class/              # 课下指导书
│   └── on-class/               # 课上上机题面（含二开）与思绪
├── P6X/                        # 2026 年 P6X（Verilog 完整流水线 CPU）
│   ├── 指导书.md               # 指导书、设计文档、加指令手册、思考题及答案
│   └── on-class/               # 课上上机题面（含二开）
├── P7X/                        # 2026 年 P7X（MIPS 微系统 / 异常与中断）
│   ├── 指导书.md               # 课下指导书
│   └── on-class/               # 课上上机题面
└── Past/                       # 往年题目、重建题面、解答与练习题
    ├── Pre/                    # 2021–2025 往年题面、思绪与解答
    ├── P0/                     # 2019–2025 往年题面、思绪与 Logisim 电路
    ├── P1/                     # 2019–2025 往年题面与解答，含 practice / practice2
    ├── P2/                     # 2021–2025 往年题面、思绪与 MIPS 解答
    ├── P3/                     # 2021–2025 往年题面、电路与测试，含 practice1
    ├── P4/                     # 2021–2025 往年题面与模块设计，含 杂/ 杂题整理
    ├── P5X/                    # 2021、2022、2025 练习题
    ├── P6X/                    # 2021、2022、2024–2026 练习题，含 杂/ 杂题整理
    └── P7X/                    # 2025 重建题面，含 practice/（easy / medium / hard）
```

标题中标有“重建版”的内容根据回忆整理，不能保证 100% 准确。

题目与解答仅供参考。如本仓库对你有帮助，欢迎点个 Star。

## Contributors

<a href="https://github.com/Lunemere/BUAA-CO-2026/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=Lunemere/BUAA-CO-2026" alt="Contributors" />
</a>

## Star History

[![Star History Chart](https://api.star-history.com/svg?repos=Lunemere/BUAA-CO-2026&type=Date)](https://www.star-history.com/#Lunemere/BUAA-CO-2026&Date)

# 欢迎后来者添加当年的题目

可以用本仓库当作你的第一条 PR 如果不会操作尽管发邮件问我，在开 `PR` 的时候，请打开允许维护者编辑

https://lunemere.github.io/p/%E5%8C%97%E8%88%AA%E8%AE%A1%E7%BB%84%E7%BB%93%E8%AF%AD/ 计组结语
