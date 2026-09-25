/* paging64.c — Tiny bump allocator and paging helpers
 * © 2025 Devin B. Royal — All Rights Reserved. GOT UM.
 */
#include "memory.h"

uint64_t kmem_base  = 0;
uint64_t kmem_limit = 0;
uint64_t kmem_cursor = 0;

void kmem_init(uint64_t base, uint64_t limit) {
    kmem_base = base;
    kmem_limit = limit;
    kmem_cursor = base;
}

void* kmem_alloc(size_t size) {
    /* 16-byte alignment */
    size = (size + 15) & ~((size_t)15);
    if (kmem_cursor + size > kmem_limit) {
        return (void*)0; /* out of memory */
    }
    void* p = (void*)(kmem_cursor);
    kmem_cursor += size;
    return p;
}
