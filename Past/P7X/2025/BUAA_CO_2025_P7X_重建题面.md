# BUAA CO 2025 P7X 重建题面

在课下完成的 C 语言组相联 Cache 模拟器（`csim.c`，采用 LRU 替换策略）基础上，分别独立实现以下两道扩展模拟题。两题互不依赖。

---

## 第一题：跨块访存、缓存行锁定与保留地址区间

### 任务描述

在课下组相联 Cache 模拟器（共 $2^s$ 组、每组 $E$ 路、块大小 $B = 2^b$ 字节、LRU 替换策略、初始全部缓存行无效）的基础上，扩展支持以下三项特性：

1. **保留地址区间**：通过命令行参数指定一段禁止访问的闭合地址区间，任何与该区间重叠的请求均直接失败；
2. **跨块访存**：单次访存请求允许跨越多个连续的 Cache 块，并按地址由低到高逐块访问；
3. **缓存行锁定与解锁**：新增锁定操作 `P` 与解锁操作 `U`，被锁定的缓存行不能被 LRU 逐出，且跨块请求在执行前预检发现目标组全部行被锁定而无法装填时需整体原子失败。

### 运行方式与命令行参数

```console
./csim -s <s> -E <E> -b <b> -R <hex_low> <hex_high> -t <filename>
```

| 参数 | 说明 |
| --- | --- |
| `-s <s>` | 组索引位数（十进制整数，组数为 $2^s$） |
| `-E <E>` | 每组缓存行数 / 相联度（十进制整数） |
| `-b <b>` | 块内偏移位数（十进制整数，块大小 $B = 2^b$ 字节） |
| `-R <hex_low> <hex_high>` | 保留地址区间下界与上界（两个 64 位十六进制无符号整数，表示闭区间 $[\text{hex\_low}, \text{hex\_high}]$） |
| `-t <filename>` | 输入的 trace 文件路径 |

以上 5 个参数均为必需参数。参数解析接口形式为：

```c
int parse_cmd(int args, char **argv, int *s, int *E, int *b,
              unsigned long long *hex_low, unsigned long long *hex_high, char *filename);
```

### 输入格式

trace 文件每行表示一次请求，格式为：

```text
<op> <address>,<size>
```

其中 `address` 为 64 位十六进制起始地址，`size` 为正整数访问字节数，本次请求涉及的字节地址闭区间为 $[\text{address}, \text{address} + \text{size} - 1]$。

| 操作符 | 含义 |
| --- | --- |
| `I` | 指令加载，忽略该行，不产生命中、缺失、逐出或失败 |
| `L` | 数据加载 |
| `S` | 数据存储 |
| `M` | 数据修改，等价于先执行一次 `L`，再执行一次 `S` |
| `P` | 锁定缓存行 |
| `U` | 解锁缓存行 |

### 模拟规则

#### 1. 保留地址区间判定

- 若当前请求的访问字节区间 $[\text{address}, \text{address} + \text{size} - 1]$ 与保留闭区间 $[\text{hex\_low}, \text{hex\_high}]$ 存在任意重叠（即 $\text{address} \le \text{hex\_high}$ 且 $\text{address} + \text{size} - 1 \ge \text{hex\_low}$），则该请求立即失败：
  - `fails` 加 1（对于 `M` 操作，整条请求仅计 1 次失败）；
  - 不访问或修改任何缓存行，不更新 `hits`、`misses`、`evictions`、锁定状态或 LRU 时间戳。

#### 2. 跨块拆分与地址映射

- 设起始地址 $\text{start} = \text{address}$，结束地址 $\text{end} = \text{address} + \text{size} - 1$。
- 请求覆盖的连续块号范围为：
  $$\text{first\_block} = \text{start} \gg b, \qquad \text{last\_block} = \text{end} \gg b$$
- 对其中每个块号 $\text{block\_no} \in [\text{first\_block}, \text{last\_block}]$，其组索引与标记分别为：
  $$\text{index} = \text{block\_no} \ \& \ ((1 \ll s) - 1), \qquad \text{tag} = \text{block\_no} \gg s$$
- 访问多个块时按块号由低到高依次处理：
  - `L`、`S`、`P`：按块号升序对每个块各访问 1 次，每次访问独立统计命中/缺失/逐出并递增 LRU 全局时间戳；
  - `M`：先按块号升序对所有覆盖块执行一遍加载（`L`），再按块号升序对所有覆盖块执行一遍存储（`S`），两遍访问均独立统计命中/缺失/逐出并递增 LRU 全局时间戳。

#### 3. 缓存行锁定、解锁与替换策略

- 每个缓存行维护有效位 `valid`、标记 `tag`、LRU 时间戳 `timestamp` 与锁定标志 `pin`（初始为 `0` 表示未锁定，`1` 表示已锁定）。
- **替换规则**：
  - 发生缺失且目标组存在无效行（`valid == 0`）时，直接装入空闲行，不产生逐出；
  - 若目标组已满，则仅在所有**未锁定**（`pin == 0`）的行中选择 `timestamp` 最小者进行逐出并替换；已锁定行不能被逐出；
  - 对已锁定行的命中访问仍正常计 1 次 `hit` 并更新其 LRU 时间戳。
- **执行前预检与原子失败判定**（适用于 `L`、`S`、`M`、`P`）：
  - 在实际修改 Cache 状态前，统一使用**本次请求开始前的 Cache 状态**检查所有涉及的块；预检过程中不装填、不替换、不锁定缓存行。只要存在任意一个块未命中，且其目标组中既无空闲行、又无未锁定行（组内全部 $E$ 行均有效且已锁定），则**整次请求原子失败**；
  - 原子失败时 `fails` 加 1，本次请求涉及的所有块均不装填、不逐出、不改变锁定标志与 LRU 时间戳，`hits`、`misses`、`evictions` 均不变。
- **数据保证**：通过上述预检的 `P` 请求，在按块号升序实际执行时，每次缺失均存在空闲行或可逐出的未锁定行。不会出现前面的块被本次请求锁定后，导致后面的块无法装填的情况；无需处理这种执行中途失败或为其回滚状态。
- **`P`（锁定）**：
  - 通过保留区间检查与原子失败检查后，按块号升序访问涉及的块：
    - 命中：计 1 次 `hit`，更新时间戳，并将该行置为已锁定（`pin = 1`）；
    - 缺失：计 1 次 `miss`，装入空闲行或逐出组内未锁定的 LRU 行（计 1 次 `eviction`），更新时间戳，并将该行置为已锁定（`pin = 1`）。
- **`U`（解锁）**：
  - 在通过保留区间检查后，查找 `address` 所在块是否有效存在于 Cache 中：
    - 命中：将该行锁定标志清零（`pin = 0`），更新其 LRU 时间戳，并计 1 次 `hit`；
    - 未命中：不作任何操作，不加载该块，不改变 `hits`、`misses`、`evictions`、`fails` 与时间戳。

### 输出格式

程序末尾必须调用 `printSummary` 输出统计结果：

```c
void printSummary(int hits, int misses, int evictions, int fails);
```

输出格式为单行文本：

```text
hits:<hits> misses:<misses> evictions:<evictions> fails:<fails>
```

---

## 第二题：四核 MESI 缓存一致性协议模拟

### 任务描述

实现一个 4 核多处理器数据 Cache 一致性模拟器，采用 **MESI 监听协议** 维护各核心私有数据 Cache 之间的一致性，各核心内部采用 **LRU 替换策略**。

### 系统规格

- 处理器包含 4 个核心，编号依次为 `0`、`1`、`2`、`3`。
- 每个核心拥有独立的数据 Cache，参数固定为：
  - 组索引位数 $s = 4$（共 $2^4 = 16$ 组）；
  - 相联度 $E = 8$（每组 8 路，单核共 $16 \times 8 = 128$ 个缓存行）；
  - 块内偏移位数 $b = 4$（块大小 $2^4 = 16$ 字节）。
- 每个缓存行记录标记 `tag`、LRU 时间戳 `timestamp` 及 MESI 状态 `state`：
  - `M`（Modified）：已修改，当前核心独占且为脏数据；
  - `E`（Exclusive）：独占，仅当前核心持有且与主存一致；
  - `S`（Shared）：共享，可能被多个核心共同持有且与主存一致；
  - `I`（Invalid）：无效，表示该缓存行不含有效数据。
- 初始状态：4 个核心中所有缓存行均处于 `I` 状态。

### 运行方式与命令行参数

```console
./csim -t <filename>
```

| 参数 | 说明 |
| --- | --- |
| `-t <filename>` | 输入的 trace 文件路径（必需参数） |

Cache 规格固定为 $s = 4, E = 8, b = 4$，命令行无需也不再接收 `-s`、`-E`、`-b` 参数。参数解析接口形式为：

```c
int parse_cmd(int args, char **argv, char *filename);
```

### 输入格式

trace 文件每行表示某个核心发起的一次访存，格式为：

```text
<core> <op> <address>,<size>
```

按行读取接口形式为：

```c
int readline(FILE *trace, int *core, char *op, unsigned long long *address, int *request_length);
```

- `<core>`：发起访存的核心编号，取值为 `0`、`1`、`2` 或 `3`；
- `<op>`：操作类型：
  - `I`：指令加载，直接忽略；
  - `L`：数据加载（对 `<core>` 执行 1 次读操作）；
  - `S`：数据存储（对 `<core>` 执行 1 次写操作）；
  - `M`：数据修改（对 `<core>` 先执行 1 次读操作，再执行 1 次写操作）；
- `<address>`：64 位十六进制地址，保证单次访问不跨越块边界。其映射关系为：
  $$\text{index} = (\text{address} \gg 4) \ \& \ \text{0xF}, \qquad \text{tag} = \text{address} \gg 8$$
- `<size>`：访问字节数。

### 模拟规则

#### 1. 命中、装填、替换与 LRU 维护

- 在目标核心 `core` 的对应组 `index` 中，若存在 `state != 'I'` 且 `tag` 匹配的缓存行，则判定为**命中**；否则（无匹配标记，或对应行状态为 `I`）判定为**缺失**。
- 发生缺失时，需为目标核心分配一个缓存行：
  - 若该组中存在处于 `I` 状态的缓存行（包括初始无效行以及此前被其他核心置为无效的行），优先选择其中一行直接装填，**不计逐出**；
  - 若该组中 8 个缓存行均非 `I` 状态，则选择本核心该组中 LRU 时间戳最小的行进行替换，本核心 `evictions` 加 1；本地逐出不改变其他核心的缓存行状态。
- LRU 时间戳仅在本核心主动读写（命中或缺失装填）某缓存行时更新；其他核心通过总线监听引起的状态迁移（如 `M -> S`、`E -> S`、`M/E/S -> I`）**不更新**被监听行的 LRU 时间戳，也**不计入**被监听核心的 `hits`、`misses` 或 `evictions`。

#### 2. MESI 状态迁移规则

设当前核心 `core` 访问块 `(index, tag)`：

| 本地操作与结果 | 本地行原状态 | 其他核心是否存在有效副本（非 `I`） | 本地行新状态 | 其他核心对应副本新状态 | 统计变化（仅当前核心） |
| --- | --- | --- | --- | --- | --- |
| 读命中（`L`） | `M` / `E` / `S` | — | 保持不变 | 保持不变 | `hits++` |
| 读缺失（`L`） | 不存在 / `I` | 否（其他 3 核均无） | `E` | — | `misses++`（满组则 `evictions++`） |
| 读缺失（`L`） | 不存在 / `I` | 是（存在 `M` / `E` / `S`） | `S` | 全部转为 `S` | `misses++`（满组则 `evictions++`） |
| 写命中（`S`） | `M` | 否 | `M` | — | `hits++` |
| 写命中（`S`） | `E` | 否 | `M` | — | `hits++` |
| 写命中（`S`） | `S` | 可能有 `S` | `M` | 全部转为 `I` | `hits++` |
| 写缺失（`S`） | 不存在 / `I` | 否 | `M` | — | `misses++`（满组则 `evictions++`） |
| 写缺失（`S`） | 不存在 / `I` | 是（存在 `M` / `E` / `S`） | `M` | 全部转为 `I` | `misses++`（满组则 `evictions++`） |

`M`（修改）操作依次执行一次上述读操作与一次上述写操作，两次操作分别按表更新状态、时间戳及统计计数。

### 输出格式

处理完整个 trace 文件后，按 `coreID` 从 `0` 到 `3` 的顺序，依次调用 `printSummary` 输出 4 行统计结果：

```c
void printSummary(int coreID, int hits, int misses, int evictions,
                  int stateM, int stateE, int stateS, int stateI);
```

输出格式如下：

```text
Core0: hits:<hits> misses:<misses> evictions:<evictions> stateM:<stateM> stateE:<stateE> stateS:<stateS> stateI:<stateI>
Core1: hits:<hits> misses:<misses> evictions:<evictions> stateM:<stateM> stateE:<stateE> stateS:<stateS> stateI:<stateI>
Core2: hits:<hits> misses:<misses> evictions:<evictions> stateM:<stateM> stateE:<stateE> stateS:<stateS> stateI:<stateI>
Core3: hits:<hits> misses:<misses> evictions:<evictions> stateM:<stateM> stateE:<stateE> stateS:<stateS> stateI:<stateI>
```

其中 `stateM`、`stateE`、`stateS`、`stateI` 分别为模拟结束时该核心私有 Cache 全部 $16 \times 8 = 128$ 个缓存行中处于 `M`、`E`、`S`、`I` 状态的缓存行总数（满足 $\text{stateM} + \text{stateE} + \text{stateS} + \text{stateI} = 128$）。
