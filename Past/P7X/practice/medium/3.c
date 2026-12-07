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
    printf("  linux>  ./csim -s 1 -E 1 -b 2 -t traces/yi.trace\n");
    printf("  linux>  gcc -O2 -Wall -Wextra csim.c -o csim\n");
    printf("Debug:\n");
    printf("  linux>  gcc -g -O0 -Wall -Wextra csim.c -o csim\n");
    printf("  linux>  gdb -tui --args ./csim -s 1 -E 1 -b 2 -t traces/yi.trace");
}

typedef enum {
    STATE_I = 0,
    STATE_S = 1,
    STATE_M = 2
} MSIState;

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

int readline(FILE *trace, int *core, char *op, unsigned long long *address, int *request_length) {
    char str[256];
    while (fgets(str, sizeof(str), trace) != NULL) {
        if (sscanf(str, " %d %c %llx,%d", core, op, address, request_length) == 4) {
            return 0;
        }
    }
    return -1;
}

typedef struct {
    MSIState state;
    unsigned long long tag;
    unsigned long long timestamp;
    // 课上需要新属性（如 int pin; / int dirty; / char state;）直接加在这里
} CacheLine;

typedef struct {
    int s, E, b;
    unsigned long long clock;
    int hits, misses, evictions;
    CacheLine *lines; // 一维连续数组，第 index 组起始位置为 &lines[index * E]
} Cache;

typedef struct {
    Cache cores[2];
    int writebacks;
    int invalidations;
} System;

void system_init(System *sys, int s, int E, int b) {
    memset(sys, 0, sizeof(System));
    for (int i = 0; i < 2; i++) {
        sys -> cores[i].s = s;
        sys -> cores[i].E = E;
        sys -> cores[i].b = b;
        sys -> cores[i].lines = (CacheLine *)calloc((1ULL << s) * E, sizeof(CacheLine));
    }
}

void system_free(System *sys) {
    for (int i = 0; i < 2; i++) {
        free(sys -> cores[i].lines);
    }
}

CacheLine *get_set(Cache *c, unsigned long long index) {
    return &c->lines[index * c->E];
}

// 纯查找，不改时钟和统计（多核监听 / 解锁 / 预检都直接用它）
CacheLine *find_line(Cache *c, unsigned long long index, unsigned long long tag) {
    CacheLine *set = get_set(c, index);
    for (int i = 0; i < c->E; i++) {
        if (set[i].state != STATE_I && set[i].tag == tag) {
            return &set[i];
        }
    }
    return NULL;
}

CacheLine *find_empty(Cache *c, unsigned long long index) {
    CacheLine *set = get_set(c, index);
    for (int i = 0; i < c->E; i++) {
        if (set[i].state == STATE_I) {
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
void access_block(System *sys, int core, unsigned long long block_no, int is_write) {
    Cache *me = &(sys -> cores[core]);
    Cache *other = &(sys -> cores[1 - core]);
    unsigned long long index = (me->s == 0) ? 0ULL : (block_no & ((1ULL << me->s) - 1ULL));
    unsigned long long tag = block_no >> me->s;

    CacheLine *my_line = find_line(me, index, tag);
    CacheLine *other_line = find_line(other, index, tag);

    if (!is_write) {
        // read hit cache
        if (my_line != NULL) {
            me -> hits++;
            my_line -> timestamp = ++me->clock;
            return ;
        }

        // read lack cache
        me -> misses++;
        CacheLine *slot = find_empty(me, index);
        if (slot == NULL) {
            slot = find_victim(me, index);
            me -> evictions++;
            if (slot -> state == STATE_M) {
                sys -> writebacks++;
            }
        }

        if (other_line != NULL && other_line -> state == STATE_M) {
            sys -> writebacks++;
            other_line -> state = STATE_S;
        }

        slot -> tag = tag;
        slot -> state = STATE_S;
        slot -> timestamp = ++me -> clock;
    }
    else
    {
        // write hit cache
        if (my_line != NULL) {
            me -> hits++;
            if (my_line -> state == STATE_S) {
                if (other_line != NULL && other_line -> state == STATE_S) {
                    other_line -> state = STATE_I;
                    sys -> invalidations++;
                }
                my_line -> state = STATE_M;
            }
            my_line -> timestamp = ++me -> clock;
            return ;
        }

        // write miss cache
        me -> misses++;
        CacheLine *slot = find_empty(me, index);
        if (slot == NULL) {
            slot = find_victim(me, index);
            me -> evictions++;
            if (slot -> state == STATE_M) {
                sys -> writebacks++;
            }
        }

        if (other_line != NULL) {
            if (other_line -> state == STATE_M) {
                sys -> writebacks++;
            }
            other_line -> state = STATE_I;
            sys -> invalidations++;
        }

        slot -> tag = tag;
        slot -> state = STATE_M;
        slot -> timestamp = ++me -> clock;
    }
}

void handle_request(System *sys, int core, char op, unsigned long long address, int size) {
    (void)size;
    if (op == 'I') return;

    unsigned long long block_no = address >> ((sys -> cores[0]).b);
    if (op == 'L') {
        access_block(sys, core, block_no, 0);
    } else if (op == 'S') {
        access_block(sys, core, block_no, 1);
    } else if (op == 'M') {
        access_block(sys, core, block_no, 0);
        access_block(sys, core, block_no, 1);
    }
}

void count_states(Cache *c, int *m, int *s, int *i) {
    *m = *s = *i = 0;
    unsigned long long total = ((1ULL << (c -> s)) * (c -> E));
    for (unsigned long long j = 0; j < total; j++) {
        if (c -> lines[j].state == STATE_M) {
            (*m)++;
        }
        else if (c -> lines[j].state == STATE_S) {
            (*s)++;
        }
        else {
            (*i)++;
        }
    }
}

void printSummary(System *sys) {
    for (int id = 0; id < 2; id++) {
        Cache *c = &(sys -> cores[id]);
        int m, s, i;
        count_states(c, &m, &s, &i);
        printf("Core%d: hits:%d misses:%d evictions:%d stateM:%d stateS:%d stateI:%d\n", id, c -> hits, 
                c -> misses, c -> evictions, m, s, i);
    }
    printf("Bus: writebacks:%d invalidations:%d\n", sys -> writebacks, sys -> invalidations);
}

int main(int args, char **argv) {
    int s, E, b, core;
    char filename[1024];
    if (parse_cmd(args, argv, &s, &E, &b, filename) != 0) {
        return 0;
    }

    System sys;
    system_init(&sys, s, E, b);

    FILE *trace = fopen(filename, "r");
    char op;
    unsigned long long address;
    int request_length;

    while (readline(trace, &core, &op, &address, &request_length) != -1) {
        handle_request(&sys, core, op, address, request_length);
    }

    printSummary(&sys);

    system_free(&sys);
    fclose(trace);
    return 0;
}
