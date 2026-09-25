/* kernel64.c — 64-bit kernel main: banner, IDT, allocator init
 * © 2025 Devin B. Royal — All Rights Reserved. GOT UM.
 */
#include <stdint.h>
#include <stddef.h>
#include "memory.h"

/* VGA text mode */
static volatile uint16_t* const VGA = (uint16_t*)0xB8000;
static const uint8_t VGA_COLS = 80;
static const uint8_t VGA_ROWS = 25;

static inline uint16_t vga_entry(char c, uint8_t color) {
    return (uint16_t)c | ((uint16_t)color << 8);
}

static void vga_clear(uint8_t color) {
    for (size_t y = 0; y < VGA_ROWS; y++) {
        for (size_t x = 0; x < VGA_COLS; x++) {
            VGA[y * VGA_COLS + x] = vga_entry(' ', color);
        }
    }
}

static void vga_write_str(const char* s, uint8_t color, size_t row, size_t col) {
    size_t i = 0;
    while (s[i] && (col + i) < VGA_COLS) {
        VGA[row * VGA_COLS + (col + i)] = vga_entry(s[i], color);
        i++;
    }
}

/* IDT init (from idt64.c) */
extern void idt_init(void);

/* 64-bit kernel entry from boot64.s */
void kmain64(void) {
    uint8_t color = 0x1F; /* bright white on blue */
    vga_clear(color);

    vga_write_str("Mehlªnٱ — Royal CognitiveOS — GOT UM.", color, 2, 8);
    vga_write_str("Long mode active. IDT/GDT initialized.", color, 4, 10);
    vga_write_str("Bump allocator online. Provenance ready.", color, 6, 8);
    vga_write_str("© 2025 Devin B. Royal — All Rights Reserved.", color, 8, 6);

    /* Initialize IDT */
    idt_init();

    /* Initialize a tiny bump allocator region (e.g., 16 MiB .. 64 MiB) */
    kmem_init(0x01000000ULL, 0x04000000ULL);
    void* p = kmem_alloc(4096);
    (void)p;

    /* Idle loop */
    for (;;) {
        __asm__ __volatile__("hlt");
    }
}
