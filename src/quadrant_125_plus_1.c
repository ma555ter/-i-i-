#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <stdio.h>
#include <immintrin.h>

extern uint32_t step_cell_avx2(void *block8);

typedef struct __attribute__((aligned(32))) {
    uint32_t phase[8];
    uint32_t mod_4[8];
    uint32_t direction[8];
    uint32_t entropy_arrow[8];
    uint32_t next_unpack[8];
    uint32_t next_archive[8];
    uint32_t turns_to_close[8];
    uint32_t closed[8];
} CellBlock8;

typedef struct __attribute__((aligned(32))) {
    CellBlock8 blocks[16];
} QuadrantArena128;

static inline uint32_t coord_to_flat(uint32_t c, uint32_t h, uint32_t G) {
    return c * 25u + h * 5u + G;
}

static inline void set_slot(QuadrantArena128 *arena, uint32_t slot,
                            uint32_t phase, uint32_t closed) {
    uint32_t b = slot >> 3;
    uint32_t l = slot & 7u;
    arena->blocks[b].phase[l]          = phase;
    arena->blocks[b].mod_4[l]          = phase & 3u;
    arena->blocks[b].direction[l]      = 0u;
    arena->blocks[b].entropy_arrow[l]  = 0u;
    arena->blocks[b].next_unpack[l]    = 2u;
    arena->blocks[b].next_archive[l]   = 0u;
    arena->blocks[b].turns_to_close[l] = closed ? 0u : 3u;
    arena->blocks[b].closed[l]         = closed;
}

void init_quadrant_125_plus_1(QuadrantArena128 *arena, uint32_t quadrant_z4) {
    for (uint32_t c = 0; c < 5; ++c) {
        for (uint32_t h = 0; h < 5; ++h) {
            for (uint32_t G = 0; G < 5; ++G) {
                uint32_t idx = coord_to_flat(c, h, G);
                uint32_t init_phase = (idx == 62u) ? 0u : 1u;
                set_slot(arena, idx, init_phase, 0u);
            }
        }
    }
    set_slot(arena, 125u, quadrant_z4 & 3u, 0u);
    set_slot(arena, 126u, 0u, 1u);
    set_slot(arena, 127u, 0u, 1u);
}

void diffuse_cube_and_sync_gate_avx2(QuadrantArena128 *arena) {
    uint32_t p_src[128] __attribute__((aligned(32)));
    uint32_t p_dst[128] __attribute__((aligned(32)));

    const __m256i v_one = _mm256_set1_epi32(1);
    __m256i v_parity_acc = _mm256_setzero_si256();

    for (uint32_t b = 0; b < 16; ++b) {
        __m256i vp = _mm256_load_si256((const __m256i *)arena->blocks[b].phase);
        _mm256_store_si256((__m256i *)&p_src[b * 8], vp);
        _mm256_store_si256((__m256i *)&p_dst[b * 8], vp);
        if (b == 15) {
            const __m256i mask_125 = _mm256_setr_epi32(-1, -1, -1, -1, -1, 0, 0, 0);
            vp = _mm256_and_si256(vp, mask_125);
        }
        v_parity_acc = _mm256_xor_si256(v_parity_acc, vp);
    }

    __m256i v_lsb = _mm256_and_si256(v_parity_acc, v_one);
    __m256i v_cmp = _mm256_cmpeq_epi32(v_lsb, v_one);
    uint32_t parity_mask = (uint32_t)_mm256_movemask_ps(_mm256_castsi256_ps(v_cmp));
    uint32_t global_parity = (uint32_t)__builtin_popcount(parity_mask) & 1u;

    for (uint32_t offset = 0; offset < 96; offset += 8) {
        __m256i v_src = _mm256_load_si256((const __m256i *)&p_src[offset]);
        __m256i v_cur = _mm256_loadu_si256((const __m256i *)&p_dst[offset + 25]);
        __m256i v_mod = _mm256_and_si256(v_src, v_one);
        _mm256_storeu_si256((__m256i *)&p_dst[offset + 25], _mm256_xor_si256(v_cur, v_mod));
    }
    for (uint32_t i = 96; i < 100; ++i) {
        p_dst[i + 25] ^= (p_src[i] & 1u);
    }

    const __m256i v_rev = _mm256_setr_epi32(7, 6, 5, 4, 3, 2, 1, 0);
    for (uint32_t k = 0; k < 24; k += 8) {
        uint32_t src_pos = 100u + k;
        uint32_t dst_pos = 24u - (k + 7u);
        __m256i v_edge = _mm256_loadu_si256((const __m256i *)&p_src[src_pos]);
        __m256i v_flip = _mm256_permutevar8x32_epi32(v_edge, v_rev);
        __m256i v_mod  = _mm256_and_si256(v_flip, v_one);
        __m256i v_cur  = _mm256_loadu_si256((const __m256i *)&p_dst[dst_pos]);
        _mm256_storeu_si256((__m256i *)&p_dst[dst_pos], _mm256_xor_si256(v_cur, v_mod));
    }
    p_dst[0]   ^= (p_src[124] & 1u);
    p_dst[125] ^= global_parity;

    for (uint32_t b = 0; b < 16; ++b) {
        __m256i vp = _mm256_load_si256((const __m256i *)&p_dst[b * 8]);
        _mm256_store_si256((__m256i *)arena->blocks[b].phase, vp);
    }
}

uint32_t step_quadrant_avx2(QuadrantArena128 *arena, uint32_t *total_closed_out) {
    diffuse_cube_and_sync_gate_avx2(arena);
    uint32_t total_entropy = 0u;
    uint32_t total_closed  = 0u;
    for (uint32_t b = 0; b < 16; ++b) {
        uint32_t closed_mask = 0u;
        uint32_t block_entropy = 0u;
        __asm__ volatile (
            "call step_cell_avx2"
            : "=a" (closed_mask), "=d" (block_entropy)
            : "D" (&arena->blocks[b])
            : "rcx", "ymm0", "ymm1", "ymm2", "ymm3", "ymm4", "ymm5",
              "ymm6", "ymm7", "ymm8", "ymm9", "ymm10", "ymm11",
              "ymm12", "ymm13", "ymm14", "ymm15", "memory"
        );
        total_entropy += block_entropy;
        total_closed  += (uint32_t)__builtin_popcount(closed_mask);
    }
    if (total_closed_out) {
        *total_closed_out = (total_closed >= 2u) ? (total_closed - 2u) : 0u;
    }
    return total_entropy;
}

int main(void) {
    QuadrantArena128 *arena = NULL;
    if (posix_memalign((void **)&arena, 32, sizeof(QuadrantArena128)) != 0 || !arena) {
        return 1;
    }
    const uint32_t z4_orbit[4] = {1u, 0u, 2u, 3u};
    for (uint32_t q = 0; q < 4; ++q) {
        init_quadrant_125_plus_1(arena, z4_orbit[q]);
        printf("=== Quadrant %u (Z_4 phase = %u, 125 + 1 = 126 nodes) ===\n", q, z4_orbit[q]);
        for (uint32_t tick = 0; tick < 3; ++tick) {
            uint32_t closed_active = 0u;
            uint32_t s_ab = step_quadrant_avx2(arena, &closed_active);
            uint32_t center_phase = arena->blocks[62 >> 3].phase[62 & 7u];
            uint32_t gate_phase   = arena->blocks[15].phase[5];
            printf("  Tick %u: S_AB = %2u | center(62) = %u | gate(!i,125) = %u | closed = %u/126\n",
                   tick + 1, s_ab, center_phase, gate_phase, closed_active);
        }
    }
    free(arena);
    return 0;
}
