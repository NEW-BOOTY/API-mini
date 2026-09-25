CC=gcc
CFLAGS=-Wall -Wextra -O2
TARGET=../../bin/break_tool

all: $(TARGET)

$(TARGET): chimera_core.c
	$(CC) $(CFLAGS) -o $@ $<

clean:
	rm -f $(TARGET)
