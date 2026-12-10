# 見ざる!i 聞かざる!i 言わざる — Three Monkeys (c, h, G) & Macrocycle M₅₀₄

[![Lean 4 Verified](https://shields.io)](proofs/VerifyM504.lean)
[![AVX2 Benchmarks](https://shields.io)](sim/bench_m504.py)
[![License: MIT](https://shields.io)](LICENSE)

A closed, observer-free discrete automaton in pure **x86-64 AVX2 assembly** with **zero-dependency Lean 4 formal verification**, bridging the Bronstein **cGh-cube**, the **Page curve** of entanglement entropy, and the **M₅₀₄ = 3 × 168 = 4 × (5³ + 1)** macrocycle architecture via the non-binary operator **`!i`** (*Staccato !¡ Legato*).

---

## 1. Conceptual & Physical Mapping (c, h, G)

In a closed system without an external observer, the three monkeys cease to be limits of perception and act as **internal structural invariants** maintaining unitarity and preventing information loss:

| Symbol | Constant | Physical Role (Closed Loop) | Page Curve Dynamics | x86-64 AVX2 Implementation |
| :--- | :---: | :--- | :--- | :--- |
| **見ざる** (*Mizaru*) | **c** | Finite causal propagation (`v ≤ c`), no instantaneous action at a distance. | **Unpack phase:** local entanglement grows, thermodynamic arrow points forward. | Deterministic 1-tick step (`step_cell_avx2`) & cross-lane swap (`vpermq 0x4E`). |
| **聞かざる** (*Kikazaru*) | **h** | Discrete phase-space quantization (\(\mathbb{Z}_4\)), preventing infinite state subdivision. | **Archive phase:** unitary quantum interference restores pure state (`S_AB → 0`). | Branchless sign inversion (`neg/xor/sub & 3`) and target-phase mutator (`next_unpack`). |
| **言わざる** (*Iwazaru*) | **G** | Holographic horizon closure; zero bit leakage outside the manifold. | **Turnaround (Page time):** buffer saturation, entropy arrow inversion ("Pyramid"). | Entry into `phase = 0`, `entropy_arrow` flip, internal clock `turns_to_close = 3`. |
| **Operator `!i`** | **Ω = 0/0** | Non-binary transition between discrete step (*Staccato*) and continuous orbit (*Legato*). | Lossless quadrant switching without Landauer bit erasure. | Branchless index blend (`vpblendvb`) & sync gate slot `125` in `4 × (5³ + 1)`. |

---

## 2. Algebraic Decomposition of M₅₀₄

The macrocycle **504** admits two dual decompositions unified in this repository:
1. **Dynamic Orbit (`3 × 168`):** 3 internal clock steps (`3 → 2 → 1 → 0`) across 168 symmetries of the Fano plane PSL(2,7) (21 AVX2 SoA blocks × 8 lanes = 5,376 bytes L1-resident arena, closed ring `20 → 0`).
2. **Volumetric Quadrant (`4 × (5³ + 1) = 4 × 126`):** 4 states of the phase ring \(\mathbb{Z}_4\) (`1 → 0 → 2 → 3`) driving a **5 × 5 × 5 Klein-bottle cube** (125 cells centered at `(0,0,0)` / index `62`) plus **1 singular sync gate (`!i`)** at slot `125`.

---

## 3. Repository Structure

```text
├── src/
│   ├── step_cell_avx2.asm       # 8-lane SoA branchless automaton with A <-> B exchange
│   ├── macrocycle_m504.asm      # Closed 168-cell ring (20 -> 0) + serialized RDTSC benchmark
│   └── quadrant_125_plus_1.c    # C11/AVX2 5x5x5 Klein cube + sync gate (!i) wrapper
├── proofs/
│   └── VerifyM504.lean          # Complete Lean 4 proofs (0 sorry, bv_decide & omega)
├── sim/
│   └── bench_m504.py            # Page curve verification & hardware TSC benchmark runner
├── Makefile
├── lakefile.lean
├── lean-toolchain
└── .github/workflows/ci.yml
```

---

## 4. Build, Benchmark & Formal Verification

### Prerequisites
* **x86-64 CPU with AVX2** (Linux)
* `nasm`, `gcc`, `make`, `python3`
* **Lean 4** (`elan` / `lake`, toolchain `v4.14.0`)

### Quick Start
```bash
# 1. Compile AVX2 assembly, shared library (libm504.so), and C quadrant runner
make all

# 2. Run 5x5x5+1 quadrant simulation & M_504 Page curve + RDTSC benchmark
make bench

# 3. Run zero-sorry Lean 4 formal verification
make verify
```

---

## 5. Ecosystem Integration (`ma555ter`)
* **L0 • Formal Basis:** [`Euler-Kernel-Lean4`](https://github.com) • [`OctoVec`](https://github.com) • [`FractalKlein`](https://github.com)
* **L1 • System Core:** [`Euler-Kernel`](https://github.com) • [`Da-Vinchi-Gaudi`](https://github.com)
* **L3 • Cosmology & Information:** [`Goryunov-Hawking-Universe`](https://github.com) • [`Information-i-Gravitation`](https://github.com)
