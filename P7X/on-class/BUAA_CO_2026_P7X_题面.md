# BUAA CO 2026 P7X 题面

在课下完成的 C 语言组相联 Cache 模拟器（`csim.c`，采用 LRU 替换策略）基础上，扩展实现写回策略与 DMA 读写一致性模拟。

## 写回策略与 DMA 读写

### 任务描述

在共 $2^s$ 组、每组 $E$ 路、块大小 $B = 2^b$ 字节、采用 LRU 替换策略且初始全部缓存行无效的组相联 Cache 模拟器基础上，扩展支持以下三项特性：

1. **写回与写分配策略**：为每个缓存行维护脏位 `dirty`，统计写回主存次数 `writebacks`；
2. **DMA 读操作 `R`**：对请求覆盖的完整主存块范围，将其中存在于 Cache 且为脏的块写回主存；
3. **DMA 写操作 `W`**：对请求覆盖的完整主存块范围，将其中存在于 Cache 的块直接无效化。

### 运行方式与命令行参数

```console
./csim -s <s> -E <E> -b <b> -t <filename>
```

| 参数 | 说明 |
| --- | --- |
| `-s <s>` | 组索引位数（十进制整数，组数为 $2^s$） |
| `-E <E>` | 每组缓存行数 / 相联度（十进制整数） |
| `-b <b>` | 块内偏移位数（十进制整数，块大小 $B = 2^b$ 字节） |
| `-t <filename>` | 输入的 trace 文件路径 |

以上 4 个参数均为必需参数。参数解析与按行读取接口形式如下：

```c
int parse_cmd(int args, char **argv, int *s, int *E, int *b, char *file);
int readline(FILE *trace, char *op, unsigned long long *address, int *request_length);
```

### 输入格式

trace 文件每行表示一次请求，格式为：

```text
<op> <address>,<size>
```

其中 `address` 为 64 位无符号十六进制起始地址，`size` 为十进制正整数访问字节数。

| 操作符 | 含义 |
| --- | --- |
| `I` | 指令加载，直接忽略，不改变任何缓存状态或统计计数 |
| `L` | 数据加载（单次访问不跨越块边界） |
| `S` | 数据存储（单次访问不跨越块边界） |
| `M` | 数据修改（单次访问不跨越块边界，等价于先执行一次 `L`，再执行一次 `S`） |
| `R` | DMA 读，字节区间 $[\text{address}, \text{address} + \text{size})$ 保证恰好完整覆盖至少一个主存块 |
| `W` | DMA 写，字节区间 $[\text{address}, \text{address} + \text{size})$ 保证恰好完整覆盖至少一个主存块 |

### 模拟规则

#### 1. 地址映射与缓存行状态

- 每个缓存行维护有效位 `valid`、标记 `tag`、脏位 `dirty` 与 LRU 时间戳 `timestamp`。模拟开始时，全部缓存行 `valid = 0`、`dirty = 0`；统计计数 `hits`、`misses`、`evictions`、`writebacks` 初始均为 `0`。
- 对任意字节地址 `addr`，其对应的主存块号、组索引与标记分别为：
  $$\text{block\_no} = \text{addr} \gg b, \qquad \text{index} = \text{block\_no} \ \& \ ((1 \ll s) - 1), \qquad \text{tag} = \text{block\_no} \gg s$$

#### 2. 替换与写回规则（适用于 `L`、`S`、`M`）

- 发生缺失时，`misses` 加 1，并按以下规则为目标块分配缓存行：
  - 若目标组存在无效行（`valid == 0`，包含初始无效行及被 `W` 无效化的行），优先选择其中一行装填，不计 `eviction`，不触发写回；
  - 若目标组已满（全部 $E$ 行均有效），选择组内 LRU 时间戳最小的有效行逐出，`evictions` 加 1。若被逐出行的 `dirty == 1`，向主存写回并使 `writebacks` 加 1；若被逐出行的 `dirty == 0`，不触发写回。新装入块的 `dirty` 位仅由本次操作决定，不继承旧行脏位。
- **`L`（数据加载）**：
  - 命中：`hits` 加 1，更新该行 LRU 时间戳，`dirty` 位保持不变；
  - 缺失：`misses` 加 1，按上述规则装入目标块，置 `valid = 1`、`dirty = 0`，更新该行 LRU 时间戳。
- **`S`（数据存储）**：
  - 命中：`hits` 加 1，将该行 `dirty` 置为 `1`，更新该行 LRU 时间戳；
  - 缺失：`misses` 加 1，按上述规则装入目标块，置 `valid = 1`、`dirty = 1`，更新该行 LRU 时间戳。
- **`M`（数据修改）**：
  - 先完整执行一次 `L`，再完整执行一次 `S`，两次访存分别按上述规则更新 `hits`、`misses`、`evictions`、`writebacks`、`dirty` 与 LRU 时间戳。

#### 3. DMA 读写操作（`R`、`W`）

- `R` 与 `W` 均保证字节区间 $[\text{address}, \text{address} + \text{size})$ 恰好完整覆盖至少一个主存块，即 $\text{address}$ 为块大小 $B = 2^b$ 的整数倍，$\text{size} \ge B$ 且为 $B$ 的整数倍。
- 本次请求覆盖的连续主存块号范围为：
  $$\text{first\_block} = \text{address} \gg b, \qquad \text{last\_block} = (\text{address} + \text{size} - 1) \gg b$$
  共覆盖 $\text{size} \gg b$ 个主存块。对每个块号 $\text{block\_no} \in [\text{first\_block}, \text{last\_block}]$，计算其 `(index, tag)` 并在对应组中查找有效匹配行：
- **`R`（DMA 读）**：
  - 若该主存块在 Cache 中有效且 `dirty == 1`：将该块写回主存，`writebacks` 加 1，并将该行 `dirty` 置为 `0`；
  - 若该主存块不在 Cache 中，或在 Cache 中但 `dirty == 0`：不做任何修改；
  - 其他任何状态与统计量均不变：保留有效位 `valid = 1`，不装入缺失块，不更新任何行的 LRU 时间戳，不改变 `hits`、`misses`、`evictions`。
- **`W`（DMA 写）**：
  - 若该主存块在 Cache 中有效（无论 `dirty` 为 `0` 或 `1`）：直接将该缓存行无效化（`valid` 置为 `0`，`dirty` 置为 `0`），不触发写回；
  - 若该主存块不在 Cache 中：不做任何修改；
  - 其他任何状态与统计量均不变：不装入缺失块，不更新任何行的 LRU 时间戳，不改变 `hits`、`misses`、`evictions`、`writebacks`。

#### 4. 模拟结束

- trace 文件读取结束后，不自动写回仍留在 Cache 中的脏块。

### 输出格式

程序末尾必须调用 `printSummary` 输出统计结果：

```c
void printSummary(int hits, int misses, int evictions, int writebacks);
```

输出格式为单行文本：

```text
hits:<hits> misses:<misses> evictions:<evictions> writebacks:<writebacks>
```
