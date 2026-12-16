# BUAA CO 2026 P4

在课下完成的 Verilog 单周期 MIPS CPU 上添加以下新指令，各题互相独立。

注意，由于 `P4` 后面的场次有部分题目与往年题重合，所以本文件仅收录不重复的题目。

## 第一题：EXTB

### 指令格式

I 型计算指令，`opcode` 为 `011001`。

| 位段 | 31:26 | 25:21 | 20:16 | 15:0 |
| --- | --- | --- | --- | --- |
| 字段 | `EXTB` | `rs` | `rt` | `imm16` |
| 编码 | `011001` | `rs` | `rt` | `imm16` |
| 位宽 | 6 | 5 | 5 | 16 |

汇编形式：`extb rt, rs, imm16`

### 指令描述

将 `GPR[rs]` 从低位到高位分为 4 个字节，依次编号为 0～3。取出编号为 `imm16[1:0]` 的字节。若 `imm16[2]` 为 0，则将该字节零扩展至 32 位，否则符号扩展至 32 位。将结果存入 `GPR[rt]`。

### RTL语言

```text
i <- imm16[1:0]
byte <- GPR[rs][8*i+7 : 8*i]
if (imm16[2] == 0)
    GPR[rt] <- zero_extend(byte)
else
    GPR[rt] <- sign_extend(byte)
endif
```

### 示例

```mips
extb $t0, $t1, 6
```

若 `$t1 = 0x80FF7F01`，则取出 `$t1[23:16]`，符号扩展后得到 `$t0 = 0xFFFFFFFF`。

## 第二题：BTST

### 指令格式

I 型分支指令，`opcode` 为 `111100`。

| 位段 | 31:26 | 25:21 | 20:16 | 15:0 |
| --- | --- | --- | --- | --- |
| 字段 | `BTST` | `rs` | `rt` | `offset` |
| 编码 | `111100` | `rs` | `rt` | `offset` |
| 位宽 | 6 | 5 | 5 | 16 |

汇编形式：`btst rs, rt, offset`

### 指令描述

取 `GPR[rt]` 的低 5 位作为位号 `k`，最低位的位号为 0。若 `GPR[rs]` 的第 `k` 位为 1，则按 `beq` 的方式分支，否则顺序执行。

### RTL语言

```text
k <- GPR[rt][4:0]
if (GPR[rs][k] == 1)
    PC <- PC + 4 + sign_extend(offset || 00)
else
    PC <- PC + 4
endif
```

### 示例

```mips
btst $t0, $t1, target
```

## 第三题：LWXORBZ

### 指令格式

I 型访存分支指令，`opcode` 为 `011001`。

| 位段 | 31:26 | 25:21 | 20:16 | 15:0 |
| --- | --- | --- | --- | --- |
| 字段 | `LWXORBZ` | `rs` | `rt` | `offset` |
| 编码 | `011001` | `rs` | `rt` | `offset` |
| 位宽 | 6 | 5 | 5 | 16 |

汇编形式：`lwxorbz rt, offset(rs)`

### 指令描述

从地址 `GPR[rs] + sign_extend(offset)` 读取一个字，与执行前的 `GPR[rt]` 按位异或，将结果写回 `GPR[rt]`。若异或结果为 0，则按 `beq` 的方式分支，否则顺序执行。

### RTL语言

```text
vAddr <- GPR[rs] + sign_extend(offset)
result <- Memory[vAddr] XOR GPR[rt]
GPR[rt] <- result
if (result == 0)
    PC <- PC + 4 + sign_extend(offset || 00)
else
    PC <- PC + 4
endif
```

### 示例

```mips
lwxorbz $t0, 4($t1)
```

### 其他

同一 `offset` 用于访存和分支，访存时以字节为单位，分支时以字为单位。若 `rt = 0`，仍按异或结果判断是否分支。

## 第四题：BZOAL

### 指令格式

I 型分支链接指令，`opcode` 为 `111111`。

| 位段 | 31:26 | 25:21 | 20:16 | 15:0 |
| --- | --- | --- | --- | --- |
| 字段 | `BZOAL` | `rs` | `rt` | `offset` |
| 编码 | `111111` | `rs` | `rt` | `offset` |
| 位宽 | 6 | 5 | 5 | 16 |

汇编形式：`bzoal rs, rt, offset`

### 指令描述

将 `GPR[rs]` 和 `GPR[rt]` 视为 32 位有符号数。若两数相加、前者减后者、后者减前者均不溢出，则按 `beq` 的方式分支，并将本条指令的 `PC + 4` 存入 31 号寄存器。否则顺序执行，31 号寄存器保持不变。

### RTL语言

```text
a <- GPR[rs][31] || GPR[rs]
b <- GPR[rt][31] || GPR[rt]
sum <- a + b
diff1 <- a - b
diff2 <- b - a
if (sum[32] == sum[31] and diff1[32] == diff1[31] and diff2[32] == diff2[31])
    GPR[31] <- PC + 4
    PC <- PC + 4 + sign_extend(offset || 00)
else
    PC <- PC + 4
endif
```

### 示例

```mips
bzoal $t0, $t1, label
```

若 `$t0 = 0x80000000`，`$t1 = 0`，则 `$t1 - $t0` 溢出，顺序执行。

## 第五题：LRGC

### 指令格式

I 型访存指令，`opcode` 为 `111111`。

| 位段 | 31:26 | 25:21 | 20:16 | 15:0 |
| --- | --- | --- | --- | --- |
| 字段 | `LRGC` | `base` | `rt` | `offset` |
| 编码 | `111111` | `base` | `rt` | `offset` |
| 位宽 | 6 | 5 | 5 | 16 |

汇编形式：`lrgc rt, offset(base)`

### 指令描述

计算有效地址 `vAddr = GPR[base] + sign_extend(offset)`，读取该地址所在的字。将读出的字视为 32 位反射格雷码，求其后继。

将后继与 `GPR[rt]` 按无符号数比较。若后继大于或等于 `GPR[rt]`，则将读出的原字存入 `GPR[31 - rt]`，否则存入 `GPR[rt]`。

### RTL语言

```text
def:
    count_ones(x): 返回 x 中 1 的个数
    lowbit_index(x): 返回 x 中最低位的 1 的位号，最低位编号为 0

vAddr <- GPR[base] + sign_extend(offset)
pAddr <- vAddr[31:2] || 00
memword <- Memory[pAddr]

if (count_ones(memword) mod 2 == 0)
    successor <- memword XOR 0x00000001
else
    i <- lowbit_index(memword)
    if (i == 31)
        successor <- 0
    else
        successor <- memword XOR (1 << (i + 1))
    endif
endif

if (unsigned(successor) >= unsigned(GPR[rt]))
    GPR[31 - rt] <- memword
else
    GPR[rt] <- memword
endif
```

### 示例

```mips
lrgc $t0, 1($t1)
```

若 `$t1 = 0x1000`，`$t0 = 2`，`Memory[0x1000] = 3`，则格雷码 3 的后继为 2，将原字 3 存入 23 号寄存器。

### 其他

本题约定格雷码序列首尾相接，`0x80000000` 的后继为 0。
