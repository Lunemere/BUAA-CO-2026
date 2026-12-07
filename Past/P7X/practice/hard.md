# P7X 综合高阶模拟题

以下四题为原创高阶模拟题，刻意避开 `easy.md`、`medium.md` 以及 2025 年 P7X 真题已覆盖的考点（单级写回与刷新、下一块预取、FIFO、跨块访存、只读/保留保护区间、区间失效、行锁定与预检、Victim Cache、双核 MSI、四核 MESI），补齐计算机组成原理存储层次其余核心考点：

1. **第一题**：L1 + L2 两级组相联写回缓存（Inclusive 反向失效与 Exclusive 块交换）
2. **第二题**：虚拟内存全链路模拟（带 ASID 的 TLB + 页表权限 + Shootdown + PIPT Cache）
3. **第三题**：四种写策略组合（WT/WB × WA/WNA）与合并式写缓冲区（含读转发、满冲刷与内存屏障）
4. **第四题**：高级硬件替换策略（Tree-PLRU / Clock 二次机会 / LFU）与非临时绕过访问 `N`

四题独立完成，均在课下 `csim.c` 基础上修改，不需要合并实现。

## 通用约定

- 除题目另有说明外，Cache（及多级/TLB）各行初始均无效。通用 Cache 参数范围为 $1\le s\le4$、$1\le E\le5$、$2\le b\le5$。
- trace 每行允许行首空格，地址、页号等十六进制数均为 64 位无符号十六进制数（可带或不带 `0x` 前缀），`size` 等计数为十进制正整数。保证输入合法，且单次数据访存不会发生 64 位无符号整数溢出。
- 除题目另有规定外，块号为 `block_no = address >> b`，组索引为 `(s == 0) ? 0ULL : (block_no & ((1ULL << s) - 1ULL))`，标记为 `block_no >> s`。
- `I` 表示指令加载，整行忽略，不产生任何统计变化或状态修改；`L` 表示读；`S` 表示写；`M` 表示先读再写（除非题目另有异常中断规定，否则两次分别执行并计数）。
- 不模拟块内的实际数据内容。发生缺失需要装填时，若目标组存在无效行则优先使用无效行；只有替换有效行才计一次对应层级的 `eviction`。
- 除题目另有规定外，采用 LRU 替换策略，每次实际读写命中或装填均使目标行成为所在组最近使用的行。
- 程序只需输出题目规定的统计结果，各计数初始为 0。输出中的尖括号表示对应数值，不输出尖括号本身。

---

## 第一题：L1 + L2 两级组相联写回缓存（Inclusive 与 Exclusive）

### 任务描述

实现一个由 **L1 数据 Cache** 与 **L2 统一 Cache** 组成的两级组相联写回缓存模拟器，通过命令行参数支持 **严格包容（`inclusive`）** 与 **严格排他（`exclusive`）** 两种多级包含策略，并准确统计跨级写回、主存写回及反向失效次数。

### 运行方式与命令行参数

```console
./csim -s1 <s1> -E1 <E1> -s2 <s2> -E2 <E2> -b <b> -m <mode> -t <filename>
```

| 参数 | 说明 |
| --- | --- |
| `-s1 <s1>` | L1 组索引位数（十进制整数，组数为 $2^{s_1}$） |
| `-E1 <E1>` | L1 每组相联度（十进制整数） |
| `-s2 <s2>` | L2 组索引位数（十进制整数，组数为 $2^{s_2}$） |
| `-E2 <E2>` | L2 每组相联度（十进制整数） |
| `-b <b>` | 块内偏移位数，L1 与 L2 共享同一块大小 $2^b$ 字节 |
| `-m <mode>` | 多级包含策略，保证为小写字符串 `inclusive` 或 `exclusive` |
| `-t <filename>` | 输入的 trace 文件路径 |

以上 7 个参数均为必需参数，出现顺序不限。参数保证满足 $1\le s_1\le s_2\le 4$、$1\le E_1, E_2\le 5$、$2\le b\le 5$，且 L2 总容量不小于 L1（$2^{s_2} E_2 \ge 2^{s_1} E_1$）

### 输入格式

trace 文件每行格式为 `<op> <address>,<size>`，保证单次访问不跨块。操作符含义：

- `I`：忽略；
- `L`：读操作；
- `S`：写操作；
- `M`：先执行一次 `L`，再执行一次 `S`。

### 模拟规则

#### 1. 块号映射与跨级查找

- L1 与 L2 均各自维护每个缓存行的 `valid`、`dirty`、`tag`、`timestamp`（以及便于跨级定位的完整块号 `block_no`，或利用 `(tag << s) | index` 还原）。
- 同一地址对应的全局块号为 `block_no = address >> b`：
  - 在 L1 中：$\text{idx}_1 = \text{block\_no} \ \& \ ((1\ll s_1) - 1)$，$\text{tag}_1 = \text{block\_no} \gg s_1$；
  - 在 L2 中：$\text{idx}_2 = \text{block\_no} \ \& \ ((1\ll s_2) - 1)$，$\text{tag}_2 = \text{block\_no} \gg s_2$。
- **重要**：L1 与 L2 组数不同，从一级逐出或下放块到另一级时，必须使用该块的完整 `block_no` 重新计算目标级的 `(index, tag)`，绝不可直接复用原级的 `index` 或 `tag`。
- L1 与 L2 各自维护独立的 LRU 全局时钟（或各自严格按本级访问更新 `timestamp`）。

#### 2. `inclusive` 模式规则

严格包容性保证：**L1 中任意有效块必同时有效存在于 L2 中**。处理顺序为先完成 L2 装填与可能触发的反向失效，再完成 L1 装填与可能触发的本地逐出。

1. **L1 命中**：
   - `l1_hits` 加 1，更新该行在 L1 中的 LRU 顺序；
   - 若为写操作（`S`），将该行在 L1 中的 `dirty` 置为 1；
   - 不访问也不修改 L2（L1 的写命中不透传修改 L2 的 `dirty` 与 LRU）。
2. **L1 缺失**：
   - `l1_misses` 加 1，随后查询 L2：
     - **L2 命中**：`l2_hits` 加 1，更新该行在 L2 中的 LRU 顺序，保持该行在 L2 中的 `dirty` 位不变；
     - **L2 缺失**：`l2_misses` 加 1，在 L2 目标组为目标块分配槽位：
       - 若 L2 目标组有无效行，直接选中（不计 `l2_evictions`）；
       - 若 L2 目标组已满，按 L2 LRU 选出牺牲块 $V_2$，`l2_evictions` 加 1，并执行**反向失效（Back-Invalidation）**：
         - 检查 $V_2$ 是否同时有效存在于 L1 中：
           - 若 $V_2$ 在 L1 中有效：`back_invalidations` 加 1，将 L1 中该行置为无效（不计 `l1_evictions`，也不修改 L1 的 LRU）；若 L1 中 $V_2$ 的 `dirty == 1` **或** L2 中 $V_2$ 的 `dirty == 1`，合并向主存写回一次，`mem_writebacks` 加 1；若两者均为 0 则不写回；
           - 若 $V_2$ 不在 L1 中：仅当 L2 中 $V_2$ 的 `dirty == 1` 时，`mem_writebacks` 加 1。
       - 将目标块装入 L2 选定槽位：`valid = 1`、`dirty = 0`，更新 L2 LRU。
   - **装入 L1**：在 L1 目标组中寻找槽位：
     - 若存在无效行（包含刚刚因反向失效在 L1 中被置为无效的槽位），直接装入；
     - 若 L1 目标组已满，按 L1 LRU 选出牺牲块 $V_1$，`l1_evictions` 加 1：
       - 若 $V_1$ 在 L1 中 `dirty == 1`：`l1_writebacks` 加 1；由严格包容性保证 $V_1$ 此时必有效存在于 L2 中，找到 L2 中的 $V_1$ 行，将其 `dirty` 置为 1 并更新其在 L2 中的 LRU 顺序（此次写回不计 `l2_hits` 或 `l2_misses`）；
       - 若 $V_1$ 在 L1 中 `dirty == 0`：直接丢弃，不修改 L2 的 `dirty` 与 LRU。
     - 将目标块填入 L1 槽位：`valid = 1`，若是读操作（`L`）则 `dirty = 0`，若是写操作（`S`）则 `dirty = 1`，并更新 L1 LRU。

#### 3. `exclusive` 模式规则

严格排他性保证：**任意块至多只存在于 L1 或 L2 之一，不会同时出现在两级中**。该模式下 `back_invalidations` 恒为 0。

1. **L1 命中**：
   - `l1_hits` 加 1，更新该行在 L1 中的 LRU 顺序；
   - 若为写操作（`S`），将该行在 L1 中的 `dirty` 置为 1；
   - 不访问也不修改 L2。
2. **L1 缺失**：
   - `l1_misses` 加 1，随后查询 L2：
     - **L2 命中**：`l2_hits` 加 1，记录该块在 L2 中的脏位 `orig_dirty = l2_line->dirty`，随即将该块从 L2 中移除（置 `valid = 0`，腾出该槽位）；
     - **L2 缺失**：`l2_misses` 加 1，记 `orig_dirty = 0`。
   - **装入 L1 与下放（Victim Demotion）**：在 L1 目标组中寻找槽位：
     - 若存在无效行，直接选中（不发生 L1 逐出，也不操作 L2）；
     - 若 L1 目标组已满，按 L1 LRU 选出牺牲块 $V_1$，`l1_evictions` 加 1：
       - 若 $V_1$ 在 L1 中 `dirty == 1`：`l1_writebacks` 加 1；
       - 无论 $V_1$ 是否为脏，都需要将 $V_1$ **下放装入 L2**（在 $V_1$ 对应的 L2 目标组中查找无效行——注意其中可能包含刚因 L2 命中移除目标块而腾出的槽位；若 L2 目标组已满，按 L2 LRU 选出牺牲块 $V_2$，`l2_evictions` 加 1，若 $V_2$ 在 L2 中 `dirty == 1` 则 `mem_writebacks` 加 1）；将 $V_1$ 填入 L2 槽位，**继承 $V_1$ 在 L1 中的 `dirty` 位**，并更新 L2 LRU。
     - 将目标块填入 L1 槽位：`valid = 1`，若是写操作（`S`）则 `dirty = 1`，若是读操作（`L`）则 `dirty = orig_dirty`（保留从 L2 迁回时的脏状态），并更新 L1 LRU。

#### 4. 结束状态

trace 结束后，不自动刷回两级 Cache 中的剩余脏块。

### 输出格式

```text
l1_hits:<l1_hits> l1_misses:<l1_misses> l1_evictions:<l1_evictions> l2_hits:<l2_hits> l2_misses:<l2_misses> l2_evictions:<l2_evictions> l1_writebacks:<l1_writebacks> mem_writebacks:<mem_writebacks> back_invalidations:<back_invalidations>
```

---

## 第二题：虚拟内存全链路模拟（TLB + 页表权限 + Shootdown + PIPT Cache）

### 任务描述

实现一个完整的 **虚拟地址翻译与物理地址 Cache** 联合模拟器。系统支持多进程上下文切换（TLB 表项携带进程标识 ASID/PID）、按页映射增删与 TLB Shootdown、读写权限检查，以及物理索引物理标记（PIPT）的数据 Cache。

### 运行方式与命令行参数

```console
./csim -st <st> -Et <Et> -p <p> -s <s> -E <E> -b <b> -t <filename>
```

| 参数 | 说明 |
| --- | --- |
| `-st <st>` | TLB 组索引位数（$0 \le st \le 4$；当 $st = 0$ 时表示全相联 TLB，共 1 组） |
| `-Et <Et>` | TLB 每组路数（$1 \le Et \le 8$） |
| `-p <p>` | 页内偏移位数（页面大小为 $2^p$ 字节，保证 $4 \le p \le 12$ 且 $p \ge b$） |
| `-s <s>` | PIPT Cache 组索引位数（$1 \le s \le 4$） |
| `-E <E>` | PIPT Cache 每组路数（$1 \le E \le 5$） |
| `-b <b>` | PIPT Cache 块内偏移位数（$2 \le b \le 5$） |
| `-t <filename>` | 输入的 trace 文件路径 |

以上 7 个参数均为必需参数，出现顺序不限。

### 初始状态与规格约束

- 初始当前活跃进程号 `cur_pid = 0`。
- 保证输入中的 `pid` 满足 $0 \le \text{pid} < 16$，任意时刻有效页表项总数不超过 1024 条。
- 初始时页表为空，TLB 所有表项均无效，PIPT Cache 所有缓存行均无效。

### 输入格式

trace 文件每行可能是控制指令或访存指令：

| 行格式 | 含义 |
| --- | --- |
| `C <pid>` | 上下文切换，将当前活跃进程切换为 `<pid>`（不清空 TLB） |
| `A <pid> <vpn_hex> <ppn_hex> <perm>` | 为进程 `<pid>` 建立或更新虚拟页号 `<vpn_hex>` 到物理页号 `<ppn_hex>` 的映射，权限 `<perm>` 为 `R`（只读）或 `W`（可读写） |
| `D <pid> <vpn_hex>` | 解除进程 `<pid>` 的虚拟页号 `<vpn_hex>` 映射 |
| `I <vaddr>,<size>` | 指令加载，整行忽略 |
| `L <vaddr>,<size>` | 当前进程 `cur_pid` 读虚拟地址 `<vaddr>`（保证不跨页且不跨 Cache 块） |
| `S <vaddr>,<size>` | 当前进程 `cur_pid` 写虚拟地址 `<vaddr>`（保证不跨页且不跨 Cache 块） |
| `M <vaddr>,<size>` | 当前进程 `cur_pid` 先读再写虚拟地址 `<vaddr>`（保证不跨页且不跨 Cache 块） |

其中 `<vpn_hex>`、`<ppn_hex>`、`<vaddr>` 均为 64 位无符号十六进制数（可带或不带 `0x`）。

### 模拟规则

#### 1. 控制指令（不触发访存统计）

- **`C <pid>`**：将 `cur_pid` 设为 `<pid>`。因为 TLB 表项携带 `pid`（ASID），上下文切换**不刷新** TLB，也不修改任何计数。
- **`A <pid> <vpn> <ppn> <perm>`**：
  - 在页表中查找 `(pid, vpn)`：若已存在则将其更新为新的 `(ppn, perm)`，否则新增一条有效页表项。
  - 在 TLB 中按 `vpn` 的组索引查找 `valid && entry.pid == pid && entry.tag == t_tag`：若存在，将其置为无效（`valid = 0`）并使 `tlb_shootdowns` 加 1。
- **`D <pid> <vpn>`**：
  - 若页表中存在 `(pid, vpn)`，将其删除（置为无效）。
  - 在 TLB 中查找 `valid && entry.pid == pid && entry.tag == t_tag`：若存在，将其置为无效（`valid = 0`）并使 `tlb_shootdowns` 加 1。
  - `A` 和 `D` 均不修改 PIPT Cache 的内容与统计。

#### 2. 单次访存流程（针对 `L` 与 `S`）

对当前活跃进程 `cur_pid` 访问虚拟地址 `vaddr`：

1. **地址拆分**：
   $$\text{vpn} = \text{vaddr} \gg p, \qquad \text{page\_offset} = \text{vaddr} \ \& \ ((1\text{ULL} \ll p) - 1)$$
   TLB 映射为：
   $$t\_\text{idx} = (st == 0) \ ? \ 0 : (\text{vpn} \ \& \ ((1\text{ULL} \ll st) - 1)), \qquad t\_\text{tag} = \text{vpn} \gg st$$
2. **TLB 查询与装填**：
   - 在 TLB 第 `t_idx` 组中查找 `valid && pid == cur_pid && tag == t_tag` 的表项：
     - **TLB 命中**：`tlb_hits` 加 1，更新该项在 TLB 中的 LRU 时间戳，取出其 `ppn` 与 `perm`。
     - **TLB 缺失**：`tlb_misses` 加 1，随后查询页表 `(cur_pid, vpn)`：
       - 若页表中无有效映射：`page_faults` 加 1，**立即中止本次访存**（不装填 TLB，不计 `tlb_evictions`，不访问 Cache）；
       - 若页表中有有效映射：取出 `(ppn, perm)` 并装入 TLB 第 `t_idx` 组（若有无效行优先使用；若组满则按 TLB LRU 替换最久未使用项并使 `tlb_evictions` 加 1），写入 `valid = 1, pid = cur_pid, tag = t_tag, ppn, perm` 并更新 TLB LRU。
3. **权限检查**：
   - 若操作为写（`S`）且该页权限 `perm == 'R'`：
     - `perm_faults` 加 1，**立即中止本次访存**，不访问 PIPT Cache。
     - 注意：若第 2 步刚刚因 TLB 缺失而把该只读映射装入了 TLB，该 TLB 表项**保留**在 TLB 中（不回滚）。
   - 读操作（`L`）对 `R` 和 `W` 权限均允许通过；写操作（`S`）对 `W` 权限允许通过。
4. **PIPT Cache 访问**：
   - 合成物理地址：
     $$\text{paddr} = (\text{ppn} \ll p) \ | \ \text{page\_offset}$$
   - 计算物理块号 `block_no = paddr >> b`、Cache 组索引 `index = block_no & ((1ULL << s) - 1)`、物理标记 `tag = block_no >> s`。
   - 按标准组相联 LRU Cache 规则访问（命中计 `hits++`、缺失计 `misses++`、满组替换计 `evictions++` 并更新 Cache LRU）。

#### 3. 修改操作 `M`

- 先按上述流程执行一次读（`L`）；
- 若读阶段触发了 `page_faults`（未映射页），整条 `M` 操作**立即终止**，不再执行写阶段（避免重复触发 `page_faults` 与 `tlb_misses`）；
- 若读阶段未发生缺页（即便发生 TLB 缺失并完成了映射装填，进而访问 Cache），随后再按上述流程执行一次写（`S`）（若页权限为 `R`，此时写阶段将命中刚装入的 TLB 并触发一次 `perm_faults`）。

### 输出格式

```text
TLB: hits:<tlb_hits> misses:<tlb_misses> evictions:<tlb_evictions> shootdowns:<tlb_shootdowns>
Faults: page_faults:<page_faults> perm_faults:<perm_faults>
Cache: hits:<cache_hits> misses:<cache_misses> evictions:<cache_evictions>
```

---

## 第三题：写策略组合（WT/WB × WA/WNA）与合并式写缓冲区

### 任务描述

实现一个支持 **写策略正交配置**（写回 `wb` / 写直达 `wt` × 写分配 `wa` / 非写分配 `wna`）的组相联 Cache，并配套一个深度为 $W$ 的 **FIFO 合并式写缓冲区（Coalescing Write Buffer）**，模拟写合并、缺失读转发、满队列逐出冲刷以及显式内存屏障刷新。

### 运行方式与命令行参数

```console
./csim -s <s> -E <E> -b <b> -wp <wb|wt> -ap <wa|wna> -w <W> -t <filename>
```

| 参数 | 说明 |
| --- | --- |
| `-s <s>` | 组索引位数（$1\le s\le 4$） |
| `-E <E>` | 每组路数（$1\le E\le 5$） |
| `-b <b>` | 块内偏移位数（$2\le b\le 5$） |
| `-wp <policy>` | 写命中/更新策略，保证为 `wb`（Write-Back）或 `wt`（Write-Through） |
| `-ap <policy>` | 写缺失分配策略，保证为 `wa`（Write-Allocate）或 `wna`（Write-No-Allocate） |
| `-w <W>` | 写缓冲区容量（最大可缓存块数，十进制整数，$1\le W\le 8$） |
| `-t <filename>` | 输入的 trace 文件路径 |

以上 7 个参数均为必需参数，出现顺序不限。

### 输入格式

trace 文件每行格式为 `<op> <address>,<size>`（允许行首空格），单次访存保证不跨块：

- `I`：忽略；
- `L`：读；
- `S`：写；
- `M`：先执行一次 `L`，再执行一次 `S`；
- `B`：内存屏障（Memory Barrier），忽略 `<address>` 和 `<size>`，强制排空写缓冲区。

### 模拟规则

#### 1. 合并式写缓冲区机制（Write Buffer）

写缓冲区是一个最多容纳 $W$ 个块号（`block_no`）的 FIFO 队列，初始为空。定义入队操作 `wb_enqueue(q)` 如下：

1. **写合并（Coalescing）**：检查块号 `q` 是否已存在于当前写缓冲区中：
   - 若存在：`wb_merges` 加 1，直接返回，**不改变**该条目在 FIFO 队列中的位置，也不占用新槽位；
2. **满队列逐出（Drain）**：若 `q` 不在写缓冲区中且当前缓冲区已有 $W$ 个条目：
   - 弹出队首最老的条目，将其写入主存：`mem_writes` 加 1，`wb_full_drains` 加 1；
3. **插入队尾**：将 `q` 放入写缓冲区队尾。

#### 2. 读操作 `L`（设目标块号为 `q`）

1. 在 Cache 中按 `(index, tag)` 查找：
   - **命中**：`hits` 加 1，更新 LRU 顺序；不访问写缓冲区或主存。
   - **缺失**：`misses` 加 1，首先检查 `q` 是否在写缓冲区中（**读转发 Read Forwarding**）：
     - 若 `q` 在写缓冲区中：`wb_forwards` 加 1，不触发主存读，也不从写缓冲区移除 `q`；
     - 若 `q` 不在写缓冲区中：`mem_reads` 加 1（从主存读取该块）。
     - 随后在 Cache 目标组中为 `q` 分配槽位：
       - 若存在无效行直接装入；
       - 若组满按 LRU 选出牺牲行 $V$，`evictions` 加 1；若在 `wb` 策略下 $V$ 的 `dirty == 1`，调用 `wb_enqueue(V.block_no)`（写回脏块进入写缓冲区）；
       - 将 `q` 装入该槽位，置 `dirty = 0`，更新 LRU 顺序。

#### 3. 写操作 `S`（设目标块号为 `q`）

1. 在 Cache 中按 `(index, tag)` 查找：
   - **写命中**：`hits` 加 1，更新 LRU 顺序：
     - 若为 `wb`：将该行 `dirty` 置为 1（不访问写缓冲区）；
     - 若为 `wt`：保持该行 `dirty = 0`，并调用 `wb_enqueue(q)` 将本次写直达提交至写缓冲区。
   - **写缺失**：`misses` 加 1：
     - 若为 **`wa`（Write-Allocate）**：
       1. 首先获取该块数据：检查 `q` 是否在写缓冲区中，若在则 `wb_forwards` 加 1，否则 `mem_reads` 加 1；
       2. 在 Cache 目标组中分配槽位：若有无效行直接装入；若组满按 LRU 选出牺牲行 $V$，`evictions` 加 1，若 `V.dirty == 1` 则调用 `wb_enqueue(V.block_no)`；
       3. 将 `q` 装入该槽位并更新 LRU 顺序：
          - 若为 `wb`：置该行 `dirty = 1`；
          - 若为 `wt`：置该行 `dirty = 0`，并调用 `wb_enqueue(q)`。
     - 若为 **`wna`（Write-No-Allocate）**：
       - **不**装入 Cache，**不**触发 `evictions`，**不**修改 Cache 的 LRU，**不**增加 `mem_reads`；
       - 直接调用 `wb_enqueue(q)`（无论是 `wb` 还是 `wt`，绕过 Cache 的写缺失均通过写缓冲区送往主存）。

#### 4. 内存屏障 `B` 与结束状态

- **`B`**：若当前写缓冲区有 $k$ 个条目（$0 \le k \le W$），将这 $k$ 个条目按 FIFO 顺序全部写出主存：`mem_writes += k`，清空写缓冲区。`B` 不改变 `wb_full_drains`、`hits`、`misses` 或 `evictions`。
- trace 结束后，**不**自动清空写缓冲区中剩余条目，也**不**自动写回 Cache 中仍为 `dirty == 1` 的行。

### 输出格式

```text
hits:<hits> misses:<misses> evictions:<evictions> mem_reads:<mem_reads> mem_writes:<mem_writes> wb_merges:<wb_merges> wb_forwards:<wb_forwards> wb_full_drains:<wb_full_drains>
```

---

## 第四题：高级硬件替换策略（Tree-PLRU / Clock / LFU）与非临时绕过访问 `N`

### 任务描述

在组相联 Cache 模拟器基础上，实现三种工业界及教材中常见的高级硬件替换策略：**二叉树伪 LRU（`plru`）**、**时钟二次机会（`clock`）** 与 **最不经常使用（`lfu`）**，并新增流式计算常见的 **非临时绕过访问（Non-Temporal Bypass）操作 `N`**。

### 运行方式与命令行参数

```console
./csim -s <s> -E <E> -b <b> -p <policy> -t <filename>
```

| 参数 | 说明 |
| --- | --- |
| `-s <s>` | 组索引位数（$1\le s\le 4$） |
| `-E <E>` | 每组路数：当 `policy` 为 `plru` 时保证 $E \in \{2, 4, 8\}$；为 `clock` 或 `lfu` 时保证 $1\le E\le 8$ |
| `-b <b>` | 块内偏移位数（$2\le b\le 5$） |
| `-p <policy>` | 替换策略，保证为小写字符串 `plru`、`clock` 或 `lfu` |
| `-t <filename>` | 输入的 trace 文件路径 |

以上 5 个参数均为必需参数，出现顺序不限。

### 输入格式

trace 文件每行格式为 `<op> <address>,<size>`（允许行首空格），单次访问保证不跨块：

- `I`：忽略；
- `L`：读；
- `S`：写；
- `M`：先执行一次 `L`，再执行一次 `S`；
- `N`：非临时绕过访问（Non-Temporal Access）。

### 模拟规则

#### 1. 非临时绕过访问 `N`

- 计算目标块的 `(index, tag)`，在目标组中查找有效行：
  - **若命中**：`bypass_hits` 加 1（不计入 `hits`），且**绝对不更新**任何替换元数据（不翻转 PLRU 树位、不设置 Clock `ref` 位、不移动 `hand`、不递增 LFU 的 `freq` 或 `timestamp`）；
  - **若缺失**：`bypass_misses` 加 1（不计入 `misses`），**不装填** Cache，不触发 `evictions`，不修改任何替换元数据。

#### 2. 无效行优先规则（三种策略通用）

- 当 `L` 或 `S` 发生缺失时，若目标组中存在无效行（`valid == 0`），**必须优先选择路号 `way` 最小（即下标 $0, 1, \dots, E-1$ 中最靠前）的无效行**进行装填，不产生 `evictions`。只有全组 $E$ 路均有效时，才按指定策略选择牺牲路。

#### 3. 策略一：`plru`（Binary Tree Pseudo-LRU）

- 设 $E = 2^k$（$k \in \{1, 2, 3\}$）。每组维护一棵 1-indexed 满二叉树节点数组 `tree[1 .. E-1]`（共 $E - 1$ 个比特，初始全为 `0`）。
  - 节点 `tree[u] == 0` 表示“**左子树**是更久未使用的方向（下一次淘汰优先走左子树 `2*u`）”；
  - 节点 `tree[u] == 1` 表示“**右子树**是更久未使用的方向（下一次淘汰优先走右子树 `2*u + 1`）”。
- **路径更新操作 `plru_update(set, way)`**（在路 `way` 命中或装填后调用）：
  - 从树根 `u = 1` 开始，从高位到低位遍历 `level = k - 1` 降至 `0`：
    - 取当前分支方向 `dir = (way >> level) & 1`（`0` 表示进入左子树，`1` 表示进入右子树）；
    - 将当前节点的指向反转远离刚刚访问的子树：`tree[u] = 1 - dir`；
    - 向下移动：`u = 2 * u + dir`。
- **牺牲路选择（组满缺失时）**：
  - 从树根 `u = 1` 开始，循环 `k` 步（`level = 0` 到 `k - 1`），顺着 `tree[u]` 的指向向下走：
    - `dir = tree[u]`；
    - `way = (way << 1) | dir`；
    - `u = 2 * u + dir`。
  - 得到的 `way`（$0 \le \text{way} < E$）即为牺牲路，`evictions` 加 1，将新块装入该路后，立即调用 `plru_update(set, way)`。

#### 4. 策略二：`clock`（二次机会算法）

- 每组维护一个扫描指针 `hand`（初始为 `0`），每路缓存行维护一个引用位 `ref`（初始为 `0`）。
- **命中时**：将命中行的 `ref` 置为 `1`，**不移动** `hand`。
- **缺失且有无效行时**：选中路号最小的无效行装入，置该行 `ref = 1`，**不移动** `hand`。
- **组满缺失时**：从当前 `hand` 所指路开始循环扫描：
  - 若 `set[hand].ref == 1`：给予二次机会，置 `set[hand].ref = 0`，并令 `hand = (hand + 1) % E`，继续扫描；
  - 若 `set[hand].ref == 0`：选中当前 `hand` 作为牺牲路（`evictions` 加 1），将新块装入该路并置 `ref = 1`，随后将 `hand` 推进到下一位置：`hand = (hand + 1) % E`，结束扫描。

#### 5. 策略三：`lfu`（最不经常使用 + LRU 打破平局）

- 每行维护访问频次 `freq`（初始为 `0`）与最后访问时间戳 `timestamp`（初始为 `0`）。
- **命中时**：`line->freq++`，`line->timestamp = ++cache->clock`。
- **缺失且有无效行时**：选中路号最小的无效行装入，置 `freq = 1`、`timestamp = ++cache->clock`。
- **组满缺失时**：在全组 $E$ 路中选出 **`freq` 最小** 的行作为牺牲行；若有多行 `freq` 同为最小，选择其中 **`timestamp` 最小**（即最久未被访问）的行作为牺牲行。`evictions` 加 1，将新块装入该行，并重置 `freq = 1`、`timestamp = ++cache->clock`（不继承旧块的频次）。

### 输出格式

```text
hits:<hits> misses:<misses> evictions:<evictions> bypass_hits:<bypass_hits> bypass_misses:<bypass_misses>
```
