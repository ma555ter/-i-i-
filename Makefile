NASM      := nasm
NASMFLAGS := -f elf64
CC        := gcc
CFLAGS    := -O3 -march=native -std=c11 -Wall -Wextra
LD        := ld
LDFLAGS   := -shared

BUILD_DIR := build
ASM_STEP  := src/step_cell_avx2.asm
ASM_M504  := src/macrocycle_m504.asm
C_QUAD    := src/quadrant_125_plus_1.c

OBJ_STEP  := $(BUILD_DIR)/step_cell_avx2.o
OBJ_M504  := $(BUILD_DIR)/macrocycle_m504.o
SO_M504   := libm504.so
BIN_QUAD  := $(BUILD_DIR)/m504_quadrant

.PHONY: all clean bench verify

all: $(SO_M504) $(BIN_QUAD)

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

$(OBJ_STEP): $(ASM_STEP) | $(BUILD_DIR)
	$(NASM) $(NASMFLAGS) $< -o $@

$(OBJ_M504): $(ASM_M504) | $(BUILD_DIR)
	$(NASM) $(NASMFLAGS) $< -o $@

$(SO_M504): $(OBJ_M504)
	$(LD) $(LDFLAGS) $< -o $@

$(BIN_QUAD): $(C_QUAD) $(OBJ_STEP) | $(BUILD_DIR)
	$(CC) $(CFLAGS) $^ -o $@

bench: $(SO_M504) $(BIN_QUAD)
	./$(BIN_QUAD)
	python3 sim/bench_m504.py

verify:
	lake build

clean:
	rm -rf $(BUILD_DIR) $(SO_M504) *.o
