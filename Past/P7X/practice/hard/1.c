#include <stdio.h>
#include <stdlib.h>
#include <string.h>

void usage() {
    printf("Usage: ./csim -s1 <num> -E1 <num> -s2 <num> -E2 <num> -b <num> -m <mode> -t <file>\n");
}

int parse_cmd(int argc, char **argv, int *s1, int *E1, int *s2, int *E2, int *b, int *is_inclusive, char *filename) {
    int flag[7] = {0};
    char mode[32] = {0};

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "-s1") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", s1);
            flag[0] = 1;
        } else if (strcmp(argv[i], "-E1") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", E1);
            flag[1] = 1;
        } else if (strcmp(argv[i], "-s2") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", s2);
            flag[2] = 1;
        } else if (strcmp(argv[i], "-E2") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", E2);
            flag[3] = 1;
        } else if (strcmp(argv[i], "-b") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", b);
            flag[4] = 1;
        } else if (strcmp(argv[i], "-m") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%31s", mode);
            if (strcmp(mode, "inclusive") == 0) {
                *is_inclusive = 1;
                flag[5] = 1;
            } else if (strcmp(mode, "exclusive") == 0) {
                *is_inclusive = 0;
                flag[5] = 1;
            }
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
    Cache l1;
    Cache l2;
    int is_inclusive;
    int l1_writebacks;
    int mem_writebacks;
    int back_invalidations;
} System;

void cache_init(Cache *c, int s, int E, int b) {
    memset(c, 0, sizeof(Cache));
    c->s = s;
    c->E = E;
    c->b = b;
    c->lines = (CacheLine *)calloc((1ULL << s) * E, sizeof(CacheLine));
}

void system_init(System *sys, int s1, int E1, int s2, int E2, int b, int is_inclusive) {
    memset(sys, 0, sizeof(System));
    cache_init(&sys->l1, s1, E1, b);
    cache_init(&sys->l2, s2, E2, b);
    sys->is_inclusive = is_inclusive;
}

void system_free(System *sys) {
    free(sys->l1.lines);
    free(sys->l2.lines);
}

unsigned long long calc_index(Cache *c, unsigned long long block_no) {
    return (c->s == 0) ? 0ULL : (block_no & ((1ULL << c->s) - 1ULL));
}

unsigned long long calc_tag(Cache *c, unsigned long long block_no) {
    return block_no >> c->s;
}

CacheLine *get_set(Cache *c, unsigned long long index) {
    return &c->lines[index * c->E];
}

CacheLine *find_line(Cache *c, unsigned long long block_no) {
    unsigned long long index = calc_index(c, block_no);
    unsigned long long tag = calc_tag(c, block_no);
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

void access_inclusive(System *sys, unsigned long long block_no, int is_write) {
    Cache *l1 = &sys->l1;
    Cache *l2 = &sys->l2;

    CacheLine *l1_line = find_line(l1, block_no);
    if (l1_line != NULL) {
        l1->hits++;
        l1_line->timestamp = ++l1->clock;
        if (is_write) {
            l1_line->dirty = 1;
        }
        return;
    }

    l1->misses++;
    CacheLine *l2_line = find_line(l2, block_no);
    if (l2_line != NULL) {
        l2->hits++;
        l2_line->timestamp = ++l2->clock;
    } else {
        l2->misses++;
        unsigned long long idx2 = calc_index(l2, block_no);
        CacheLine *slot2 = find_empty(l2, idx2);
        if (slot2 == NULL) {
            slot2 = find_victim(l2, idx2);
            l2->evictions++;

            CacheLine *l1_v2 = find_line(l1, slot2->block_no);
            if (l1_v2 != NULL) {
                sys->back_invalidations++;
                if (l1_v2->dirty || slot2->dirty) {
                    sys->mem_writebacks++;
                }
                l1_v2->valid = 0;
                l1_v2->dirty = 0;
            } else if (slot2->dirty) {
                sys->mem_writebacks++;
            }
        }
        slot2->valid = 1;
        slot2->dirty = 0;
        slot2->tag = calc_tag(l2, block_no);
        slot2->block_no = block_no;
        slot2->timestamp = ++l2->clock;
    }

    unsigned long long idx1 = calc_index(l1, block_no);
    CacheLine *slot1 = find_empty(l1, idx1);
    if (slot1 == NULL) {
        slot1 = find_victim(l1, idx1);
        l1->evictions++;
        if (slot1->dirty) {
            sys->l1_writebacks++;
            CacheLine *l2_v1 = find_line(l2, slot1->block_no);
            if (l2_v1 != NULL) {
                l2_v1->dirty = 1;
                l2_v1->timestamp = ++l2->clock;
            }
        }
    }
    slot1->valid = 1;
    slot1->dirty = is_write ? 1 : 0;
    slot1->tag = calc_tag(l1, block_no);
    slot1->block_no = block_no;
    slot1->timestamp = ++l1->clock;
}

void access_exclusive(System *sys, unsigned long long block_no, int is_write) {
    Cache *l1 = &sys->l1;
    Cache *l2 = &sys->l2;

    CacheLine *l1_line = find_line(l1, block_no);
    if (l1_line != NULL) {
        l1->hits++;
        l1_line->timestamp = ++l1->clock;
        if (is_write) {
            l1_line->dirty = 1;
        }
        return;
    }

    l1->misses++;
    int orig_dirty = 0;
    CacheLine *l2_line = find_line(l2, block_no);
    if (l2_line != NULL) {
        l2->hits++;
        orig_dirty = l2_line->dirty;
        l2_line->valid = 0;
        l2_line->dirty = 0;
    } else {
        l2->misses++;
    }

    unsigned long long idx1 = calc_index(l1, block_no);
    CacheLine *slot1 = find_empty(l1, idx1);
    if (slot1 == NULL) {
        slot1 = find_victim(l1, idx1);
        l1->evictions++;

        int v1_dirty = slot1->dirty;
        unsigned long long v1_bno = slot1->block_no;
        if (v1_dirty) {
            sys->l1_writebacks++;
        }

        unsigned long long v1_idx2 = calc_index(l2, v1_bno);
        CacheLine *slot2 = find_empty(l2, v1_idx2);
        if (slot2 == NULL) {
            slot2 = find_victim(l2, v1_idx2);
            l2->evictions++;
            if (slot2->dirty) {
                sys->mem_writebacks++;
            }
        }
        slot2->valid = 1;
        slot2->dirty = v1_dirty;
        slot2->tag = calc_tag(l2, v1_bno);
        slot2->block_no = v1_bno;
        slot2->timestamp = ++l2->clock;
    }

    slot1->valid = 1;
    slot1->dirty = is_write ? 1 : orig_dirty;
    slot1->tag = calc_tag(l1, block_no);
    slot1->block_no = block_no;
    slot1->timestamp = ++l1->clock;
}

void access_block(System *sys, unsigned long long block_no, int is_write) {
    if (sys->is_inclusive) {
        access_inclusive(sys, block_no, is_write);
    } else {
        access_exclusive(sys, block_no, is_write);
    }
}

void handle_request(System *sys, char op, unsigned long long address, int size) {
    (void)size;
    if (op == 'I') return;

    unsigned long long block_no = address >> sys->l1.b;
    if (op == 'L') {
        access_block(sys, block_no, 0);
    } else if (op == 'S') {
        access_block(sys, block_no, 1);
    } else if (op == 'M') {
        access_block(sys, block_no, 0);
        access_block(sys, block_no, 1);
    }
}

void printSummary(System *sys) {
    printf("l1_hits:%d l1_misses:%d l1_evictions:%d l2_hits:%d l2_misses:%d l2_evictions:%d l1_writebacks:%d mem_writebacks:%d back_invalidations:%d\n",
           sys->l1.hits, sys->l1.misses, sys->l1.evictions,
           sys->l2.hits, sys->l2.misses, sys->l2.evictions,
           sys->l1_writebacks, sys->mem_writebacks, sys->back_invalidations);
}

int main(int argc, char **argv) {
    int s1, E1, s2, E2, b, is_inclusive;
    char filename[1024];
    if (parse_cmd(argc, argv, &s1, &E1, &s2, &E2, &b, &is_inclusive, filename) != 0) {
        return 1;
    }

    FILE *trace = fopen(filename, "r");
    if (!trace) {
        perror("fopen");
        return 1;
    }

    System sys;
    system_init(&sys, s1, E1, s2, E2, b, is_inclusive);

    char op;
    unsigned long long address;
    int request_length;
    while (readline(trace, &op, &address, &request_length) != -1) {
        handle_request(&sys, op, address, request_length);
    }

    printSummary(&sys);

    system_free(&sys);
    fclose(trace);
    return 0;
}
