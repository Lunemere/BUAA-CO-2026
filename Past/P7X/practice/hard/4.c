#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef enum {
    POLICY_PLRU = 0,
    POLICY_CLOCK = 1,
    POLICY_LFU = 2
} Policy;

void usage() {
    printf("Usage: ./csim -s <num> -E <num> -b <num> -p <plru|clock|lfu> -t <file>\n");
}

int parse_cmd(int argc, char **argv, int *s, int *E, int *b, Policy *policy, char *filename) {
    int flag[5] = {0};
    char pstr[32] = {0};

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "-s") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", s);
            flag[0] = 1;
        } else if (strcmp(argv[i], "-E") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", E);
            flag[1] = 1;
        } else if (strcmp(argv[i], "-b") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", b);
            flag[2] = 1;
        } else if (strcmp(argv[i], "-p") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%31s", pstr);
            if (strcmp(pstr, "plru") == 0) {
                *policy = POLICY_PLRU;
                flag[3] = 1;
            } else if (strcmp(pstr, "clock") == 0) {
                *policy = POLICY_CLOCK;
                flag[3] = 1;
            } else if (strcmp(pstr, "lfu") == 0) {
                *policy = POLICY_LFU;
                flag[3] = 1;
            }
        } else if (strcmp(argv[i], "-t") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%1023s", filename);
            flag[4] = 1;
        }
    }
    for (int i = 0; i < 5; i++) {
        if (!flag[i]) {
            printf("./csim: Missing or invalid command line argument\n");
            usage();
            return 1;
        }
    }
    return 0;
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
    int ref;
    unsigned long long freq;
    unsigned long long timestamp;
} CacheLine;

typedef struct {
    int tree[8];
    int hand;
} SetMeta;

typedef struct {
    int s, E, b, k;
    Policy policy;
    unsigned long long clock;
    int hits, misses, evictions;
    int bypass_hits, bypass_misses;
    CacheLine *lines;
    SetMeta *sets;
} Cache;

void cache_init(Cache *c, int s, int E, int b, Policy policy) {
    memset(c, 0, sizeof(Cache));
    c->s = s;
    c->E = E;
    c->b = b;
    c->policy = policy;
    int k = 0, tmp = E;
    while (tmp > 1) {
        tmp >>= 1;
        k++;
    }
    c->k = k;
    unsigned long long num_sets = 1ULL << s;
    c->lines = (CacheLine *)calloc(num_sets * E, sizeof(CacheLine));
    c->sets = (SetMeta *)calloc(num_sets, sizeof(SetMeta));
}

void cache_free(Cache *c) {
    free(c->lines);
    free(c->sets);
}

CacheLine *get_set(Cache *c, unsigned long long index) {
    return &c->lines[index * c->E];
}

int find_way(Cache *c, unsigned long long index, unsigned long long tag) {
    CacheLine *set = get_set(c, index);
    for (int i = 0; i < c->E; i++) {
        if (set[i].valid && set[i].tag == tag) {
            return i;
        }
    }
    return -1;
}

int find_empty_way(Cache *c, unsigned long long index) {
    CacheLine *set = get_set(c, index);
    for (int i = 0; i < c->E; i++) {
        if (!set[i].valid) {
            return i;
        }
    }
    return -1;
}

void plru_update(SetMeta *meta, int k, int way) {
    int u = 1;
    for (int level = k - 1; level >= 0; level--) {
        int dir = (way >> level) & 1;
        meta->tree[u] = 1 - dir;
        u = 2 * u + dir;
    }
}

int plru_victim(SetMeta *meta, int k) {
    int way = 0;
    int u = 1;
    for (int level = 0; level < k; level++) {
        int dir = meta->tree[u];
        way = (way << 1) | dir;
        u = 2 * u + dir;
    }
    return way;
}

int clock_victim(Cache *c, CacheLine *set, SetMeta *meta) {
    while (set[meta->hand].ref == 1) {
        set[meta->hand].ref = 0;
        meta->hand = (meta->hand + 1) % c->E;
    }
    int way = meta->hand;
    meta->hand = (meta->hand + 1) % c->E;
    return way;
}

int lfu_victim(Cache *c, CacheLine *set) {
    int way = 0;
    for (int i = 1; i < c->E; i++) {
        if (set[i].freq < set[way].freq ||
            (set[i].freq == set[way].freq && set[i].timestamp < set[way].timestamp)) {
            way = i;
        }
    }
    return way;
}

void access_bypass(Cache *c, unsigned long long block_no) {
    unsigned long long index = (c->s == 0) ? 0ULL : (block_no & ((1ULL << c->s) - 1ULL));
    unsigned long long tag = block_no >> c->s;

    if (find_way(c, index, tag) >= 0) {
        c->bypass_hits++;
    } else {
        c->bypass_misses++;
    }
}

void access_normal(Cache *c, unsigned long long block_no) {
    unsigned long long index = (c->s == 0) ? 0ULL : (block_no & ((1ULL << c->s) - 1ULL));
    unsigned long long tag = block_no >> c->s;
    CacheLine *set = get_set(c, index);
    SetMeta *meta = &c->sets[index];

    int way = find_way(c, index, tag);
    if (way >= 0) {
        c->hits++;
        if (c->policy == POLICY_PLRU) {
            plru_update(meta, c->k, way);
        } else if (c->policy == POLICY_CLOCK) {
            set[way].ref = 1;
        } else {
            set[way].freq++;
            set[way].timestamp = ++c->clock;
        }
        return;
    }

    c->misses++;
    way = find_empty_way(c, index);
    if (way < 0) {
        c->evictions++;
        if (c->policy == POLICY_PLRU) {
            way = plru_victim(meta, c->k);
        } else if (c->policy == POLICY_CLOCK) {
            way = clock_victim(c, set, meta);
        } else {
            way = lfu_victim(c, set);
        }
    }

    set[way].valid = 1;
    set[way].tag = tag;
    if (c->policy == POLICY_PLRU) {
        plru_update(meta, c->k, way);
    } else if (c->policy == POLICY_CLOCK) {
        set[way].ref = 1;
    } else {
        set[way].freq = 1;
        set[way].timestamp = ++c->clock;
    }
}

void handle_request(Cache *c, char op, unsigned long long address, int size) {
    (void)size;
    if (op == 'I') return;

    unsigned long long block_no = address >> c->b;
    if (op == 'N') {
        access_bypass(c, block_no);
    } else if (op == 'L' || op == 'S') {
        access_normal(c, block_no);
    } else if (op == 'M') {
        access_normal(c, block_no);
        access_normal(c, block_no);
    }
}

void printSummary(Cache *c) {
    printf("hits:%d misses:%d evictions:%d bypass_hits:%d bypass_misses:%d\n",
           c->hits, c->misses, c->evictions, c->bypass_hits, c->bypass_misses);
}

int main(int argc, char **argv) {
    int s, E, b;
    Policy policy;
    char filename[1024];
    if (parse_cmd(argc, argv, &s, &E, &b, &policy, filename) != 0) {
        return 1;
    }

    FILE *trace = fopen(filename, "r");
    if (!trace) {
        perror("fopen");
        return 1;
    }

    Cache cache;
    cache_init(&cache, s, E, b, policy);

    char op;
    unsigned long long address;
    int request_length;
    while (readline(trace, &op, &address, &request_length) != -1) {
        handle_request(&cache, op, address, request_length);
    }

    printSummary(&cache);

    cache_free(&cache);
    fclose(trace);
    return 0;
}
