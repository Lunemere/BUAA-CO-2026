#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAX_WB 8

void usage() {
    printf("Usage: ./csim -s <num> -E <num> -b <num> -wp <wb|wt> -ap <wa|wna> -w <num> -t <file>\n");
}

int parse_cmd(int argc, char **argv, int *s, int *E, int *b, int *is_wb, int *is_wa, int *w_cap, char *filename) {
    int flag[7] = {0};
    char wp[16] = {0}, ap[16] = {0};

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
        } else if (strcmp(argv[i], "-wp") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%15s", wp);
            if (strcmp(wp, "wb") == 0) {
                *is_wb = 1;
                flag[3] = 1;
            } else if (strcmp(wp, "wt") == 0) {
                *is_wb = 0;
                flag[3] = 1;
            }
        } else if (strcmp(argv[i], "-ap") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%15s", ap);
            if (strcmp(ap, "wa") == 0) {
                *is_wa = 1;
                flag[4] = 1;
            } else if (strcmp(ap, "wna") == 0) {
                *is_wa = 0;
                flag[4] = 1;
            }
        } else if (strcmp(argv[i], "-w") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", w_cap);
            flag[5] = 1;
        } else if (strcmp(argv[i], "-t") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%1023s", filename);
            flag[6] = 1;
        }
    }
    for (int i = 0; i < 7; i++) {
        if (!flag[i]) {
            printf("./csim: Missing or invalid command line argument\n");
            usage();
            return 1;
        }
    }
    return 0;
}

typedef struct {
    int valid;
    int dirty;
    unsigned long long tag;
    unsigned long long block_no;
    unsigned long long timestamp;
} CacheLine;

typedef struct {
    int s, E, b;
    unsigned long long clock;
    int hits, misses, evictions;
    CacheLine *lines;
} Cache;

typedef struct {
    int cap;
    int size;
    unsigned long long queue[MAX_WB];
} WriteBuffer;

typedef struct {
    Cache cache;
    WriteBuffer wb;
    int is_wb;
    int is_wa;
    int mem_reads;
    int mem_writes;
    int wb_merges;
    int wb_forwards;
    int wb_full_drains;
} System;

void system_init(System *sys, int s, int E, int b, int is_wb, int is_wa, int w_cap) {
    memset(sys, 0, sizeof(System));
    sys->cache.s = s;
    sys->cache.E = E;
    sys->cache.b = b;
    sys->cache.lines = (CacheLine *)calloc((1ULL << s) * E, sizeof(CacheLine));
    sys->wb.cap = w_cap;
    sys->is_wb = is_wb;
    sys->is_wa = is_wa;
}

void system_free(System *sys) {
    free(sys->cache.lines);
}

CacheLine *get_set(Cache *c, unsigned long long index) {
    return &c->lines[index * c->E];
}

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

CacheLine *find_victim(Cache *c, unsigned long long index) {
    CacheLine *set = get_set(c, index);
    CacheLine *victim = NULL;
    for (int i = 0; i < c->E; i++) {
        if (victim == NULL || set[i].timestamp < victim->timestamp) {
            victim = &set[i];
        }
    }
    return victim;
}

int wb_contains(WriteBuffer *wb, unsigned long long block_no) {
    for (int i = 0; i < wb->size; i++) {
        if (wb->queue[i] == block_no) {
            return 1;
        }
    }
    return 0;
}

void wb_enqueue(System *sys, unsigned long long block_no) {
    WriteBuffer *wb = &sys->wb;
    if (wb_contains(wb, block_no)) {
        sys->wb_merges++;
        return;
    }
    if (wb->size == wb->cap) {
        for (int i = 1; i < wb->size; i++) {
            wb->queue[i - 1] = wb->queue[i];
        }
        wb->size--;
        sys->mem_writes++;
        sys->wb_full_drains++;
    }
    wb->queue[wb->size++] = block_no;
}

void wb_barrier(System *sys) {
    sys->mem_writes += sys->wb.size;
    sys->wb.size = 0;
}

CacheLine *allocate_slot(System *sys, unsigned long long index) {
    Cache *c = &sys->cache;
    CacheLine *slot = find_empty(c, index);
    if (slot == NULL) {
        slot = find_victim(c, index);
        c->evictions++;
        if (sys->is_wb && slot->dirty) {
            wb_enqueue(sys, slot->block_no);
        }
    }
    return slot;
}

// fetch data from write buffer or memory
void fetch_block_data(System *sys, unsigned long long block_no) {
    if (wb_contains(&sys->wb, block_no)) {
        sys->wb_forwards++;
    } else {
        sys->mem_reads++;
    }
}

void access_block(System *sys, unsigned long long block_no, int is_write) {
    Cache *c = &sys->cache;
    unsigned long long index = (c->s == 0) ? 0ULL : (block_no & ((1ULL << c->s) - 1ULL));
    unsigned long long tag = block_no >> c->s;

    CacheLine *line = find_line(c, index, tag);
    if (!is_write) {
        if (line != NULL) {
            c->hits++;
            line->timestamp = ++c->clock;
            return;
        }
        c->misses++;
        fetch_block_data(sys, block_no);
        CacheLine *slot = allocate_slot(sys, index);
        slot->valid = 1;
        slot->dirty = 0;
        slot->tag = tag;
        slot->block_no = block_no;
        slot->timestamp = ++c->clock;
    } else {
        if (line != NULL) {
            c->hits++;
            line->timestamp = ++c->clock;
            if (sys->is_wb) {
                line->dirty = 1;
            } else {
                line->dirty = 0;
                wb_enqueue(sys, block_no);
            }
            return;
        }
        c->misses++;
        if (sys->is_wa) {
            fetch_block_data(sys, block_no);
            CacheLine *slot = allocate_slot(sys, index);
            slot->valid = 1;
            slot->tag = tag;
            slot->block_no = block_no;
            slot->timestamp = ++c->clock;
            if (sys->is_wb) {
                slot->dirty = 1;
            } else {
                slot->dirty = 0;
                wb_enqueue(sys, block_no);
            }
        } else {
            wb_enqueue(sys, block_no);
        }
    }
}

void process_line(System *sys, const char *str) {
    char op;
    if (sscanf(str, " %c", &op) != 1) return;
    if (op == 'I') return;
    if (op == 'B') {
        wb_barrier(sys);
        return;
    }

    unsigned long long address;
    int size;
    if (sscanf(str, " %c %llx,%d", &op, &address, &size) == 3) {
        unsigned long long block_no = address >> sys->cache.b;
        if (op == 'L') {
            access_block(sys, block_no, 0);
        } else if (op == 'S') {
            access_block(sys, block_no, 1);
        } else if (op == 'M') {
            access_block(sys, block_no, 0);
            access_block(sys, block_no, 1);
        }
    }
}

void printSummary(System *sys) {
    printf("hits:%d misses:%d evictions:%d mem_reads:%d mem_writes:%d wb_merges:%d wb_forwards:%d wb_full_drains:%d\n",
           sys->cache.hits, sys->cache.misses, sys->cache.evictions,
           sys->mem_reads, sys->mem_writes, sys->wb_merges,
           sys->wb_forwards, sys->wb_full_drains);
}

int main(int argc, char **argv) {
    int s, E, b, is_wb, is_wa, w_cap;
    char filename[1024];
    if (parse_cmd(argc, argv, &s, &E, &b, &is_wb, &is_wa, &w_cap, filename) != 0) {
        return 1;
    }

    FILE *trace = fopen(filename, "r");
    if (!trace) {
        perror("fopen");
        return 1;
    }

    System sys;
    system_init(&sys, s, E, b, is_wb, is_wa, w_cap);

    char str[256];
    while (fgets(str, sizeof(str), trace) != NULL) {
        process_line(&sys, str);
    }

    printSummary(&sys);

    system_free(&sys);
    fclose(trace);
    return 0;
}
