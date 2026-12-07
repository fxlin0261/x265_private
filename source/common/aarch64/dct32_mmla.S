#include "asm.S"
.arch armv8-a+sve2+i8mm
.text
.p2align 2

.set dct32_shift_1, 4+(BIT_DEPTH-8)
.set dct32_shift_2, 11

.section .rodata
// Two frequencies by eight samples per 128-bit segment, replicated by LD1RQB.
.p2align 5
.Lmmla_coefficients:
    .byte 64, 64, 64, 64, 64, 64, 64, 64, 90, 90, 88, 85, 82, 78, 73, 67, 90, 87, 80, 70, 57, 43, 25, 9, 90, 82, 67, 46, 22, -4, -31, -54
    .byte 64, 64, 64, 64, 64, 64, 64, 64, 61, 54, 46, 38, 31, 22, 13, 4, -9, -25, -43, -57, -70, -80, -87, -90, -73, -85, -90, -88, -78, -61, -38, -13
    .byte 64, 64, 64, 64, 64, 64, 64, 64, -4, -13, -22, -31, -38, -46, -54, -61, -90, -87, -80, -70, -57, -43, -25, -9, 13, 38, 61, 78, 88, 90, 85, 73
    .byte 64, 64, 64, 64, 64, 64, 64, 64, -67, -73, -78, -82, -85, -88, -90, -90, 9, 25, 43, 57, 70, 80, 87, 90, 54, 31, 4, -22, -46, -67, -82, -90
    .byte 89, 75, 50, 18, -18, -50, -75, -89, 88, 67, 31, -13, -54, -82, -90, -78, 87, 57, 9, -43, -80, -90, -70, -25, 85, 46, -13, -67, -90, -73, -22, 38
    .byte -89, -75, -50, -18, 18, 50, 75, 89, -46, -4, 38, 73, 90, 85, 61, 22, 25, 70, 90, 80, 43, -9, -57, -87, 82, 88, 54, -4, -61, -90, -78, -31
    .byte 89, 75, 50, 18, -18, -50, -75, -89, -22, -61, -85, -90, -73, -38, 4, 46, -87, -57, -9, 43, 80, 90, 70, 25, 31, 78, 90, 61, 4, -54, -88, -82
    .byte -89, -75, -50, -18, 18, 50, 75, 89, 78, 90, 82, 54, 13, -31, -67, -88, -25, -70, -90, -80, -43, 9, 57, 87, -38, 22, 73, 90, 67, 13, -46, -85
    .byte 83, 36, -36, -83, -83, -36, 36, 83, 82, 22, -54, -90, -61, 13, 78, 85, 80, 9, -70, -87, -25, 57, 90, 43, 78, -4, -82, -73, 13, 85, 67, -22
    .byte 83, 36, -36, -83, -83, -36, 36, 83, 31, -46, -90, -67, 4, 73, 88, 38, -43, -90, -57, 25, 87, 70, -9, -80, -88, -61, 31, 90, 54, -38, -90, -46
    .byte 83, 36, -36, -83, -83, -36, 36, 83, -38, -88, -73, -4, 67, 90, 46, -31, -80, -9, 70, 87, 25, -57, -90, -43, 46, 90, 38, -54, -90, -31, 61, 88
    .byte 83, 36, -36, -83, -83, -36, 36, 83, -85, -78, -13, 61, 90, 54, -22, -82, 43, 90, 57, -25, -87, -70, 9, 80, 22, -67, -85, -13, 73, 82, 4, -78
    .byte 75, -18, -89, -50, 50, 89, 18, -75, 73, -31, -90, -22, 78, 67, -38, -90, 70, -43, -87, 9, 90, 25, -80, -57, 67, -54, -78, 38, 85, -22, -90, 4
    .byte -75, 18, 89, 50, -50, -89, -18, 75, -13, 82, 61, -46, -88, -4, 85, 54, 57, 80, -25, -90, -9, 87, 43, -70, 90, 13, -88, -31, 82, 46, -73, -61
    .byte 75, -18, -89, -50, 50, 89, 18, -75, -54, -85, 4, 88, 46, -61, -82, 13, -70, 43, 87, -9, -90, -25, 80, 57, 61, 73, -46, -82, 31, 88, -13, -90
    .byte -75, 18, 89, 50, -50, -89, -18, 75, 90, 38, -67, -78, 22, 90, 31, -73, -57, -80, 25, 90, 9, -87, -43, 70, -4, 90, 22, -85, -38, 78, 54, -67
    .byte 64, -64, -64, 64, 64, -64, -64, 64, 61, -73, -46, 82, 31, -88, -13, 90, 57, -80, -25, 90, -9, -87, 43, 70, 54, -85, -4, 88, -46, -61, 82, 13
    .byte 64, -64, -64, 64, 64, -64, -64, 64, -4, -90, 22, 85, -38, -78, 54, 67, -70, -43, 87, 9, -90, 25, 80, -57, -90, 38, 67, -78, -22, 90, -31, -73
    .byte 64, -64, -64, 64, 64, -64, -64, 64, -67, -54, 78, 38, -85, -22, 90, 4, -57, 80, 25, -90, 9, 87, -43, -70, 73, 31, -90, 22, 78, -67, -38, 90
    .byte 64, -64, -64, 64, 64, -64, -64, 64, -90, 13, 88, -31, -82, 46, 73, -61, 70, 43, -87, -9, 90, -25, -80, 57, -13, -82, 61, 46, -88, 4, 85, -54
    .byte 50, -89, 18, 75, -75, -18, 89, -50, 46, -90, 38, 54, -90, 31, 61, -88, 43, -90, 57, 25, -87, 70, 9, -80, 38, -88, 73, -4, -67, 90, -46, -31
    .byte -50, 89, -18, -75, 75, 18, -89, 50, 22, 67, -85, 13, 73, -82, 4, 78, 80, -9, -70, 87, -25, -57, 90, -43, 85, -78, 13, 61, -90, 54, 22, -82
    .byte 50, -89, 18, 75, -75, -18, 89, -50, -78, -4, 82, -73, -13, 85, -67, -22, -43, 90, -57, -25, 87, -70, -9, 80, 82, -22, -54, 90, -61, -13, 78, -85
    .byte -50, 89, -18, -75, 75, 18, -89, 50, 88, -61, -31, 90, -54, -38, 90, -46, -80, 9, 70, -87, 25, 57, -90, 43, 31, 46, -90, 67, 4, -73, 88, -38
    .byte 36, -83, 83, -36, -36, 83, -83, 36, 31, -78, 90, -61, 4, 54, -88, 82, 25, -70, 90, -80, 43, 9, -57, 87, 22, -61, 85, -90, 73, -38, -4, 46
    .byte 36, -83, 83, -36, -36, 83, -83, 36, -38, -22, 73, -90, 67, -13, -46, 85, -87, 57, -9, -43, 80, -90, 70, -25, -78, 90, -82, 54, -13, -31, 67, -88
    .byte 36, -83, 83, -36, -36, 83, -83, 36, -85, 46, 13, -67, 90, -73, 22, 38, -25, 70, -90, 80, -43, -9, 57, -87, 88, -67, 31, 13, -54, 82, -90, 78
    .byte 36, -83, 83, -36, -36, 83, -83, 36, -82, 88, -54, -4, 61, -90, 78, -31, 87, -57, 9, 43, -80, 90, -70, 25, -46, 4, 38, -73, 90, -85, 61, -22
    .byte 18, -50, 75, -89, 89, -75, 50, -18, 13, -38, 61, -78, 88, -90, 85, -73, 9, -25, 43, -57, 70, -80, 87, -90, 4, -13, 22, -31, 38, -46, 54, -61
    .byte -18, 50, -75, 89, -89, 75, -50, 18, 54, -31, 4, 22, -46, 67, -82, 90, 90, -87, 80, -70, 57, -43, 25, -9, 67, -73, 78, -82, 85, -88, 90, -90
    .byte 18, -50, 75, -89, 89, -75, 50, -18, -90, 82, -67, 46, -22, -4, 31, -54, -9, 25, -43, 57, -70, 80, -87, 90, 90, -90, 88, -85, 82, -78, 73, -67
    .byte -18, 50, -75, 89, -89, 75, -50, 18, 73, -85, 90, -88, 78, -61, 38, -13, -90, 87, -80, 70, -57, 43, -25, 9, 61, -54, 46, -38, 31, -22, 13, -4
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
    add z7.h, z0.h, z5.h
    orr z4.d, z4.d, z7.d
    add z7.h, z1.h, z5.h
    orr z4.d, z4.d, z7.d
    add z7.h, z2.h, z5.h
    orr z4.d, z4.d, z7.d
    add z7.h, z3.h, z5.h
    orr z4.d, z4.d, z7.d
.endm

.macro product group, offset, cached, low, high, acc, correction, wide
    .if \group == 0
    accumulate \cached, \low, \high, \acc, \correction, \wide
    .else
    ld1rqb {z0.b}, p0/z, [x6, #\offset]
    accumulate z0, \low, \high, \acc, \correction, \wide
    .endif
.endm

.macro accumulate coeff, low, high, acc, correction, wide
    .if \wide
    usmmla \acc\().s, \low\().b, \coeff\().b
    smmla \correction\().s, \high\().b, \coeff\().b
    .else
    smmla \acc\().s, \low\().b, \coeff\().b
    .endif
.endm

.macro four_frequencies group, shift, wide
    mov z6.s, #0
    mov z28.s, #0
    .if \wide
    mov z7.s, #0
    mov z29.s, #0
    .endif
    product \group, 0, z8, z16, z20, z6, z7, \wide
    product \group, 16, z9, z16, z20, z28, z29, \wide
    product \group, 32, z10, z17, z21, z6, z7, \wide
    product \group, 48, z11, z17, z21, z28, z29, \wide
    product \group, 64, z12, z18, z22, z6, z7, \wide
    product \group, 80, z13, z18, z22, z28, z29, \wide
    product \group, 96, z14, z19, z23, z6, z7, \wide
    product \group, 112, z15, z19, z23, z28, z29, \wide
    .if \wide
    // Recombine unsigned low and signed high byte products in 32-bit lanes.
    mla z6.s, p0/m, z7.s, z31.s
    mla z28.s, p0/m, z29.s, z31.s
    .endif
    sqrshrnb z6.h, z6.s, #\shift
    sqrshrnt z6.h, z28.s, #\shift
    tbl z6.b, {z6.b}, z27.b
    st1d {z6.d}, p0, [x5, z26.d]
    .if \group != 7
    add x5, x5, #256
    add x6, x6, #128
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
    four_frequencies 4, \shift, \wide
    four_frequencies 5, \shift, \wide
    four_frequencies 6, \shift, \wide
    four_frequencies 7, \shift, \wide
.endm

.macro transform_pass shift, check_narrow
    mov w3, #8
.Lrows\@:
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
    load_rows 1
    pack_rows uzp1, z18, z19
    .if \check_narrow
    check_bytes
    .else
    pack_rows uzp2, z22, z23
    .endif
    .if \check_narrow
    cmphi p1.h, p0/z, z4.h, z30.h
    b.ne .Lwide\@
    transform_rows \shift, 0
    b .Lnext\@
.Lwide\@:
    load_rows 0
    pack_rows uzp2, z20, z21
    load_rows 1
    pack_rows uzp2, z22, z23
    .endif
    transform_rows \shift, 1
.Lnext\@:
    add x0, x11, x2
    add x4, x4, #8
    subs w3, w3, #1
    b.ne .Lrows\@
.endm

.p2align 2
.global PFX(dct32_mmla)
.hidden PFX(dct32_mmla)
.type PFX(dct32_mmla), %function
PFX(dct32_mmla):
    stp d8, d9, [sp, #-16]!
    stp d10, d11, [sp, #-16]!
    stp d12, d13, [sp, #-16]!
    stp d14, d15, [sp, #-16]!
    sub sp, sp, #2048
    ptrue p0.b
    adrp x6, .Lfrequency_order
    add x6, x6, :lo12:.Lfrequency_order
    ld1b {z27.b}, p0/z, [x6]
    mov z30.h, #255
    mov z5.h, #128
    mov z31.s, #256
    adrp x6, .Lmmla_coefficients
    add x6, x6, :lo12:.Lmmla_coefficients
    ld1rqb {z8.b}, p0/z, [x6, #0]
    ld1rqb {z9.b}, p0/z, [x6, #16]
    ld1rqb {z10.b}, p0/z, [x6, #32]
    ld1rqb {z11.b}, p0/z, [x6, #48]
    ld1rqb {z12.b}, p0/z, [x6, #64]
    ld1rqb {z13.b}, p0/z, [x6, #80]
    ld1rqb {z14.b}, p0/z, [x6, #96]
    ld1rqb {z15.b}, p0/z, [x6, #112]
    index z26.d, #0, #1
    lsl z26.d, z26.d, #6

    lsl x2, x2, #1
    mov x4, sp
    transform_pass dct32_shift_1, 1

    mov x0, sp
    mov x2, #64
    mov x4, x1
    transform_pass dct32_shift_2, 0

    add sp, sp, #2048
    ldp d14, d15, [sp], #16
    ldp d12, d13, [sp], #16
    ldp d10, d11, [sp], #16
    ldp d8, d9, [sp], #16
    ret
.size PFX(dct32_mmla), . - PFX(dct32_mmla)

.section .note.GNU-stack,"",%progbits
