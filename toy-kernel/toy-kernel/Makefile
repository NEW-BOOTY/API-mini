# Makefile — build toy kernel
# © 2025 Devin B. Royal — All Rights Reserved. GOT UM.

SHELL := /usr/bin/env bash
CC := i686-elf-gcc
LD := i686-elf-ld
AS := i686-elf-as
OBJCOPY := i686-elf-objcopy

CFLAGS := -std=gnu99 -ffreestanding -O2 -Wall -Wextra -fno-exceptions -fno-rtti -m32
LDFLAGS := -nostdlib -melf_i386

OUT := out
ISO := iso

.PHONY: all clean run deps

all: deps $(OUT)/kernel.bin $(OUT)/royal.iso

deps:
    @mkdir -p $(OUT) $(ISO)/boot/grub
    @command -v grub-mkrescue >/dev/null || echo "[INFO] Install grub tools (grub-mkrescue)."
    @command -v $(CC) >/dev/null || echo "[INFO] Install cross toolchain i686-elf-gcc."

$(OUT)/boot.o: boot.s
    $(AS) -32 -o $@ $<

$(OUT)/kernel.o: kernel.c
    $(CC) $(CFLAGS) -c -o $@ $<

$(OUT)/kernel.elf: $(OUT)/boot.o $(OUT)/kernel.o linker.ld
    $(LD) $(LDFLAGS) -T linker.ld -o $@ $(OUT)/boot.o $(OUT)/kernel.o

$(OUT)/kernel.bin: $(OUT)/kernel.elf
    $(OBJCOPY) -O binary $< $@

$(OUT)/royal.iso: $(OUT)/kernel.bin iso/boot/grub/grub.cfg
    cp $(OUT)/kernel.bin $(ISO)/boot/kernel.bin
    grub-mkrescue -o $(OUT)/royal.iso $(ISO)

run: $(OUT)/royal.iso
    qemu-system-i386 -m 256 -cdrom $(OUT)/royal.iso -serial stdio

clean:
    rm -rf $(OUT) $(ISO)/boot/kernel.bin
