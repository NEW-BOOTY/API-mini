# Makefile — 64-bit long-mode kernel build and run
# © 2025 Devin B. Royal — All Rights Reserved. GOT UM.

SHELL := /usr/bin/env bash
CC := x86_64-elf-gcc
LD := x86_64-elf-ld
AS := x86_64-elf-as
OBJCOPY := x86_64-elf-objcopy

CFLAGS := -std=gnu11 -ffreestanding -O2 -Wall -Wextra -mno-red-zone -mgeneral-regs-only
LDFLAGS := -nostdlib

OUT := out
ISO := iso

.PHONY: all deps clean run

all: deps $(OUT)/kernel.bin $(OUT)/royal64.iso

deps:
    @mkdir -p $(OUT) $(ISO)/boot/grub
    @command -v grub-mkrescue >/dev/null || echo "[INFO] Install grub tools (grub-mkrescue)."
    @command -v $(CC) >/dev/null || echo "[INFO] Install cross toolchain x86_64-elf-gcc/binutils."

$(OUT)/boot64.o: boot64.s
    $(AS) -o $@ $<

$(OUT)/kernel64.o: kernel64.c memory.h
    $(CC) $(CFLAGS) -c -o $@ $<

$(OUT)/idt64.o: idt64.c
    $(CC) $(CFLAGS) -c -o $@ $<

$(OUT)/paging64.o: paging64.c memory.h
    $(CC) $(CFLAGS) -c -o $@ $<

$(OUT)/kernel.elf: $(OUT)/boot64.o $(OUT)/kernel64.o $(OUT)/idt64.o $(OUT)/paging64.o linker64.ld
    $(LD) $(LDFLAGS) -T linker64.ld -o $@ $(OUT)/boot64.o $(OUT)/kernel64.o $(OUT)/idt64.o $(OUT)/paging64.o

$(OUT)/kernel.bin: $(OUT)/kernel.elf
    $(OBJCOPY) -O binary $< $@

$(OUT)/royal64.iso: $(OUT)/kernel.bin iso/boot/grub/grub.cfg
    cp $(OUT)/kernel.bin $(ISO)/boot/kernel.bin
    grub-mkrescue -o $(OUT)/royal64.iso $(ISO)

run: $(OUT)/royal64.iso
    qemu-system-x86_64 -m 512 -cdrom $(OUT)/royal64.iso -serial stdio

clean:
    rm -rf $(OUT) $(ISO)/boot/kernel.bin
