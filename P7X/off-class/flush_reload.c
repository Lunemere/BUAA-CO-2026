/*
 * P7X 课下题：Flush + Reload（简化版 Spectre 攻击）
 * 在不同规格的 cache 上推测受害地址处一个字节的值。
 *
 * 依据指导书给出的模型重新推导，只用 libcsim.h 里的接口：
 *   - cache 是 2^s 组、每组 E 路、行大小 B = 2^b 字节的组相联 cache，替换策略 LRU；
 *   - 探测数组 A 从 RELOAD_BASE 开始，受害值是 1 个字节，所以候选值就是 0 ~ 255；
 *     第 v 个候选独占第 v 行，地址为 RELOAD_BASE + v * B；
 *   - access_addr() 返回访问时延 TIME_HIT / TIME_MISS / TIME_EVICT，
 *     preform_predict_access() 代替攻击者写不出来的那次“瞬态访问”，
 *     作用是把受害值对应的那一行装入 cache（调用次数有上限）。
 *
 * 于是三个步骤是：
 *   Flush  —— 让 A 的 256 行都不在 cache 里；
 *   Access —— preform_predict_access()，cache 里只会多出受害行；
 *   Reload —— 遍历 A，访问时延为 TIME_HIT 的那一行，其行号就是受害值。
 *
 * 题目真正的难点在 Flush：库里并没有 clflush 这样的“无效化”指令，
 * 只能靠我们自己制造冲突，用 LRU 把 cache 洗空。
 */

#include "libcsim.h"

#include <stdio.h>

/* 受害值是一字节，候选值 0 ~ 255，共 256 个候选 cache 行 */
#define CAND_NUM 256

static void print_answer(int answer) {
    printf("%d\n", answer);
}

/* 访问 addr，判断这一行是否在 cache 中（在的话时延最短） */
static int in_cache(size_t addr) {
    return access_addr(addr) == TIME_HIT;
}

int main() {
    struct cache_config_t config;
    init_cache(&config, FLUSH_RELOAD);

    const size_t line_size = (size_t)1 << config.block_bit; /* 一行 B 字节 */
    const size_t set_num = (size_t)1 << config.index_bit;   /* 组数 K */
    const size_t ways = config.way_count;                   /* 每组 E 路 */
    const size_t total = set_num * ways;                    /* 总行数 N = K * E */

    /*
     * 一个地址的行号是 addr / B，组号是行号 mod K。所以 A 的第 v 个候选
     * 落在行 v、组 v mod K，每个组里有 256 / K 个候选。
     *
     * 一次 Access 之后，受害行 V 是它所在组的 MRU。接着 Reload 时每访问
     * 一个同组的其它行，就会逐出该组最久未用的一行；V 是最新的，要等该组
     * 里装入 E 个“别的行”才会被逐出。也就是说一批里每组最多能放 E 个候选，
     * 一批最多覆盖 K * E = N 个候选。
     *
     * 当 N 小于 256 时，一批探测不完，必须分成 256 / N 批，每批重新
     * Flush + Access 一次。题目保证 N 整除 256 或者大于 256，故恰好分批，
     * 而且批数正好等于库里允许调用 preform_predict_access 的次数。
     */
    const size_t batch = total < CAND_NUM ? total : CAND_NUM;
    const size_t rounds = CAND_NUM / batch;

    /*
     * Flush 要逐出的行不能取自 A 本身：没有 clflush 时，cache 行只能被“换掉”
     * 而不能被“无效化”，如果拿 A 的行去洗 cache，洗完之后这些行自己就留在
     * cache 里，Reload 时会一起命中，分不清哪一行才是受害行。
     * 所以把紧接在 256 个候选行之后的一段地址当作逐出区，行号从 256 开始。
     */
    const size_t evict_first_line = CAND_NUM;

    int answer = -1;

    for (size_t round = 0; round < rounds && answer < 0; round++) {
        const size_t first = round * batch; /* 本批第一个候选的行号 */

        /* ---- 1. Flush：把 cache 洗空 ----
         * 对第 n 组，依次访问行号 256 + n + m * K（m = 0 ~ E-1）：
         * 它们的组号都是 (256 + n + m * K) mod K = n，且互不相同，
         * 一个 E 路组连续装进 E 个新行后，它原有的 E 行就全被 LRU 逐出了。 */
        for (size_t n = 0; n < set_num; n++) {
            for (size_t m = 0; m < ways; m++) {
                size_t line = evict_first_line + n + m * set_num;
                access_addr(RELOAD_BASE + line * line_size);
            }
        }

        /* ---- 2. Access：受害值对应的那一行被装入 cache ---- */
        preform_predict_access();

        /* ---- 3. Reload：本批候选里命中时延最短的那一行就是受害值 ---- */
        for (size_t v = first; v < first + batch; v++) {
            if (in_cache(RELOAD_BASE + v * line_size)) {
                answer = (int)v;
                break;
            }
        }
    }

    print_answer(answer);

    free_cache();
    return 0;
}
