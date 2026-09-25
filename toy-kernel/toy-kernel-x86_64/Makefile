# Makefile — 64-bit long-mode kernel build and run
# © 2025 Devin B. Royal — All Rights Reserved. GOT UM.
# Signature: Mehlªnٱ

# --- Configuration ---
# Detect OS for toolchain hints
OS_NAME := $(shell uname -s)

# Cross-compiler prefix (Adjust if using Homebrew or different location)
CROSS_COMPILE ?= x86_64-elf-
CC := $(CROSS_COMPILE)gcc
LD := $(CROSS_COMPILE)ld
AS := $(CROSS_COMPILE)as
OBJCOPY := $(CROSS_COMPILE)objcopy

# Compiler Flags
CFLAGS := -std=gnu11 -ffreestanding -O2 -Wall -Wextra -mno-red-zone -mgeneral-regs-only
LDFLAGS := -nostdlib -z max-page-size=0x1000

# Directories
OUT := out
ISO_DIR := iso

.PHONY: all deps clean run

all: deps $(OUT)/royal64.iso

# --- Dependencies & Setup ---
deps:
	@mkdir -p $(OUT) $(ISO_DIR)/boot/grub
	@command -v $(CC) >/dev/null || (echo "[ERROR] Cross-compiler '$(CC)' not found. Run: brew install x86_64-elf-gcc" && exit 1)
	@command -v xorriso >/dev/null || (echo "[ERROR] xorriso not found. Run: brew install xorriso" && exit 1)
	@# We skip checking for grub-mkrescue on macOS because we can use xorriso directly.
# --- Compilation ---

$(OUT)/boot64.o: boot64.s
	@echo "[ASM] $<"
	@$(AS) -o $@ $<

$(OUT)/kernel64.o: kernel64.c memory.h
	@echo "[CC] $<"
	@$(CC) $(CFLAGS) -c -o $@ $<

$(OUT)/idt64.o: idt64.c
	@echo "[CC] $<"
	@$(CC) $(CFLAGS) -c -o $@ $<

$(OUT)/paging64.o: paging64.c memory.h
	@echo "[CC] $<"
	@$(CC) $(CFLAGS) -c -o $@ $<

# --- Linking ---

# We produce an ELF file. GRUB loads ELF natively. 
# Do NOT strip to binary unless you have a specific stage-2 loader.
$(OUT)/kernel.bin: $(OUT)/boot64.o $(OUT)/kernel64.o $(OUT)/idt64.o $(OUT)/paging64.o linker64.ld
	@echo "[LD] Linking Kernel..."
	@$(LD) $(LDFLAGS) -T linker64.ld -o $@ $(OUT)/boot64.o $(OUT)/kernel64.o $(OUT)/idt64.o $(OUT)/paging64.o

# --- ISO Generation ---

# Auto-generate GRUB config if missing
$(ISO_DIR)/boot/grub/grub.cfg:
	@echo "[CFG] Generating GRUB config..."
	@mkdir -p $(ISO_DIR)/boot/grub
	@echo 'set timeout=0' > $@
	@echo 'set default=0' >> $@
	@echo 'menuentry "Royal CognitiveOS" {' >> $@
	@echo '    multiboot2 /boot/kernel.bin' >> $@
	@echo '    boot' >> $@
	@echo '}' >> $@

$(OUT)/royal64.iso: $(OUT)/kernel.bin $(ISO_DIR)/boot/grub/grub.cfg
	@echo "[ISO] Packaging Ritual..."
	@cp $(OUT)/kernel.bin $(ISO_DIR)/boot/kernel.bin
	@# Use xorriso directly if grub-mkrescue fails, but try standard way first
	@grub-mkrescue -o $(OUT)/royal64.iso $(ISO_DIR) 2> /dev/null || \
	 xorriso -as mkisofs -b boot/grub/grub.cfg -no-emul-boot -boot-load-size 4 -boot-info-table -o $(OUT)/royal64.iso $(ISO_DIR)
	@echo "[ISO] Artifact Ready: $@"

# --- Run ---

run: $(OUT)/royal64.iso
	@echo "[RUN] QEMU Ritual..."
	@qemu-system-x86_64 -m 512 -cdrom $(OUT)/royal64.iso -serial stdio -display none

clean:
	rm -rf $(OUT) $(ISO_DIR)