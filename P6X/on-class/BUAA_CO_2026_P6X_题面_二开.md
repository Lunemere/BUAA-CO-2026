# BUAA CO 2026 P6X 题面（二开及其他）

在课下完成的 Verilog 流水线 MIPS CPU 上添加以下新指令，各题互相独立。

注意，由于 `P6X` 后面的场次有部分题目与往年题重合，所以本文件仅收录不重复的题目。

## 第一题 REVCLZ

### 指令格式

I 型计算类指令，操作码为 `011011`。

| 31:26 | 25:21 | 20:16 | 15:0 |
| --- | --- | --- | --- |
| `011011` | `rs` | `rt` | `imm16` |

汇编形式：`revclz rs, rt, imm16`

### 指令描述

对 `GPR[rs]` 执行 32 位按位反转（第 `i` 位与第 `31 - i` 位互换），得到 `temp_rev`；统计 `GPR[rt]` 从最高位（第 31 位）开始的连续前导 `0` 个数，得到 `temp_clz`（当 `GPR[rt]` 全为 `0` 时，`temp_clz` 为 `32`）。

仅根据 `imm16[0]` 决定写入 `GPR[rt]` 的结果（忽略 `imm16[15:1]`）：

- 若 `imm16[0] == 1`，将 `temp_rev` 写入 `GPR[rt]`。
- 若 `imm16[0] == 0`，将 `temp_clz` 写入 `GPR[rt]`。

当 `rt == 0` 时，写入 `$0` 的操作被忽略。

### RTL语言

```text
temp_rev <- bit_reverse32(GPR[rs])
temp_clz <- clz32(GPR[rt])
if imm16[0] == 1
    GPR[rt] <- temp_rev
else
    GPR[rt] <- temp_clz
endif
```

## 第二题 BGEAL

### 指令格式

I 型分支链接类指令，操作码为 `011001`。

| 31:26 | 25:21 | 20:16 | 15:0 |
| --- | --- | --- | --- |
| `011001` | `rs` | `rt` | `offset` |

汇编形式：`bgeal rs, rt, offset`

### 指令描述

设本条指令的地址为 `PC`。将 `GPR[rs]` 与 `GPR[rt]` 作为 32 位有符号数进行比较，判断 `signed(GPR[rs]) >= signed(GPR[rt])` 是否成立，并计算跳转目标地址 `target = PC + 4 + sign_extend(offset || 0^2)`：

- 若条件成立，将 `PC + 8` 写入 `GPR[31]`，执行位于 `PC + 4` 的延迟槽指令后，跳转至 `target`。
- 若条件不成立，不写 `GPR[31]`，执行位于 `PC + 4` 的延迟槽指令后顺序执行（从 `PC + 8` 继续）。

无论条件是否成立，延迟槽指令均正常执行。当 `rs` 或 `rt` 为 `31` 时，条件比较使用写回前的 `GPR[31]` 旧值；若条件成立，延迟槽指令读取 `GPR[31]` 时应获得新写入的 `PC + 8`。

### RTL语言

```text
I:
    condition <- (signed(GPR[rs]) >= signed(GPR[rt]))
    target <- PC + 4 + sign_extend(offset || 0^2)
    if condition
        GPR[31] <- PC + 8
    endif
I+1:
    if condition
        PC <- target
    endif
```

## 第三题 CCS

### 指令格式

I 型访存类指令，操作码为 `111111`。

| 31:26 | 25:21 | 20:16 | 15:0 |
| --- | --- | --- | --- |
| `111111` | `base` | `rt` | `offset` |

汇编形式：`ccs rt, offset(base)`

### 指令描述

将 `GPR[base]` 与符号扩展为 32 位的 `offset` 相加，得到有效地址 `addr`，从数据存储器中该地址处读取一个 32 位字，记为 `data`。

分别统计 `data` 的高 16 位 `data[31:16]` 中 `1` 的个数 `high_ones` 与低 16 位 `data[15:0]` 中 `1` 的个数 `low_ones`，按无符号数比较两者的大小，并将 `data ^ GPR[rt]` 写回通用寄存器：

- 若 `high_ones > low_ones`，将 `data ^ GPR[rt]` 写入 `GPR[31]`。
- 若 `high_ones <= low_ones`，将 `data ^ GPR[rt]` 写入 `GPR[high_ones]`。

其中，计算 `data ^ GPR[rt]` 时使用写回前的 `GPR[rt]` 旧值；`high_ones` 的取值范围为 `0 ~ 16`，当目的寄存器编号为 `0`（如 `high_ones == 0`）时，写入 `$0` 的操作被忽略。

### RTL语言

```text
addr <- GPR[base] + sign_extend_32(offset)
data <- Memory[addr]
high_ones <- count_ones(data[31:16])
low_ones <- count_ones(data[15:0])
if high_ones > low_ones
    GPR[31] <- data ^ GPR[rt]
else
    GPR[high_ones] <- data ^ GPR[rt]
endif
```


## 第四题：BSORT

### 指令格式

R 型计算指令，`special` 为 `000000`，`funct` 为 `111111`。本题采用练习编码。

| 位段 | 31:26 | 25:21 | 20:16 | 15:11 | 10:6 | 5:0 |
| --- | --- | --- | --- | --- | --- | --- |
| 字段 | `special` | `rs` | 固定值 | `rd` | 固定值 | `BSORT` |
| 编码 | `000000` | `rs` | `00000` | `rd` | `00000` | `111111` |
| 位宽 | 6 | 5 | 5 | 5 | 5 | 6 |

汇编形式：`bsort rd, rs`

### 指令描述

将 `GPR[rs]` 拆成 4 个 8 位无符号数，按从大到小的顺序排列，再从高位到低位依次拼接，存入 `GPR[rd]`。最大值位于 `[31:24]`，最小值位于 `[7:0]`。相等的字节全部保留。

### RTL语言

```text
x <- GPR[rs]
(a, b, c, d) <- sort_desc_unsigned(x[31:24], x[23:16], x[15:8], x[7:0])
GPR[rd] <- a || b || c || d
```

### 示例

```mips
bsort $2, $1
```

若 `$1 = 0x1280FF01`，则执行后 `$2 = 0xFF801201`。该指令的机器码为 `0x0020103F`。

### 自测

[自测机器码](BSORT_自测.txt) 的预期写入结果如下。

| 写入地址 | 写入值 |
| --- | --- |
| `0x0000` | `0xFF801201` |
| `0x0004` | `0x1280FF01` |
| `0x0008` | `0xFF801201` |
| `0x000C` | `0x807F7F00` |
| `0x0010` | `0x00000000` |
