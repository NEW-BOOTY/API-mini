/* boot.s — Multiboot header + entry stub */
/* © 2025 Devin B. Royal — All Rights Reserved. GOT UM. */

.set ALIGN,    1<<0
.set MEMINFO,  1<<1
.set FLAGS,    ALIGN | MEMINFO
.set MAGIC,    0x1BADB002
.set CHECKSUM, -(MAGIC + FLAGS)

.section .multiboot
.align 4
.long MAGIC
.long FLAGS
.long CHECKSUM

.section .text
.global _start
.type _start, @function
_start:
  cli
  extern stack_top
  mov $stack_top, %esp
  extern kmain
  call kmain

.hang:
  hlt
  jmp .hang

.section .bss
.align 16
.global stack_bottom
.global stack_top
stack_bottom:
  .skip 16384   /* 16 KiB stack */
stack_top:
