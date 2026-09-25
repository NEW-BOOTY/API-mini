/* boot64.s — Multiboot2 header + 32-bit entry → long mode switch
 * © 2025 Devin B. Royal — All Rights Reserved. GOT UM.
 * FIXED for GNU Assembler & GRUB Compatibility
 */

.set MAGIC2,     0xE85250D6     /* Multiboot2 magic */
.set ARCH,       0              /* i386 architecture */

/* Multiboot2 header */
.section .multiboot2
.align 8
header_start:
    .long MAGIC2
    .long ARCH
    .long header_end - header_start
    /* Checksum: -(magic + arch + length) */
    .long 0x100000000 - (MAGIC2 + ARCH + (header_end - header_start))

    /* End Tag (Type 0, Size 8) - REQUIRED */
    .word 0, 0
    .long 8
header_end:

/* 32-bit entry point (GRUB starts us in 32-bit) */
.section .text
.code32
.global _start
.type _start, @function
_start:
    cli

    /* 1. Set up a temporary 32-bit stack */
    mov $stack_top32, %esp

    /* 2. Check for CPUID (Skipped for brevity) */

    /* 3. Setup Page Tables (Runtime setup to avoid linker errors) */
    
    /* Map PML4[0] -> PDPT */
    mov $pdpt, %eax
    or  $0x3, %eax          /* Present + Writable */
    mov %eax, pml4

    /* Map PDPT[0] -> PD */
    mov $pd, %eax
    or  $0x3, %eax
    mov %eax, pdpt

    /* Map PD[0-3] -> 2MB Huge Pages (Identity Map first 8MB) */
    mov $0, %ecx            /* Start at 0 */
    mov $pd, %edi           /* Destination */
    
    /* Entry 0 (0MB) */
    mov $0x83, %eax         /* Present + Write + Huge */
    mov %eax, (%edi)

    /* Entry 1 (2MB) */
    add $0x200000, %eax
    mov %eax, 8(%edi)

    /* Entry 2 (4MB) */
    add $0x200000, %eax
    mov %eax, 16(%edi)

    /* Entry 3 (6MB) */
    add $0x200000, %eax
    mov %eax, 24(%edi)

    /* 4. Enable PAE */
    mov %cr4, %eax
    or  $0x20, %eax
    mov %eax, %cr4

    /* 5. Load CR3 (PML4) */
    mov $pml4, %eax
    mov %eax, %cr3

    /* 6. Enable Long Mode in EFER */
    mov $0xC0000080, %ecx
    rdmsr
    or  $0x100, %eax
    wrmsr

    /* 7. Enable Paging */
    mov %cr0, %eax
    or  $0x80000000, %eax
    mov %eax, %cr0

    /* 8. Load 64-bit GDT */
    lgdt gdt64_desc

    /* 9. Far jump to 64-bit code */
    ljmp $0x08, $_long_mode_start

/* 64-bit code starts here */
.code64
_long_mode_start:
    cli
    /* Set up a 64-bit stack */
    mov $stack_top64, %rsp

    /* Zero out 32-bit data segments */
    mov $0, %ax
    mov %ax, %ds
    mov %ax, %es
    mov %ax, %fs
    mov %ax, %gs
    mov %ax, %ss

    /* Call 64-bit C kernel main */
    /* NOTE: 'extern' removed. Just call it. */
    call kmain64

.hang:
    hlt
    jmp .hang

/* ------------------------------------------------------------------------- */
/* GDT Data */
.align 8
gdt64:
    .quad 0                   /* Null */
    .quad 0x00AF9A0000000000  /* Code */
    .quad 0x00AF920000000000  /* Data */
gdt64_desc:
    .word . - gdt64 - 1
    .quad gdt64

/* Page Table Memory Reservation (initialized in code) */
.section .bss
.align 4096
pml4:
    .skip 4096
pdpt:
    .skip 4096
pd:
    .skip 4096

/* Stacks */
.align 16
stack32:
    .skip 4096
stack_top32:
stack64:
    .skip 4096
stack_top64: