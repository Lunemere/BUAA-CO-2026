#include <stdio.h>
#include <stdlib.h>
#include <string.h>

void usage() {
    printf("Usage: ./csim -s <num> -E <num> -b <num> -t <file>\n");
    printf("Options:\n");
    printf("  -s <num>   Number of set index bits.\n");
    printf("  -E <num>   Number of lines per set.\n");
    printf("  -b <num>   Number of block offset bits.\n");
    printf("  -t <file>  Trace file.\n");
    printf("\n");
    printf("Examples:\n"); 
    printf("  linux>  ./csim -s 4 -E 1 -b 4 -t traces/yi.trace\n");
    printf("  linux>  gcc -O2 -Wall -Wextra csim.c -o csim\n");
    printf("Debug:\n");
    printf("  linux>  gcc -g -O0 -Wall -Wextra csim.c -o csim\n");
    printf("  linux>  gdb -tui --args ./csim -s 1 -E 1 -b 2 -t traces/yi.trace");
}

int parse_cmd(int args, char **argv, int *s, int *E, int *b, char *filename) {
    int flag[4] = {0};

    for (int i = 1; i < args; i++) {
        if (strcmp(argv[i], "-s") == 0 && i + 1 < args) {
            sscanf(argv[++i], "%d", s);
            flag[0] = 1;
        } else if (strcmp(argv[i], "-E") == 0 && i + 1 < args) {
            sscanf(argv[++i], "%d", E);
            flag[1] = 1;
        } else if (strcmp(argv[i], "-b") == 0 && i + 1 < args) {
            sscanf(argv[++i], "%d", b);
            flag[2] = 1;
        } else if (strcmp(argv[i], "-t") == 0 && i + 1 < args) {
            sscanf(argv[++i], "%1023s", filename);
            flag[3] = 1;
        }
    }
    for (int i = 0; i < 4; i++) {
        if (!flag[i]) {
            printf("./csim: Missing required command line argument\n");
            usage();
            return 1;
        }
    }
    return 0;
}

void printSummary(int hits, int misses, int evictions, int prefetches,
                int prefetch_evictions, int useful, int wasted) {
    printf("hits:%d misses:%d evictions:%d prefetches:%d prefetch_evictions:%d useful:%d wasted:%d\n", hits, misses,
            evictions, prefetches, prefetch_evictions, useful, wasted);
}

int readline(FILE *trace, char *op, unsigned long long *address, int *request_length) {
    char str[256];
    while (fgets(str, sizeof(str), trace) != NULL) {
        if (sscanf(str, " %c %llx,%d", op, address, request_length) == 3) {
            return 0;
        }
    }
    return -1;
}

typedef struct {
    int valid;
    unsigned long long tag;
    unsigned long long timestamp;
    int prefetched;
    // 课上需要新属性（如 int pin; / int dirty; / char state;）直接加在这里
} CacheLine;

typedef struct {
    int s, E, b;
    unsigned long long clock;
    int hits, misses, evictions;
    int prefetches, wasted, prefetch_evictions, useful;
    CacheLine *lines; // 一维连续数组，第 index 组起始位置为 &lines[index * E]
} Cache;

void cache_init(Cache *c, int s, int E, int b) {
    memset(c, 0, sizeof(Cache));
    c->s = s;
    c->E = E;
    c->b = b;
    c -> prefetches = 0;
    c -> wasted = 0;
    c -> prefetch_evictions = 0;
    c -> useful = 0;
    c->lines = (CacheLine *)calloc((1ULL << s) * E, sizeof(CacheLine));
}

void cache_free(Cache *c) {
    free(c->lines);
}

CacheLine *get_set(Cache *c, unsigned long long index) {
    return &c->lines[index * c->E];
}

// 纯查找，不改时钟和统计（多核监听 / 解锁 / 预检都直接用它）
CacheLine *find_line(Cache *c, unsigned long long index, unsigned long long tag) {
    CacheLine *set = get_set(c, index);
    for (int i = 0; i < c->E; i++) {
        if (set[i].valid && set[i].tag == tag) {
            return &set[i];
        }
    }
    return NULL;
}

CacheLine *find_empty(Cache *c, unsigned long long index) {
    CacheLine *set = get_set(c, index);
    for (int i = 0; i < c->E; i++) {
        if (!set[i].valid) {
            return &set[i];
        }
    }
    return NULL;
}

// 找 LRU 牺牲行；若无可逐出行（如全组锁定）返回 NULL
CacheLine *find_victim(Cache *c, unsigned long long index) {
    CacheLine *set = get_set(c, index);
    CacheLine *victim = NULL;
    for (int i = 0; i < c->E; i++) {
        // 锁定题只需加一行：if (set[i].pin) continue;
        if (victim == NULL || set[i].timestamp < victim->timestamp) {
            victim = &set[i];
        }
    }
    return victim;
}

// 访问单个块（block_no = addr >> b），返回命中/装填后的行指针；失败返回 NULL
CacheLine *access_block(Cache *c, unsigned long long block_no, int is_write) {
    (void)is_write;
    unsigned long long index = (c->s == 0) ? 0ULL : (block_no & ((1ULL << c->s) - 1ULL));
    unsigned long long tag = block_no >> c->s;

    CacheLine *line = find_line(c, index, tag);
    if (line) {
        line->timestamp = ++c->clock;
        c->hits++;
        if (line -> prefetched) {
            c -> useful++;
        }
        line -> prefetched = 0;
        return line;
    }

    CacheLine *slot = find_empty(c, index);
    if (!slot) {
        slot = find_victim(c, index);
        if (!slot) {
            return NULL; // 无空行且无可逐出行
        }
        if (slot -> prefetched) {
            c -> wasted++;
        }
        c->evictions++;
    }

    c->misses++;
    slot->valid = 1;
    slot->tag = tag;
    slot->timestamp = ++c->clock;
    slot -> prefetched = 0;

    if (is_write == 0) {
        unsigned long long prefetch_index = (c->s == 0) ? 0ULL : ((block_no + 1) & ((1ULL << c->s) - 1ULL));
        unsigned long long prefetch_tag = (block_no + 1) >> c->s;
        CacheLine *prefetch_line = find_line(c, prefetch_index, prefetch_tag);
        if (prefetch_line) {
            return slot;
        }
        CacheLine *prefetch = find_empty(c, prefetch_index);
        if (!prefetch) {
            prefetch = find_victim(c, prefetch_index);
            if (!prefetch) {
                return slot;
            }
            if (prefetch -> prefetched) {
                c -> wasted++;
            }
            c -> prefetch_evictions++;
        }
        prefetch -> tag = prefetch_tag;
        prefetch -> timestamp = ++c -> clock;
        prefetch -> prefetched = 1;
        prefetch -> valid = 1;
        c -> prefetches++;
    }
    return slot;
}

void handle_request(Cache *c, char op, unsigned long long address, int size) {
    (void)size;
    if (op == 'I') return;

    unsigned long long block_no = address >> c->b;
    if (op == 'L') {
        access_block(c, block_no, 0);
    } else if (op == 'S') {
        access_block(c, block_no, 1);
    } else if (op == 'M') {
        access_block(c, block_no, 0);
        access_block(c, block_no, 1);
    }
}

int main(int args, char **argv) {
    int s, E, b;
    char filename[1024];
    if (parse_cmd(args, argv, &s, &E, &b, filename) != 0) {
        return 0;
    }

    Cache cache;
    cache_init(&cache, s, E, b);

    FILE *trace = fopen(filename, "r");
    char op;
    unsigned long long address;
    int request_length;

    while (readline(trace, &op, &address, &request_length) != -1) {
        handle_request(&cache, op, address, request_length);
        printSummary(cache.hits, cache.misses, cache.evictions, cache.prefetches,
                    cache.prefetch_evictions, cache.useful, cache.wasted);
    }

    printSummary(cache.hits, cache.misses, cache.evictions, cache.prefetches,
                cache.prefetch_evictions, cache.useful, cache.wasted);

    cache_free(&cache);
    fclose(trace);
    return 0;
}
