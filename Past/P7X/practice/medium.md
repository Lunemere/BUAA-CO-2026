# P7X 进阶模拟题

以下三题为原创进阶模拟题，难度略高于 `easy.md` ，考点分别为跨块访存与保护区间、L1 + Victim Cache 联合模拟、双核 MSI 缓存一致性协议。三题独立完成，均在课下 `csim.c` 基础上修改，不需要合并实现。

## 通用约定

- 除题目另有说明外，Cache 有 $2^s$ 组，每组 $E$ 路，块大小为 $2^b$ 字节，初始所有行均无效。参数范围为 $1\le s\le4$、$1\le E\le5$、$2\le b\le5$。
- trace 每行允许行首空格，地址为 64 位无符号十六进制数（可带或不带 `0x` 前缀），`size` 为十进制正整数。保证输入合法，且 `address + size - 1` 不会发生 64 位无符号整数溢出。
- 块号为 `block_no = address >> b`，组索引为 `block_no & ((1ULL << s) - 1)`，标记为 `address >> (s + b)`（即 `block_no >> s`）。
- `I` 表示指令加载，整行忽略，不产生任何统计变化或状态修改；`L` 表示读；`S` 表示写；`M` 表示先读再写，两次分别计数。
- 不模拟块内的实际数据内容。发生缺失需要装填时，若目标组存在无效行则优先使用无效行；只有替换有效行才计一次 `eviction`。
- 除题目另有规定外，采用 LRU 替换策略，每次实际读写命中或装填均使目标行成为所在组最近使用的行。
- 程序只需输出题目规定的统计结果，各计数初始为 0。输出中的尖括号表示对应数值，不输出尖括号本身。

---

## 第一题：跨块访存、只读地址区间与区间失效

### 任务描述

在课下组相联 Cache 模拟器基础上，扩展支持以下三项特性：

1. **跨块访存**：单次请求允许跨越多个连续的 Cache 块，按块号由低到高依次处理；
2. **只读保护区间**：通过命令行参数指定一段只读闭合地址区间，读操作允许访问该区间，但任何与该区间重叠的写或修改请求均直接原子失败；
3. **区间失效操作 `V`**：新增操作 `V`，将请求覆盖的所有块中当前存在于 Cache 的有效行置为无效。

### 运行方式与命令行参数

```console
./csim -s <s> -E <E> -b <b> -R <hex_low> <hex_high> -t <filename>
```

| 参数 | 说明 |
| --- | --- |
| `-s <s>` | 组索引位数（十进制整数，组数为 $2^s$） |
| `-E <E>` | 每组缓存行数 / 相联度（十进制整数） |
| `-b <b>` | 块内偏移位数（十进制整数，块大小为 $2^b$ 字节） |
| `-R <hex_low> <hex_high>` | 只读地址区间下界与上界（两个 64 位无符号十六进制数，表示闭区间 $[\text{hex\_low}, \text{hex\_high}]$，保证 $\text{hex\_low} \le \text{hex\_high}$） |
| `-t <filename>` | 输入的 trace 文件路径 |

以上 5 个参数均为必需参数，出现顺序不限。

### 输入格式

trace 文件每行格式为 `<op> <address>,<size>`，本次请求涉及的字节地址闭区间为 $[\text{address}, \text{address} + \text{size} - 1]$。

| 操作符 | 含义 |
| --- | --- |
| `I` | 指令加载，整行忽略（即使地址与只读区间重叠也不计失败） |
| `L` | 数据加载（允许跨越多个块，允许与只读区间重叠） |
| `S` | 数据存储（允许跨越多个块，禁止与只读区间重叠） |
| `M` | 数据修改（允许跨越多个块，禁止与只读区间重叠） |
| `V` | 区间失效（允许跨越多个块，允许与只读区间重叠） |

### 模拟规则

1. **只读地址区间判定（仅针对 `S` 与 `M`）**
   - 设本次请求字节区间为 $[\text{start}, \text{end}]$，其中 $\text{start} = \text{address}$，$\text{end} = \text{address} + \text{size} - 1$。
   - 若 $\text{start} \le \text{hex\_high}$ 且 $\text{end} \ge \text{hex\_low}$，则判定为与只读区间重叠：
     - 若操作为 `S` 或 `M`，整次请求立即原子失败：`fails` 加 1，不访问也不修改任何缓存行，不改变 `hits`、`misses`、`evictions`、`invalidations` 或 LRU 时间戳。
     - 对于 `M` 操作，即使只有最后一个字节与只读区间重叠，整个 `M` 请求也只计 1 次 `fails`，且其读阶段不会执行。
   - `L` 与 `V` 不受只读区间限制，即使重叠也正常执行。
2. **跨块拆分与访问顺序**
   - 请求覆盖的连续块号范围为 $[\text{first\_block}, \text{last\_block}]$，其中：
     $$\text{first\_block} = \text{start} \gg b, \qquad \text{last\_block} = \text{end} \gg b$$
   - **`L`、`S`**：按块号由低到高依次对每个块执行 1 次普通 LRU 缓存访问，每次访问独立统计 `hits`、`misses`、`evictions` 并更新 LRU 顺序。
   - **`M`**：通过只读区间检查后，先按块号由低到高对所有覆盖块执行一遍读访问（`L`），再按块号由低到高对所有覆盖块执行一遍写访问（`S`），两遍访问均独立统计并更新 LRU 顺序。
3. **区间失效操作 `V`**
   - 按块号由低到高检查覆盖范围内的每一个块：
     - 若该块在目标组中有效存在：将其有效位置为无效（`valid = 0`），`invalidations` 加 1；不更新 LRU 顺序，不增加 `hits`、`misses` 或 `evictions`。
     - 若该块不在 Cache 中：不做任何操作，不装入该块。
   - 后续访问缺失时，被 `V` 置为无效的槽位视为普通无效行，优先装填且不计 `evictions`。

### 输出格式

```text
hits:<hits> misses:<misses> evictions:<evictions> fails:<fails> invalidations:<invalidations>
```

---

## 第二题：L1 与 Victim Cache 联合模拟

### 任务描述

为组相联 L1 Cache 增加一个**全相联 Victim Cache（牺牲缓存）**。当 L1 组满发生逐出时，被逐出的块进入 Victim Cache；当 L1 缺失但目标块恰好留在 Victim Cache 中时，可直接从 Victim Cache 命中并与 L1 交换，避免访存缺失。

### 运行方式与命令行参数

```console
./csim -s <s> -E <E> -b <b> -v <V> -t <filename>
```

新增必需参数 `-v <V>`，表示 Victim Cache 的总行数（十进制整数，参数范围 $1 \le V \le 8$）。

### 输入格式

与通用约定一致，每行格式为 `<op> <address>,<size>`，操作类型为 `I`、`L`、`S`、`M`。本题保证单次请求不跨块。

### 模拟规则

L1 为 $2^s$ 组、每组 $E$ 路、块大小 $2^b$ 字节的组相联 Cache；Victim Cache（简称 VC）为容量 $V$ 行的全相联 Cache，存放完整块号 `block_no = address >> b`（可来自 L1 的任意组）。L1 与 VC 初始所有行均无效，各自按 LRU 策略维护替换顺序。

对单次读（`L`）或写（`S`）访问，设目标块号为 `block_no = address >> b`，L1 组号与标记按通用约定计算：

1. **L1 命中**
   - 若目标块在 L1 目标组中有效存在：`l1_hits` 加 1，更新该行在 L1 中的 LRU 顺序；不访问也不修改 VC。
2. **L1 缺失，但 VC 命中**
   - 若目标块不在 L1，但在 VC 中有效存在：`vc_hits` 加 1（不计入 `misses`），将该块从 VC 中移除（对应 VC 槽位变为空闲），并装入 L1 目标组：
     - 若 L1 目标组存在无效行：直接将目标块装入该无效行，并设为 L1 目标组最近使用的行；
     - 若 L1 目标组已满：按 LRU 选出 L1 目标组的牺牲行，`l1_evictions` 加 1；将该 L1 牺牲块（完整块号为 `(victim_tag << s) | index`）放入刚腾出的 VC 槽位，并将其设为 VC 中最近使用的行（不继承原命中行的 VC 时间戳，也不会触发 `vc_evictions`）；同时将本次访问的目标块写入 L1 的该槽位，并设为 L1 目标组最近使用的行。
3. **L1 与 VC 均缺失**
   - `misses` 加 1；
   - 若 L1 目标组存在无效行：直接将目标块装入该无效行，并设为 L1 目标组最近使用的行；不改动 VC。
   - 若 L1 目标组已满：按 LRU 选出 L1 目标组的牺牲行，`l1_evictions` 加 1：
     - 将该 L1 牺牲块（完整块号为 `(victim_tag << s) | index`）装入 VC：若 VC 存在无效行则直接装入；若 VC 已满则按 VC 的 LRU 逐出最久未使用的行，`vc_evictions` 加 1，再用该槽位装入 L1 牺牲块；新装入的 L1 牺牲块成为 VC 中最近使用的行。
     - 将本次访问的目标块装入 L1 的该槽位，并设为 L1 目标组最近使用的行。
4. **修改操作 `M`**
   - 先完整执行一次 `L`，再完整执行一次 `S`，两次分别计数。

### 输出格式

```text
l1_hits:<l1_hits> vc_hits:<vc_hits> misses:<misses> l1_evictions:<l1_evictions> vc_evictions:<vc_evictions>
```

---

## 第三题：双核 MSI 缓存一致性协议与总线统计

### 任务描述

实现一个 **2 核**多处理器数据 Cache 一致性模拟器，采用 **MSI 监听协议** 维护两个核心私有数据 Cache 之间的一致性，各核心内部采用 LRU 替换策略，并统计总线写回与监听失效次数。

### 运行方式与命令行参数

```console
./csim -s <s> -E <E> -b <b> -t <filename>
```

两个核心（编号 `0` 和 `1`）拥有相同规格的私有 Cache，均为 $2^s$ 组、每组 $E$ 路、块大小 $2^b$ 字节。每个缓存行维护标记 `tag`、LRU 时间戳 `timestamp` 与 MSI 状态 `state`：

- `M`（Modified）：已修改，当前核心独占且为脏数据；
- `S`（Shared）：共享，与主存一致，可能仅本核持有或两核同时持有；
- `I`（Invalid）：无效，不含有效数据。

初始时两核所有缓存行均处于 `I` 状态。

### 输入格式

trace 文件每行表示某个核心发起的一次访存，格式为：

```text
<core> <op> <address>,<size>
```

- `<core>`：发起访存的核心编号，取值为 `0` 或 `1`；
- `<op>`：`I`（忽略）、`L`（读）、`S`（写）、`M`（先读再写）；
- `<address>` 与 `<size>`：与通用约定一致，保证单次访问不跨块。

### 模拟规则

1. **命中、装填、替换与 LRU 维护**
   - 在目标核心 `core` 的对应组 `index` 中，存在 `state != 'I'` 且 `tag` 匹配的行即为**命中**；否则为**缺失**。
   - 发生缺失时为 `core` 分配缓存行：
     - 若目标组存在 `I` 状态行（包括初始无效行与此前被监听置为 `I` 的行），优先直接装填，不计逐出；
     - 若目标组中全部 $E$ 行均非 `I` 状态，则按 LRU 选择本核该组最久未使用的行进行替换，本核 `evictions` 加 1：
       - 若被替换行处于 `M` 状态，需要写回主存，全局总线 `writebacks` 加 1；
       - 若被替换行处于 `S` 状态，不写回主存，也不改变另一核的状态。
   - LRU 时间戳仅在本核主动读写（命中或缺失装填）某行时更新；另一核通过总线监听导致的状态迁移（`M -> S`、`M -> I`、`S -> I`）**不更新**被监听行的 LRU 时间戳，也**不计入**被监听核的 `hits`、`misses` 或 `evictions`。
2. **总线统计定义**
   - `writebacks`：运行期间向主存写回 `M` 状态块的总次数，包括：（1）某核满组替换时逐出 `M` 行；（2）某核的 `M` 行因另一核读/写缺失被监听降级为 `S` 或 `I` 时触发写回。若一次缺失同时发生了本地逐出 `M` 行与另一核监听写回 `M` 行，则两次写回分别计入（共加 2）。trace 结束后仍留在 Cache 中的 `M` 行不计入 `writebacks`。
   - `invalidations`：因总线监听导致另一核的有效行（`S` 或 `M`）被置为 `I` 的总次数。
3. **MSI 状态迁移规则**

   设当前核心 `core` 访问块 `(index, tag)`，另一核心为 `other = 1 - core`：

   | 本地操作与结果 | 本核原状态 | 另一核状态 | 本核新状态 | 另一核新状态 | 本核统计变化 | 全局总线统计变化 |
   | --- | --- | --- | --- | --- | --- | --- |
   | 读命中（`L`） | `M` / `S` | — | 保持不变 | 保持不变 | `hits++` | 无 |
   | 读缺失（`L`） | 不存在 / `I` | 不存在 / `I` | `S` | 保持不变 | `misses++`（满组则 `evictions++`） | 仅满组逐出 `M` 行时 `writebacks++` |
   | 读缺失（`L`） | 不存在 / `I` | `S` | `S` | `S` | `misses++`（满组则 `evictions++`） | 仅满组逐出 `M` 行时 `writebacks++` |
   | 读缺失（`L`） | 不存在 / `I` | `M` | `S` | `S` | `misses++`（满组则 `evictions++`） | `writebacks++`（满组逐出 `M` 行另 `+1`） |
   | 写命中（`S`） | `M` | 不存在 / `I` | `M` | 保持不变 | `hits++` | 无 |
   | 写命中（`S`） | `S` | 不存在 / `I` | `M` | 保持不变 | `hits++` | 无 |
   | 写命中（`S`） | `S` | `S` | `M` | `I` | `hits++` | `invalidations++` |
   | 写缺失（`S`） | 不存在 / `I` | 不存在 / `I` | `M` | 保持不变 | `misses++`（满组则 `evictions++`） | 仅满组逐出 `M` 行时 `writebacks++` |
   | 写缺失（`S`） | 不存在 / `I` | `S` | `M` | `I` | `misses++`（满组则 `evictions++`） | `invalidations++`（满组逐出 `M` 行另 `writebacks++`） |
   | 写缺失（`S`） | 不存在 / `I` | `M` | `M` | `I` | `misses++`（满组则 `evictions++`） | `writebacks++`、`invalidations++`（满组逐出 `M` 行 `writebacks` 另 `+1`） |

4. **修改操作 `M`**
   - 对 `<core>` 依次执行一次上述读操作与一次上述写操作，两次操作分别按表更新状态、LRU 时间戳与统计计数。

### 输出格式

处理完整个 trace 文件后，依次输出 Core0、Core1 及总线统计共 3 行：

```text
Core0: hits:<hits> misses:<misses> evictions:<evictions> stateM:<stateM> stateS:<stateS> stateI:<stateI>
Core1: hits:<hits> misses:<misses> evictions:<evictions> stateM:<stateM> stateS:<stateS> stateI:<stateI>
Bus: writebacks:<writebacks> invalidations:<invalidations>
```

其中每核的 `stateM`、`stateS`、`stateI` 为模拟结束时该核心私有 Cache 全部 $2^s \times E$ 个缓存行中处于 `M`、`S`、`I` 状态的行数（满足 $\text{stateM} + \text{stateS} + \text{stateI} = 2^s \times E$）。
