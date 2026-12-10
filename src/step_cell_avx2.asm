section .rodata
    align 32
    vec_one:        times 8 dd 1
    vec_three:      times 8 dd 3

section .text
    global step_cell_avx2

step_cell_avx2:
    vmovdqa ymm8,  [rel vec_one]
    vmovdqa ymm9,  [rel vec_three]
    vpxor   ymm10, ymm10, ymm10

    vmovdqa ymm0,  [rdi + 0]            ; phase
    vmovdqa ymm3,  [rdi + 96]           ; entropy_arrow
    vmovdqa ymm4,  [rdi + 128]          ; next_unpack
    vmovdqa ymm5,  [rdi + 160]          ; next_archive
    vmovdqa ymm6,  [rdi + 192]          ; turns_to_close
    vmovdqa ymm7,  [rdi + 224]          ; closed

    vpcmpeqd ymm11, ymm7, ymm10
    vptest   ymm11, ymm11
    jz       .all_closed

    ; Межканальный обмен A <-> B (swap 128-bit lanes, 0x4E)
    vpermq  ymm14, ymm0, 0x4E
    vpand   ymm14, ymm14, ymm8
    vpand   ymm14, ymm14, ymm11
    vpxor   ymm15, ymm0,  ymm14

    vpand   ymm12, ymm15, ymm8
    vpcmpeqd ymm13, ymm12, ymm8
    vpblendvb ymm14, ymm4, ymm5, ymm13

    vpxor   ymm15, ymm12, ymm8
    vpand   ymm15, ymm15, ymm11
    vpaddd  ymm4,  ymm4,  ymm15

    vpcmpeqd ymm15, ymm3, ymm8
    vpxor   ymm1,  ymm14, ymm15
    vpsubd  ymm1,  ymm1,  ymm15
    vpand   ymm1,  ymm1,  ymm9

    vpand   ymm15, ymm12, ymm11
    vpxor   ymm3,  ymm3,  ymm15

    vpxor   ymm2,  ymm12, ymm8

    vpaddd  ymm6,  ymm6,  ymm11
    vpcmpeqd ymm15, ymm6, ymm10
    vpand   ymm15, ymm15, ymm8
    vpor    ymm7,  ymm7,  ymm15

    vpblendvb ymm0, ymm0, ymm14, ymm11
    vmovdqa [rdi + 0],   ymm0
    vmovdqa [rdi + 32],  ymm1
    vmovdqa [rdi + 64],  ymm2
    vmovdqa [rdi + 96],  ymm3
    vmovdqa [rdi + 128], ymm4
    vmovdqa [rdi + 192], ymm6
    vmovdqa [rdi + 224], ymm7

.all_closed:
    vmovdqa      ymm0, [rdi + 0]
    vextracti128 xmm1, ymm0, 1
    vpcmpeqd     xmm2, xmm0, xmm1
    vmovmskps    edx,  xmm2
    xor          edx,  0x0F
    popcnt       edx,  edx

    vpcmpeqd     ymm15, ymm7, ymm8
    vmovmskps    eax,   ymm15

    vzeroupper
    ret
