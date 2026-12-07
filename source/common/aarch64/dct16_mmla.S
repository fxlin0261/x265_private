#include "asm.S"
.arch armv8-a+sve2+i8mm
.text
.p2align 2

.set dct16_shift_1, 3+(BIT_DEPTH-8)
.set dct16_shift_2, 10

.section .rodata
// Two frequencies by eight samples per 128-bit segment, replicated by LD1RQB.
.p2align 5
.Lmmla_coefficients:
    .byte 64, 64, 64, 64, 64, 64, 64, 64, 90, 87, 80, 70, 57, 43, 25, 9, 89, 75, 50, 18, -18, -50, -75, -89, 87, 57, 9, -43, -80, -90, -70, -25
    .byte 64, 64, 64, 64, 64, 64, 64, 64, -9, -25, -43, -57, -70, -80, -87, -90, -89, -75, -50, -18, 18, 50, 75, 89, 25, 70, 90, 80, 43, -9, -57, -87
    .byte 83, 36, -36, -83, -83, -36, 36, 83, 80, 9, -70, -87, -25, 57, 90, 43, 75, -18, -89, -50, 50, 89, 18, -75, 70, -43, -87, 9, 90, 25, -80, -57
    .byte 83, 36, -36, -83, -83, -36, 36, 83, -43, -90, -57, 25, 87, 70, -9, -80, -75, 18, 89, 50, -50, -89, -18, 75, 57, 80, -25, -90, -9, 87, 43, -70
    .byte 64, -64, -64, 64, 64, -64, -64, 64, 57, -80, -25, 90, -9, -87, 43, 70, 50, -89, 18, 75, -75, -18, 89, -50, 43, -90, 57, 25, -87, 70, 9, -80
    .byte 64, -64, -64, 64, 64, -64, -64, 64, -70, -43, 87, 9, -90, 25, 80, -57, -50, 89, -18, -75, 75, 18, -89, 50, 80, -9, -70, 87, -25, -57, 90, -43
    .byte 36, -83, 83, -36, -36, 83, -83, 36, 25, -70, 90, -80, 43, 9, -57, 87, 18, -50, 75, -89, 89, -75, 50, -18, 9, -25, 43, -57, 70, -80, 87, -90
    .byte 36, -83, 83, -36, -36, 83, -83, 36, -87, 57, -9, -43, 80, -90, 70, -25, -18, 50, -75, 89, -89, 75, -50, 18, 90, -87, 80, -70, 57, -43, 25, -9
// After the two narrow operations the halfwords alternate frequency pairs.
// Group four adjacent source rows per frequency for each 64-bit store.
.Lfrequency_order:
    .byte 0, 1, 8, 9, 16, 17, 24, 25, 4, 5, 12, 13, 20, 21, 28, 29, 2, 3, 10, 11, 18, 19, 26, 27, 6, 7, 14, 15, 22, 23, 30, 31

.text
.macro pack_rows unzip, first, second
    \unzip z24.b, z0.b, z2.b
    \unzip z25.b, z1.b, z3.b
    trn1 \first\().d, z24.d, z25.d
    trn2 \second\().d, z24.d, z25.d
.endm

.macro load_rows half
    ld1h {z0.h}, p0/z, [x0, #\half, mul vl]
    ld1h {z1.h}, p0/z, [x9, #\half, mul vl]
    ld1h {z2.h}, p0/z, [x10, #\half, mul vl]
    ld1h {z3.h}, p0/z, [x11, #\half, mul vl]
.endm

.macro check_bytes
    // A halfword fits in int8 if adding 128 leaves its upper byte zero.
    add z30.h, z0.h, z5.h
    orr z4.d, z4.d, z30.d
    add z30.h, z1.h, z5.h
    orr z4.d, z4.d, z30.d
    add z30.h, z2.h, z5.h
    orr z4.d, z4.d, z30.d
    add z30.h, z3.h, z5.h
    orr z4.d, z4.d, z30.d
.endm

.macro product offset, low, high, acc, correction, wide
    ld1rqb {z0.b}, p0/z, [x6, #\offset]
    .if \wide
    usmmla \acc\().s, \low\().b, z0.b
    smmla \correction\().s, \high\().b, z0.b
    .else
    smmla \acc\().s, \low\().b, z0.b
    .endif
.endm

.macro four_frequencies group, shift, wide
    mov z6.s, #0
    mov z28.s, #0
    .if \wide
    mov z7.s, #0
    mov z29.s, #0
    .endif
    product 0, z16, z20, z6, z7, \wide
    product 16, z16, z20, z28, z29, \wide
    product 32, z17, z21, z6, z7, \wide
    product 48, z17, z21, z28, z29, \wide
    .if \wide
    // Recombine unsigned low and signed high byte products in 32-bit lanes.
    mla z6.s, p0/m, z7.s, z31.s
    mla z28.s, p0/m, z29.s, z31.s
    .endif
    sqrshrnb z6.h, z6.s, #\shift
    sqrshrnt z6.h, z28.s, #\shift
    tbl z6.b, {z6.b}, z27.b
    st1d {z6.d}, p0, [x5, z26.d]
    .if \group != 3
    add x5, x5, #128
    add x6, x6, #64
    .endif
.endm

.macro transform_rows shift, wide
    mov x5, x4
    adrp x6, .Lmmla_coefficients
    add x6, x6, :lo12:.Lmmla_coefficients
    four_frequencies 0, \shift, \wide
    four_frequencies 1, \shift, \wide
    four_frequencies 2, \shift, \wide
    four_frequencies 3, \shift, \wide
.endm

.macro row_block shift, check_narrow
    add x9, x0, x2
    add x10, x9, x2
    add x11, x10, x2
    .if \check_narrow
    mov z4.b, #0
    .endif
    load_rows 0
    pack_rows uzp1, z16, z17
    .if \check_narrow
    check_bytes
    .else
    pack_rows uzp2, z20, z21
    .endif
    .if \check_narrow
    lsr z4.h, z4.h, #8
    cmpne p1.h, p0/z, z4.h, #0
    b.ne .Lwide\@
    transform_rows \shift, 0
    b .Lnext\@
.Lwide\@:
    load_rows 0
    pack_rows uzp2, z20, z21
    .endif
    transform_rows \shift, 1
.Lnext\@:
    add x0, x11, x2
    add x4, x4, #8
.endm

.macro transform_pass shift, check_narrow
    .rept 4
    row_block \shift, \check_narrow
    .endr
.endm

.p2align 2
.global PFX(dct16_mmla)
.hidden PFX(dct16_mmla)
.type PFX(dct16_mmla), %function
PFX(dct16_mmla):
    sub sp, sp, #512
    ptrue p0.b
    adrp x6, .Lfrequency_order
    add x6, x6, :lo12:.Lfrequency_order
    ld1b {z27.b}, p0/z, [x6]
    mov z5.h, #128
    mov z31.s, #256
    index z26.d, #0, #1
    lsl z26.d, z26.d, #5

    lsl x2, x2, #1
    mov x4, sp
    transform_pass dct16_shift_1, 1

    mov x0, sp
    mov x2, #32
    mov x4, x1
    transform_pass dct16_shift_2, 0

    add sp, sp, #512
    ret
.size PFX(dct16_mmla), . - PFX(dct16_mmla)

.section .note.GNU-stack,"",%progbits
