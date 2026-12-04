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
}

int parse_cmd(int args, char **argv, int *s, int *E, int *b, unsigned long long *hex_low, unsigned long long *hex_high, char *filename) {
    int flag[5] = {0};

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
        } else if (strcmp(argv[i], "-R") == 0 && i + 2 < args) {
            sscanf(argv[++i], "%llx", hex_low);
            sscanf(argv[++i], "%llx", hex_high);
            flag[4] = 1;
        }
    }
    for (int i = 0; i < 5; i++) {
        if (!flag[i]) {
            printf("./csim: Missing required command line argument\n");
            usage();
            return 1;
        }
    }
    return 0;
}

void printSummary(int hits, int misses, int evictions, int fails) {
    printf("hits:%d misses:%d evictions:%d fails:%d\n", hits, misses, evictions, fails);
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

#pragma region Structures-And-Functions

typedef struct {
    int valid;
    unsigned long long tag;
    unsigned long long timestamp;
    int pin;
    // 课上需要新属性（如 int pin; / int dirty; / char state;）直接加在这里
} CacheLine;

typedef struct {
    int s, E, b;
    unsigned long long clock, hex_low, hex_high;
    int hits, misses, evictions, fails;
    CacheLine *lines; // 一维连续数组，第 index 组起始位置为 &lines[index * E]
} Cache;

void cache_init(Cache *c, int s, int E, int b, unsigned long long hex_low, unsigned long long hex_high) {
    memset(c, 0, sizeof(Cache));
    c->s = s;
    c->E = E;
    c->b = b;
    c -> hex_low = hex_low;
    c -> hex_high = hex_high;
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
        if (set[i].pin) {
            continue;
        }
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
        return line;
    }

    CacheLine *slot = find_empty(c, index);
    if (!slot) {
        slot = find_victim(c, index);
        if (!slot) {
            c -> fails ++;
            return NULL; // 无空行且无可逐出行
        }
        c->evictions++;
    }

    c->misses++;
    slot->valid = 1;
    slot->tag = tag;
    slot->timestamp = ++c->clock;
    return slot;
}

#pragma endregion

int main(int args, char **argv) {
#pragma region Parse
    int s, E, b;
    unsigned long long hex_low, hex_high;
    char filename[1024];
    if (parse_cmd(args, argv, &s, &E, &b, &hex_low, &hex_high, filename) != 0) {
        return 0;
    }
#pragma endregion

#pragma region Cache-Init
    Cache cache;
    cache_init(&cache, s, E, b, hex_low, hex_high);
#pragma endregion

#pragma region Handle-Trace
    FILE *trace = fopen(filename, "r");
    char op;
    unsigned long long address;
    int request_length;

    while (readline(trace, &op, &address, &request_length) != -1) {
        if (op == 'I') continue;
        if (address <= cache.hex_high && address + request_length - 1 >= hex_low) {
            cache.fails++;
            continue;
        }

        unsigned long long block_start_index = address >> b;
        unsigned long long block_end_index = (address + request_length - 1) >> b;

        if (op == 'L' || op == 'S' || op == 'M' || op == 'P') {
            int error = 0;

            for (unsigned long long block_index = block_start_index; block_index <= block_end_index; block_index++) {
                unsigned long long index = (cache.s == 0) ? 0ULL : (block_index & ((1ULL << cache.s) - 1ULL));
                unsigned long long tag = block_index >> cache.s;

                if (find_line(&cache, index, tag)) {
                    continue;
                }

                if (!find_empty(&cache, index) && !find_victim(&cache, index)) {
                    error = 1;
                    break;
                }
            }
            if (error) {
                cache.fails++;
                continue;
            }
        }

        if (op == 'L') {
            for (unsigned long long block_index = block_start_index; block_index <= block_end_index; block_index++) {
                access_block(&cache, block_index, 0);
            }
        } else if (op == 'S') {
            for (unsigned long long block_index = block_start_index; block_index <= block_end_index; block_index++) {
                access_block(&cache, block_index, 1);
            }
        } else if (op == 'M') {
            for (unsigned long long block_index = block_start_index; block_index <= block_end_index; block_index++) {
                access_block(&cache, block_index, 0);
            }
            for (unsigned long long block_index = block_start_index; block_index <= block_end_index; block_index++) {
                access_block(&cache, block_index, 1);
            }
        } else if (op == 'P') {
            int error = 0;
            for (unsigned long long block_index = block_start_index; block_index <= block_end_index; block_index++) {
                unsigned long long index = (cache.s == 0) ? 0ULL : (block_index & ((1ULL << cache.s) - 1ULL));
                unsigned long long tag = block_index >> cache.s;
                CacheLine *line = find_line(&cache, index, tag);
                if (line) {
                    continue;
                }
                CacheLine *slot = find_empty(&cache, index);
                if (!slot) {
                    slot = find_victim(&cache, index);
                    if (!slot) {
                        error = 1;
                        break;
                    }
                }
            }
            if (error) {
                
            }
            else {
                for (unsigned long long block_index = block_start_index; block_index <= block_end_index; block_index++) {
                    CacheLine *temp = access_block(&cache, block_index, 0);
                    if (temp) {
                        temp -> pin = 1;
                    }
                }
            }
        } else if (op == 'U') {
            unsigned long long index = (cache.s == 0) ? 0ULL : (block_start_index & ((1ULL << cache.s) - 1ULL));
            unsigned long long tag = block_start_index >> cache.s;
            CacheLine *line = find_line(&cache, index, tag);
            if (line) {
                line -> timestamp = ++cache.clock;
                line -> pin = 0;
                cache.hits++;
            }
        }
    }
#pragma endregion

    printSummary(cache.hits, cache.misses, cache.evictions, cache.fails);

    cache_free(&cache);
    fclose(trace);
    return 0;
}
