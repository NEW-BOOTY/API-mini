/* idt64.c — Set up a minimal 64-bit IDT with a default handler
 * © 2025 Devin B. Royal — All Rights Reserved. GOT UM.
 */
#include <stdint.h>

/* IDT entry (64-bit interrupt gate) */
struct __attribute__((packed)) idt_entry {
    uint16_t offset_low;
    uint16_t selector;
    uint8_t  ist;
    uint8_t  type_attr;
    uint16_t offset_mid;
    uint32_t offset_high;
    uint32_t zero;
};

struct __attribute__((packed)) idt_ptr {
    uint16_t limit;
    uint64_t base;
};

#define IDT_SIZE 256
static struct idt_entry idt[IDT_SIZE];

extern void isr_default_stub(void); /* defined in assembly below */
static struct idt_ptr idtp;

/* Write an IDT entry */
static void idt_set_gate(int n, uint64_t handler, uint16_t sel, uint8_t type_attr) {
    idt[n].offset_low  = handler & 0xFFFF;
    idt[n].selector    = sel;
    idt[n].ist         = 0;
    idt[n].type_attr   = type_attr;
    idt[n].offset_mid  = (handler >> 16) & 0xFFFF;
    idt[n].offset_high = (handler >> 32) & 0xFFFFFFFF;
    idt[n].zero        = 0;
}

void idt_init(void) {
    /* Fill all entries with the default handler */
    extern uint16_t gdt_code_selector; /* 0x08 from our 64-bit GDT */
    (void)gdt_code_selector; /* silence unused warning in C; selector fixed below */

    for (int i = 0; i < IDT_SIZE; i++) {
        idt_set_gate(i, (uint64_t)(isr_default_stub), 0x08, 0x8E); /* present, interrupt gate */
    }

    idtp.limit = sizeof(idt) - 1;
    idtp.base  = (uint64_t)&idt;

    /* Load IDT */
    __asm__ __volatile__("lidt %0" : : "m"(idtp));
}

/* Default ISR stub: prints branded message via port I/O (fallback) */
__attribute__((naked)) void isr_default_stub(void) {
    __asm__ __volatile__(
        "pushq %rax\n"
        "pushq %rbx\n"
        "pushq %rcx\n"
        "pushq %rdx\n"
        /* Minimal acknowledgment; real handler would talk to PIC/APIC */
        "movb $0x20, %al\n"
        "outb %al, $0x20\n"
        "popq %rdx\n"
        "popq %rcx\n"
        "popq %rbx\n"
        "popq %rax\n"
        "iretq\n"
    );
}
