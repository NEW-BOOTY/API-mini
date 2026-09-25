/* linker64.ld — link script for 64-bit kernel
 * © 2025 Devin B. Royal — All Rights Reserved. GOT UM.
 */
ENTRY(_start)

SECTIONS {
  /* Load at 1 MiB */
  . = 1M;

  .multiboot2 : {
    *(.multiboot2)
  }

  .text : {
    *(.text*)
  }

  .rodata : {
    *(.rodata*)
  }

  .data : {
    *(.data*)
  }

  .bss : {
    *(COMMON)
    *(.bss*)
    . = ALIGN(16);
  }
}
