section .rodata
    align 32
    vec_one:        times 8 dd 1
    vec_three:      times 8 dd 3

section .text
    global run_macrocycle_m504
    global benchmark_macrocycle_m504

run_macrocycle_m504:
    push    rbx
    push    r12
    push    r13
    push    r14

    mov     r12, rdi
    mov     r13, rsi

    vmovdqa ymm8,  [rel vec_one]
    vmovdqa ymm9,  [rel vec_three]
    vpxor   ymm10, ymm10, ymm10

    ; Замыкание кольца 20 -> 0 (offset = 20*256 + 7*4 = 5148)
    mov     r10d, [r12 + 5148]
    and     r10d, 1

    xor     r14d, r14d

.tick_loop:
    mov     rbx, r12
    mov     ecx, 21
    xor     r8d, r8d
    xor     r9d, r9d

.block_loop:
    vmovdqa ymm0,  [rbx + 0]
    vmovdqa ymm3,  [rbx + 96]
    vmovdqa ymm4,  [rbx + 128]
    vmovdqa ymm5,  [rbx + 160]
    vmovdqa ymm6,  [rbx + 192]
    vmovdqa ymm7,  [rbx + 224]

    vpcmpeqd ymm11, ymm7, ymm10
    vptest   ymm11, ymm11
    jz       .block_done

    vmovd    xmm14, r10d
    vpand    ymm14, ymm14, ymm11
    vpxor    ymm0,  ymm0,  ymm14

    vpermq   ymm14, ymm0, 0x4E
    vpand    ymm14, ymm14, ymm8
    vpand    ymm14, ymm14, ymm11
    vpxor    ymm15, ymm0,  ymm14

    vpand    ymm12, ymm15, ymm8
    vpcmpeqd ymm13, ymm12, ymm8
    vpblendvb ymm14, ymm4, ymm5, ymm13

    vpxor    ymm15, ymm12, ymm8
    vpand    ymm15, ymm15, ymm11
    vpaddd   ymm4,  ymm4,  ymm15

    vpcmpeqd ymm15, ymm3, ymm8
    vpxor    ymm1,  ymm14, ymm15
    vpsubd   ymm1,  ymm1,  ymm15
    vpand    ymm1,  ymm1,  ymm9

    vpand    ymm15, ymm12, ymm11
    vpxor    ymm3,  ymm3,  ymm15

    vpxor    ymm2,  ymm12, ymm8

    vpaddd   ymm6,  ymm6,  ymm11
    vpcmpeqd ymm15, ymm6, ymm10
    vpand    ymm15, ymm15, ymm8
    vpor     ymm7,  ymm7,  ymm15

    vpblendvb ymm0, ymm0, ymm14, ymm11
    vmovdqa  [rbx + 0],   ymm0
    vmovdqa  [rbx + 32],  ymm1
    vmovdqa  [rbx + 64],  ymm2
    vmovdqa  [rbx + 96],  ymm3
    vmovdqa  [rbx + 128], ymm4
    vmovdqa  [rbx + 192], ymm6
    vmovdqa  [rbx + 224], ymm7

.block_done:
    vextracti128 xmm1, ymm0, 1
    vpextrd  r10d, xmm1, 3
    and      r10d, 1

    vpcmpeqd xmm2, xmm0, xmm1
    vmovmskps edx, xmm2
    xor      edx, 0x0F
    popcnt   edx, edx
    add      r8d, edx

    vpcmpeqd ymm15, ymm7, ymm8
    vmovmskps eax, ymm15
    popcnt   eax, eax
    add      r9d, eax

    add      rbx, 256
    dec      ecx
    jnz      .block_loop

    test     r13, r13
    jz       .skip_trace
    mov      [r13 + r14*4], r8d
.skip_trace:

    inc      r14d
    cmp      r14d, 3
    jb       .tick_loop

    mov      eax, r9d

    vzeroupper
    pop      r14
    pop      r13
    pop      r12
    pop      rbx
    ret

benchmark_macrocycle_m504:
    test    rsi, rsi
    jz      .zero_iters

    push    rbx
    push    r12
    push    r13
    push    r14
    push    r15
    push    rdx

    mov     r12, rdi
    mov     r15, rsi
    xor     r13, r13

    vmovdqa ymm8,  [rel vec_one]
    vmovdqa ymm9,  [rel vec_three]
    vpxor   ymm10, ymm10, ymm10
    vpaddd  ymm11, ymm8, ymm8

    lfence
    rdtsc
    shl     rdx, 32
    or      rax, rdx
    mov     r14, rax

.bench_loop:
    mov     rbx, r12
    mov     ecx, 21
.reset_blocks:
    vmovdqa [rbx + 0],   ymm8
    vmovdqa [rbx + 96],  ymm10
    vmovdqa [rbx + 128], ymm11
    vmovdqa [rbx + 192], ymm9
    vmovdqa [rbx + 224], ymm10
    add     rbx, 256
    dec     ecx
    jnz     .reset_blocks

    mov     rdi, r12
    xor     esi, esi
    call    run_macrocycle_m504

    mov     eax, eax
    add     r13, rax

    dec     r15
    jnz     .bench_loop

    rdtscp
    lfence
    shl     rdx, 32
    or      rax, rdx
    sub     rax, r14

    pop     rdx
    test    rdx, rdx
    jz      .skip_tsc_write
    mov     [rdx], rax
.skip_tsc_write:

    mov     rax, r13

    vzeroupper
    pop     r15
    pop     r14
    pop     r13
    pop     r12
    pop     rbx
    ret

.zero_iters:
    xor     eax, eax
    ret
