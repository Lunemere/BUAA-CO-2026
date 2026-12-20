#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MAX_PTE 1024

void usage() {
    printf("Usage: ./csim -st <num> -Et <num> -p <num> -s <num> -E <num> -b <num> -t <file>\n");
}

int parse_cmd(int argc, char **argv, int *st, int *Et, int *p, int *s, int *E, int *b, char *filename) {
    int flag[7] = {0};

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "-st") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", st);
            flag[0] = 1;
        } else if (strcmp(argv[i], "-Et") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", Et);
            flag[1] = 1;
        } else if (strcmp(argv[i], "-p") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", p);
            flag[2] = 1;
        } else if (strcmp(argv[i], "-s") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", s);
            flag[3] = 1;
        } else if (strcmp(argv[i], "-E") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", E);
            flag[4] = 1;
        } else if (strcmp(argv[i], "-b") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%d", b);
            flag[5] = 1;
        } else if (strcmp(argv[i], "-t") == 0 && i + 1 < argc) {
            sscanf(argv[++i], "%1023s", filename);
            flag[6] = 1;
        }
    }
    for (int i = 0; i < 7; i++) {
        if (!flag[i]) {
            printf("./csim: Missing required command line argument\n");
            usage();
            return 1;
        }
    }
    return 0;
}

typedef struct {
    int valid;
    int pid;
    unsigned long long tag;
    unsigned long long ppn;
    char perm;
    unsigned long long timestamp;
} TLBEntry;

typedef struct {
    int st, Et;
    unsigned long long clock;
    int hits, misses, evictions, shootdowns;
    TLBEntry *entries;
} TLB;

typedef struct {
    int valid;
    int pid;
    unsigned long long vpn;
    unsigned long long ppn;
    char perm;
} PTE;

typedef struct {
    int valid;
    unsigned long long tag;
    unsigned long long timestamp;
} CacheLine;

typedef struct {
    int s, E, b;
    unsigned long long clock;
    int hits, misses, evictions;
    CacheLine *lines;
} Cache;

typedef struct {
    int cur_pid;
    int p;
    TLB tlb;
    PTE pt[MAX_PTE];
    Cache cache;
    int page_faults;
    int perm_faults;
} System;

void system_init(System *sys, int st, int Et, int p, int s, int E, int b) {
    memset(sys, 0, sizeof(System));
    sys->cur_pid = 0;
    sys->p = p;

    sys->tlb.st = st;
    sys->tlb.Et = Et;
    sys->tlb.entries = (TLBEntry *)calloc((1ULL << st) * Et, sizeof(TLBEntry));

    sys->cache.s = s;
    sys->cache.E = E;
    sys->cache.b = b;
    sys->cache.lines = (CacheLine *)calloc((1ULL << s) * E, sizeof(CacheLine));
}

void system_free(System *sys) {
    free(sys->tlb.entries);
    free(sys->cache.lines);
}

TLBEntry *get_tlb_set(TLB *tlb, unsigned long long idx) {
    return &tlb->entries[idx * tlb->Et];
}

TLBEntry *find_tlb_entry(TLB *tlb, int pid, unsigned long long t_idx, unsigned long long t_tag) {
    TLBEntry *set = get_tlb_set(tlb, t_idx);
    for (int i = 0; i < tlb->Et; i++) {
        if (set[i].valid && set[i].pid == pid && set[i].tag == t_tag) {
            return &set[i];
        }
    }
    return NULL;
}

TLBEntry *find_tlb_empty(TLB *tlb, unsigned long long t_idx) {
    TLBEntry *set = get_tlb_set(tlb, t_idx);
    for (int i = 0; i < tlb->Et; i++) {
        if (!set[i].valid) {
            return &set[i];
        }
    }
    return NULL;
}

TLBEntry *find_tlb_victim(TLB *tlb, unsigned long long t_idx) {
    TLBEntry *set = get_tlb_set(tlb, t_idx);
    TLBEntry *victim = NULL;
    for (int i = 0; i < tlb->Et; i++) {
        if (victim == NULL || set[i].timestamp < victim->timestamp) {
            victim = &set[i];
        }
    }
    return victim;
}

void tlb_shootdown(TLB *tlb, int pid, unsigned long long vpn) {
    unsigned long long t_idx = (tlb->st == 0) ? 0ULL : (vpn & ((1ULL << tlb->st) - 1ULL));
    unsigned long long t_tag = vpn >> tlb->st;
    TLBEntry *entry = find_tlb_entry(tlb, pid, t_idx, t_tag);
    if (entry != NULL) {
        entry->valid = 0;
        tlb->shootdowns++;
    }
}

PTE *find_pte(System *sys, int pid, unsigned long long vpn) {
    for (int i = 0; i < MAX_PTE; i++) {
        if (sys->pt[i].valid && sys->pt[i].pid == pid && sys->pt[i].vpn == vpn) {
            return &sys->pt[i];
        }
    }
    return NULL;
}

void pt_upsert(System *sys, int pid, unsigned long long vpn, unsigned long long ppn, char perm) {
    PTE *pte = find_pte(sys, pid, vpn);
    if (pte != NULL) {
        pte->ppn = ppn;
        pte->perm = perm;
    } else {
        for (int i = 0; i < MAX_PTE; i++) {
            if (!sys->pt[i].valid) {
                sys->pt[i].valid = 1;
                sys->pt[i].pid = pid;
                sys->pt[i].vpn = vpn;
                sys->pt[i].ppn = ppn;
                sys->pt[i].perm = perm;
                break;
            }
        }
    }
    tlb_shootdown(&sys->tlb, pid, vpn);
}

void pt_delete(System *sys, int pid, unsigned long long vpn) {
    PTE *pte = find_pte(sys, pid, vpn);
    if (pte != NULL) {
        pte->valid = 0;
    }
    tlb_shootdown(&sys->tlb, pid, vpn);
}

CacheLine *get_cache_set(Cache *c, unsigned long long index) {
    return &c->lines[index * c->E];
}

CacheLine *find_cache_line(Cache *c, unsigned long long index, unsigned long long tag) {
    CacheLine *set = get_cache_set(c, index);
    for (int i = 0; i < c->E; i++) {
        if (set[i].valid && set[i].tag == tag) {
            return &set[i];
        }
    }
    return NULL;
}

CacheLine *find_cache_empty(Cache *c, unsigned long long index) {
    CacheLine *set = get_cache_set(c, index);
    for (int i = 0; i < c->E; i++) {
        if (!set[i].valid) {
            return &set[i];
        }
    }
    return NULL;
}

CacheLine *find_cache_victim(Cache *c, unsigned long long index) {
    CacheLine *set = get_cache_set(c, index);
    CacheLine *victim = NULL;
    for (int i = 0; i < c->E; i++) {
        if (victim == NULL || set[i].timestamp < victim->timestamp) {
            victim = &set[i];
        }
    }
    return victim;
}

void access_pipt_cache(Cache *c, unsigned long long paddr) {
    unsigned long long block_no = paddr >> c->b;
    unsigned long long index = (c->s == 0) ? 0ULL : (block_no & ((1ULL << c->s) - 1ULL));
    unsigned long long tag = block_no >> c->s;

    CacheLine *line = find_cache_line(c, index, tag);
    if (line != NULL) {
        c->hits++;
        line->timestamp = ++c->clock;
        return;
    }

    c->misses++;
    CacheLine *slot = find_cache_empty(c, index);
    if (slot == NULL) {
        slot = find_cache_victim(c, index);
        c->evictions++;
    }
    slot->valid = 1;
    slot->tag = tag;
    slot->timestamp = ++c->clock;
}

// 返回值: 0 成功, 1 缺页异常(page_fault), 2 权限异常(perm_fault)
int translate_and_access(System *sys, unsigned long long vaddr, int is_write) {
    unsigned long long vpn = vaddr >> sys->p;
    unsigned long long page_offset = vaddr & ((1ULL << sys->p) - 1ULL);

    TLB *tlb = &sys->tlb;
    unsigned long long t_idx = (tlb->st == 0) ? 0ULL : (vpn & ((1ULL << tlb->st) - 1ULL));
    unsigned long long t_tag = vpn >> tlb->st;

    unsigned long long ppn = 0;
    char perm = 'R';

    TLBEntry *entry = find_tlb_entry(tlb, sys->cur_pid, t_idx, t_tag);
    if (entry != NULL) {
        tlb->hits++;
        entry->timestamp = ++tlb->clock;
        ppn = entry->ppn;
        perm = entry->perm;
    } else {
        tlb->misses++;
        PTE *pte = find_pte(sys, sys->cur_pid, vpn);
        if (pte == NULL) {
            sys->page_faults++;
            return 1;
        }
        ppn = pte->ppn;
        perm = pte->perm;

        TLBEntry *slot = find_tlb_empty(tlb, t_idx);
        if (slot == NULL) {
            slot = find_tlb_victim(tlb, t_idx);
            tlb->evictions++;
        }
        slot->valid = 1;
        slot->pid = sys->cur_pid;
        slot->tag = t_tag;
        slot->ppn = ppn;
        slot->perm = perm;
        slot->timestamp = ++tlb->clock;
    }

    if (is_write && perm == 'R') {
        sys->perm_faults++;
        return 2;
    }

    unsigned long long paddr = (ppn << sys->p) | page_offset;
    access_pipt_cache(&sys->cache, paddr);
    return 0;
}

void process_line(System *sys, const char *line) {
    char op;
    if (sscanf(line, " %c", &op) != 1) return;

    if (op == 'I') {
        return;
    } else if (op == 'C') {
        int pid;
        if (sscanf(line, " C %d", &pid) == 1) {
            sys->cur_pid = pid;
        }
    } else if (op == 'A') {
        int pid;
        unsigned long long vpn, ppn;
        char perm;
        if (sscanf(line, " A %d %llx %llx %c", &pid, &vpn, &ppn, &perm) == 4) {
            pt_upsert(sys, pid, vpn, ppn, perm);
        }
    } else if (op == 'D') {
        int pid;
        unsigned long long vpn;
        if (sscanf(line, " D %d %llx", &pid, &vpn) == 2) {
            pt_delete(sys, pid, vpn);
        }
    } else if (op == 'L' || op == 'S' || op == 'M') {
        unsigned long long vaddr;
        int size;
        if (sscanf(line, " %c %llx,%d", &op, &vaddr, &size) == 3) {
            if (op == 'L') {
                translate_and_access(sys, vaddr, 0);
            } else if (op == 'S') {
                translate_and_access(sys, vaddr, 1);
            } else {
                if (translate_and_access(sys, vaddr, 0) != 1) {
                    translate_and_access(sys, vaddr, 1);
                }
            }
        }
    }
}

void printSummary(System *sys) {
    printf("TLB: hits:%d misses:%d evictions:%d shootdowns:%d\n",
           sys->tlb.hits, sys->tlb.misses, sys->tlb.evictions, sys->tlb.shootdowns);
    printf("Faults: page_faults:%d perm_faults:%d\n",
           sys->page_faults, sys->perm_faults);
    printf("Cache: hits:%d misses:%d evictions:%d\n",
           sys->cache.hits, sys->cache.misses, sys->cache.evictions);
}

int main(int argc, char **argv) {
    int st, Et, p, s, E, b;
    char filename[1024];
    if (parse_cmd(argc, argv, &st, &Et, &p, &s, &E, &b, filename) != 0) {
        return 1;
    }

    FILE *trace = fopen(filename, "r");
    if (!trace) {
        perror("fopen");
        return 1;
    }

    System sys;
    system_init(&sys, st, Et, p, s, E, b);

    char str[256];
    while (fgets(str, sizeof(str), trace) != NULL) {
        process_line(&sys, str);
    }

    printSummary(&sys);

    system_free(&sys);
    fclose(trace);
    return 0;
}
