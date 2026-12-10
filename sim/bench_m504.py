#!/usr/bin/env python3
import ctypes
import mmap
import subprocess
import time
from pathlib import Path

ROOT_DIR  = Path(__file__).resolve().parent.parent
SRC_DIR   = ROOT_DIR / "src"
BUILD_DIR = ROOT_DIR / "build"

ASM_FILE  = SRC_DIR / "macrocycle_m504.asm"
OBJ_FILE  = BUILD_DIR / "macrocycle_m504.o"
SO_FILE   = ROOT_DIR / "libm504.so"

NUM_BLOCKS    = 21
LANES_PER_BLK = 8
TOTAL_CELLS   = NUM_BLOCKS * LANES_PER_BLK
ARENA_BYTES   = NUM_BLOCKS * 256

class CellBlock8(ctypes.Structure):
    _fields_ = [
        ("phase",          ctypes.c_uint32 * 8),
        ("mod_4",          ctypes.c_uint32 * 8),
        ("direction",      ctypes.c_uint32 * 8),
        ("entropy_arrow",  ctypes.c_uint32 * 8),
        ("next_unpack",    ctypes.c_uint32 * 8),
        ("next_archive",   ctypes.c_uint32 * 8),
        ("turns_to_close", ctypes.c_uint32 * 8),
        ("closed",         ctypes.c_uint32 * 8),
    ]

def ensure_compiled() -> None:
    if not ASM_FILE.exists():
        raise FileNotFoundError(f"Не найден исходный файл {ASM_FILE}")

    needs_build = (
        not SO_FILE.exists()
        or SO_FILE.stat().st_mtime < ASM_FILE.stat().st_mtime
    )
    if not needs_build:
        print(f"[1/3] Используется актуальная сборка: {SO_FILE.relative_to(ROOT_DIR)}")
        return

    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    print(f"[1/3] Компиляция {ASM_FILE.relative_to(ROOT_DIR)} -> {SO_FILE.relative_to(ROOT_DIR)}...")
    subprocess.run(["nasm", "-f", "elf64", str(ASM_FILE), "-o", str(OBJ_FILE)], check=True)
    subprocess.run(["ld", "-shared", str(OBJ_FILE), "-o", str(SO_FILE)], check=True)

def init_arena(blocks_array, asymmetric: bool = True) -> None:
    for b in range(NUM_BLOCKS):
        blk = blocks_array[b]
        for lane in range(LANES_PER_BLK):
            init_phase = 1 if (not asymmetric or lane < 4) else 0
            blk.phase[lane]          = init_phase
            blk.mod_4[lane]          = init_phase & 3
            blk.direction[lane]      = 0
            blk.entropy_arrow[lane]  = 0
            blk.next_unpack[lane]    = 2
            blk.next_archive[lane]   = 0
            blk.turns_to_close[lane] = 3
            blk.closed[lane]         = 0

def main() -> None:
    ensure_compiled()

    lib = ctypes.CDLL(str(SO_FILE))
    run_macrocycle_m504 = lib.run_macrocycle_m504
    run_macrocycle_m504.argtypes = [ctypes.c_void_p, ctypes.POINTER(ctypes.c_uint32)]
    run_macrocycle_m504.restype  = ctypes.c_uint32

    benchmark_macrocycle_m504 = lib.benchmark_macrocycle_m504
    benchmark_macrocycle_m504.argtypes = [
        ctypes.c_void_p,
        ctypes.c_uint64,
        ctypes.POINTER(ctypes.c_uint64),
    ]
    benchmark_macrocycle_m504.restype = ctypes.c_uint64

    mm = mmap.mmap(-1, ARENA_BYTES, prot=mmap.PROT_READ | mmap.PROT_WRITE)
    arena_addr = ctypes.addressof(ctypes.c_char.from_buffer(mm))
    assert arena_addr % 32 == 0

    ArenaType = CellBlock8 * NUM_BLOCKS
    arena = ArenaType.from_address(arena_addr)
    trace = (ctypes.c_uint32 * 3)()

    print("\n[2/3] Верификация кривой Пейджа и закрытия кольца M_504 (168 ячеек)...")
    init_arena(arena, asymmetric=True)
    s_init = NUM_BLOCKS * 4
    closed_count = run_macrocycle_m504(arena_addr, trace)

    print(f"  Старт (t = 0)  : S_AB = {s_init:2d} бит")
    print(f"  Такт 1 (t = 1) : S_AB = {trace[0]:2d} бит")
    print(f"  Такт 2 (t = 2) : S_AB = {trace[1]:2d} бит")
    print(f"  Такт 3 (t = 3) : S_AB = {trace[2]:2d} бит")
    print(f"  Закрыто ячеек  : {closed_count} / {TOTAL_CELLS}")

    assert closed_count == TOTAL_CELLS
    assert trace[2] == 0
    for b in range(NUM_BLOCKS):
        for lane in range(LANES_PER_BLK):
            assert arena[b].closed[lane] == 1
            assert arena[b].turns_to_close[lane] == 0

    print("  [OK] Инварианты замкнутого кольца и рекогеренции подтверждены!")

    ITERATIONS = 5_000_000
    tsc_cycles = ctypes.c_uint64(0)
    print(f"\n[3/3] Запуск чистого ASM-бенчмарка с RDTSC ({ITERATIONS:,} макроциклов M_504)...")
    benchmark_macrocycle_m504(arena_addr, 20_000, None)

    t0 = time.perf_counter_ns()
    total_closed = benchmark_macrocycle_m504(arena_addr, ITERATIONS, ctypes.byref(tsc_cycles))
    t1 = time.perf_counter_ns()

    assert total_closed == ITERATIONS * TOTAL_CELLS

    total_ns = t1 - t0
    total_cell_steps = ITERATIONS * 504
    ns_per_macrocycle = total_ns / ITERATIONS
    mcells_per_sec = (total_cell_steps / (total_ns / 1e9)) / 1e6
    cycles_per_macrocycle = tsc_cycles.value / ITERATIONS
    cycles_per_cell_step  = tsc_cycles.value / total_cell_steps

    print(f"  Чистое время 1 макроцикла M_504 (504 перехода): {ns_per_macrocycle:.2f} нс")
    print(f"  Аппаратные такты на 1 макроцикл M_504        : {cycles_per_macrocycle:.1f} тактов TSC")
    print(f"  Стоимость 1 перехода ячейки (cycles / cell)   : {cycles_per_cell_step:.3f} такта / ячейку")
    print(f"  Пропускная способность ядра                   : {mcells_per_sec:.2f} млн переходов / сек")
    mm.close()

if __name__ == "__main__":
    main()
