/* boot64.s — Multiboot2 header + 32-bit entry → long mode switch
 * © 2025 Devin B. Royal — All Rights Reserved. GOT UM.
 */

.set ALIGN,      1<<0
.set MEMINFO,    1<<1
.set FLAGS,      ALIGN | MEMINFO
.set MAGIC2,     0xE85250D6     /* Multiboot2 magic */
.set ARCH,       0              /* i386 architecture */
.set HEADER_LEN, 24

/* Multiboot2 header */
.section .multiboot2
.align 8
.long MAGIC2
.long ARCH
.long HEADER_LEN
.long 0                /* checksum: sum of u32 fields must be 0 */

/* 32-bit entry point (GRUB starts us in 32-bit) */
.section .text
.code32
.global _start
.type _start, @function
_start:
    cli

    /* Set up a temporary 32-bit stack */
    mov $stack_top32, %esp

    /* Load a 32-bit GDT (flat) to enter protected mode cleanly (already in pmode under GRUB) */
    lgdt gdt32_desc

    /* Enable PAE for 64-bit paging */
    mov %cr4, %eax
    or  $0x20, %eax        /* CR4.PAE */
    mov %eax, %cr4

    /* Set up page tables (PML4/PDPT/PD) identity map first 1 GiB) */
    mov $pml4, %eax
    mov %eax, %cr3

    /* Enable Long Mode in EFER */
    mov $0xC0000080, %ecx    /* IA32_EFER MSR */
    rdmsr
    or  $0x00000100, %eax    /* EFER.LME */
    wrmsr

    /* Enable paging (CR0.PG) and protection (CR0.PE already set) */
    mov %cr0, %eax
    or  $0x80000000, %eax    /* PG */
    mov %eax, %cr0

    /* Load 64-bit GDT and do far jump to 64-bit entry */
    lgdt gdt64_desc
    /* Far jump to 64-bit code segment: selector 0x08 */
    ljmp $0x08, $_long_mode_start

/* 64-bit code starts here */
.code64
.global _long_mode_start
.type _long_mode_start, @function
_long_mode_start:
    cli
    /* Set up a 64-bit stack */
    movabs $stack_top64, %rsp

    /* Load IDT (will be updated by C code) */
    lea idt64_desc(%rip), %rax
    lidt (%rax)

    /* Call 64-bit C kernel main */
    extern kmain64
    call kmain64

.hang:
    hlt
    jmp .hang

/* ------------------------------------------------------------------------- */
/* 32-bit GDT (flat) */
.align 8
gdt32:
    .quad 0x0000000000000000      /* Null */
    .quad 0x00CF9A000000FFFF      /* Code */
    .quad 0x00CF92000000FFFF      /* Data */
gdt32_desc:
    .word (gdt32_end - gdt32 - 1)
    .long gdt32
gdt32_end:

/* 64-bit GDT: null, 64-bit code, 64-bit data */
.align 8
gdt64:
    .quad 0x0000000000000000              /* Null */
    .quad 0x00AF9A0000000000              /* Code: present, exec, read, long=1 (bits in access/flags) */
    .quad 0x00AF920000000000              /* Data: present, read/write */
gdt64_desc:
    .word (gdt64_end - gdt64 - 1)
    .quad gdt64
gdt64_end:

/* IDT placeholder; C will fill entries and reload */
.align 16
idt64_ptr:
    .quad 0
idt64_desc:
    .word 0
    .quad idt64_ptr

/* ------------------------------------------------------------------------- */
/* 64-bit page tables: identity map low 1 GiB (2 MiB pages) */
.align 4096
pml4:
    .quad pdpt | 0x03

.align 4096
pdpt:
    .quad pd | 0x03
    .quad 0
    .quad 0
    .quad 0

.align 4096
/* 2MiB pages: map 0..1GiB */
pd:
    .quad (0x00000000) | (1<<7) | 0x03       /* PS=1 (2MiB), present, writable */
    .quad (0x00200000) | (1<<7) | 0x03
    .quad (0x00400000) | (1<<7) | 0x03
    .quad (0x00600000) | (1<<7) | 0x03
    /* Repeat up to 1GiB; minimal demo maps first 8MiB for simplicity */
    .fill 508,8,0

/* Stacks */
.bss
.align 16
.global stack_top32
.global stack_top64
stack32:
    .skip 16384
stack_top32:
stack64:
    .skip 32768
stack_top64:
