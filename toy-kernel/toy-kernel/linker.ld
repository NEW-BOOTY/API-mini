/* linker.ld — place sections and define entry */
/* © 2025 Devin B. Royal — All Rights Reserved. GOT UM. */

ENTRY(_start)

SECTIONS {
  . = 1M;

  .multiboot : { *(.multiboot) }
  .text      : { *(.text*) }
  .rodata    : { *(.rodata*) }
  .data      : { *(.data*) }
  .bss       : {
    *(COMMON)
    *(.bss*)
    . = ALIGN(16);
  }
}
