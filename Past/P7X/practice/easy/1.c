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
    printf("  linux>  ./csim -s 1 -E 2 -b 2 -t traces/yi.trace\n");
    printf("  linux>  gcc -O2 -Wall -Wextra csim.c -o csim\n");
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

void printSummary(int hits, int misses, int evictions, int writebacks, int dirty) {
    printf("hits:%d misses:%d evictions:%d writebacks:%d dirty:%d\n", hits, misses, evictions, writebacks, dirty);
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
    int dirty;
    // 课上需要新属性（如 int pin; / int dirty; / char state;）直接加在这里
} CacheLine;

typedef struct {
    int s, E, b, writebacks;
    unsigned long long clock;
    int hits, misses, evictions;
    CacheLine *lines; // 一维连续数组，第 index 组起始位置为 &lines[index * E]
} Cache;

void cache_init(Cache *c, int s, int E, int b) {
    memset(c, 0, sizeof(Cache));
    c->s = s;
    c->E = E;
    c->b = b;
    c -> writebacks = 0;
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
        if (is_write) {
            line -> dirty = 1;
        }
        return line;
    }

    CacheLine *slot = find_empty(c, index);
    if (!slot) {
        slot = find_victim(c, index);
        if (!slot) {
            return NULL; // 无空行且无可逐出行
        }
        if (slot -> dirty) {
            c -> writebacks++;
        }
        c->evictions++;
    }

    c->misses++;
    slot->valid = 1;
    slot->tag = tag;
    slot->timestamp = ++c->clock;
    if (is_write) {
        slot -> dirty = 1;
    }
    else
    {
        slot -> dirty = 0;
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
    } else if (op == 'F') {
        unsigned long long index = (c->s == 0) ? 0ULL : (block_no & ((1ULL << c->s) - 1ULL));
        unsigned long long tag = block_no >> c->s;
        CacheLine *line = find_line(c, index, tag);
        if (line && line -> dirty) {
            c -> writebacks++;
            line -> dirty = 0;
        }
    }
}

int main(int args, char **argv) {
    int s, E, b;
    int dirty = 0;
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
        printSummary(cache.hits, cache.misses, cache.evictions, cache.writebacks, 0);
    }

    for (int i = 0; i < (int) (1ULL << s) * E; i++) {
        dirty += cache.lines[i].dirty;
    }

    printSummary(cache.hits, cache.misses, cache.evictions, cache.writebacks, dirty);

    cache_free(&cache);
    fclose(trace);
    return 0;
}
