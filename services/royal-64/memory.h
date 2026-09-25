/* memory.h — types and bump allocator interface
 * © 2025 Devin B. Royal — All Rights Reserved. GOT UM.
 */
#ifndef MEMORY_H
#define MEMORY_H

#include <stdint.h>
#include <stddef.h>

/* Simple bump allocator state (in kernel .bss) */
extern uint64_t kmem_base;
extern uint64_t kmem_limit;
extern uint64_t kmem_cursor;

/* Initialize the allocator with a region [base, limit) */
void kmem_init(uint64_t base, uint64_t limit);

/* Allocate size bytes (aligned to 16) */
void* kmem_alloc(size_t size);

#endif
