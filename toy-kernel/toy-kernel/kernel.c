/* kernel.c — Tiny freestanding kernel */
/* © 2025 Devin B. Royal — All Rights Reserved. GOT UM. */

#include <stdint.h>
#include <stddef.h>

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
    while (s[i] != '\0' && col + i < VGA_COLS) {
        VGA[row * VGA_COLS + (col + i)] = vga_entry(s[i], color);
        i++;
    }
}

void kmain(void) {
    uint8_t color = 0x07;
    vga_clear(color);
    vga_write_str("Royal CognitiveOS — GOT UM.", color, 2, 10);
    vga_write_str("Minimal demo kernel: VGA text hello.", color, 4, 8);
    vga_write_str("© 2025 Devin B. Royal — All Rights Reserved.", color, 6, 6);

    for (;;) {
        __asm__ __volatile__("hlt");
    }
}
