.data
msg_px0_hdr:    .asciz "\n--- Calculo paso a paso del Primer Pixel ---\n"
msg_orig:       .asciz "RGB original -> R="
msg_g:          .asciz ", G="
msg_b:          .asciz ", B="
msg_sepia_r:    .asciz "\nR' = ((402*R + 787*G + 194*B) + 512) >> 10 = "
msg_sepia_g:    .asciz "\nG' = ((357*R + 702*G + 172*B) + 512) >> 10 = "
msg_sepia_b:    .asciz "\nB' = ((279*R + 547*G + 134*B) + 512) >> 10 = "
msg_gris:       .asciz "\nY  = ((306*R + 601*G + 117*B) + 512) >> 10 = "
msg_neg:        .asciz "\nNegativo (255 - canal): R'="
msg_final:      .asciz "\nRGB final (con clamping [0,255]) -> R'="
msg_end_px:     .asciz "\n--------------------------------------------\n"

.text
.align 2

.global apply_sepia
.global apply_grayscale
.global apply_negative

// clamp_byte: w0 -> [0, 255]
clamp_byte:
    cmp w0, #0
    bge 1f
    mov w0, #0
    ret
1:
    cmp w0, #255
    ble 2f
    mov w0, #255
2:
    ret

// ==========================================================
// apply_sepia(x0=buf_src, x1=buf_dst, x2=file_size)
// ==========================================================
apply_sepia:
    stp x29, x30, [sp, #-96]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]
    stp x27, x28, [sp, #80]

    mov x19, x0             // src
    mov x20, x1             // dst
    mov x21, x2             // size

    // Copiar archivo completo (incluye cabecera y padding)
    mov x3, #0
1:
    cmp x3, x21
    bge 2f
    ldrb w4, [x19, x3]
    strb w4, [x20, x3]
    add x3, x3, #1
    b 1b
2:
    mov x0, x20
    bl bmp_get_info         // x0=offset, x1=ancho, x2=alto, x3=stride
    mov x22, x0             // offset
    mov x23, x1             // ancho
    mov x24, x2             // alto
    mov x25, x3             // stride

    mov x26, #0             // fila = 0
sepia_row:
    cmp x26, x24
    bge sepia_done
    mul x27, x26, x25
    add x27, x27, x22       // inicio fila en bytes
    mov x28, #0             // col = 0
sepia_col:
    cmp x28, x23
    bge sepia_next_row

    add x9, x20, x27        // puntero al píxel (B, G, R)
    ldrb w10, [x9, #0]      // B
    ldrb w11, [x9, #1]      // G
    ldrb w12, [x9, #2]      // R

    // R' = (402*R + 787*G + 194*B + 512) >> 10
    mov w13, #402
    mul w13, w13, w12
    mov w14, #787
    mul w14, w14, w11
    add w13, w13, w14
    mov w14, #194
    mul w14, w14, w10
    add w13, w13, w14
    add w13, w13, #512
    lsr w13, w13, #10

    // G' = (357*R + 702*G + 172*B + 512) >> 10
    mov w14, #357
    mul w14, w14, w12
    mov w15, #702
    mul w15, w15, w11
    add w14, w14, w15
    mov w15, #172
    mul w15, w15, w10
    add w14, w14, w15
    add w14, w14, #512
    lsr w14, w14, #10

    // B' = (279*R + 547*G + 134*B + 512) >> 10
    mov w15, #279
    mul w15, w15, w12
    mov w16, #547
    mul w16, w16, w11
    add w15, w15, w16
    mov w16, #134
    mul w16, w16, w10
    add w15, w15, w16
    add w15, w15, #512
    lsr w15, w15, #10

    // Clamping
    mov w0, w13
    bl clamp_byte
    mov w13, w0
    mov w0, w14
    bl clamp_byte
    mov w14, w0
    mov w0, w15
    bl clamp_byte
    mov w15, w0

    // Si es el primer píxel (fila=0, col=0), imprimir detalle
    cbnz x26, 3f
    cbnz x28, 3f
    stp x10, x11, [sp, #-32]!
    stp x12, x13, [sp, #16]
    stp x14, x15, [sp, #-16]!
    ldr x0, =msg_px0_hdr
    bl print_str
    ldr x0, =msg_orig
    bl print_str
    mov w0, w12
    bl print_int
    ldr x0, =msg_g
    bl print_str
    mov w0, w11
    bl print_int
    ldr x0, =msg_b
    bl print_str
    mov w0, w10
    bl print_int
    ldr x0, =msg_sepia_r
    bl print_str
    mov w0, w13
    bl print_int
    ldr x0, =msg_sepia_g
    bl print_str
    mov w0, w14
    bl print_int
    ldr x0, =msg_sepia_b
    bl print_str
    mov w0, w15
    bl print_int
    ldr x0, =msg_end_px
    bl print_str
    ldp x14, x15, [sp], #16
    ldp x12, x13, [sp, #16]
    ldp x10, x11, [sp], #32
3:
    // Guardar en orden B, G, R
    add x9, x20, x27
    strb w15, [x9, #0]
    strb w14, [x9, #1]
    strb w13, [x9, #2]

    add x27, x27, #3
    add x28, x28, #1
    b sepia_col

sepia_next_row:
    add x26, x26, #1
    b sepia_row

sepia_done:
    ldp x27, x28, [sp, #80]
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #96
    ret

// ==========================================================
// apply_grayscale(x0=buf_src, x1=buf_dst, x2=file_size)
// ==========================================================
apply_grayscale:
    stp x29, x30, [sp, #-96]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]
    stp x27, x28, [sp, #80]

    mov x19, x0
    mov x20, x1
    mov x21, x2

    mov x3, #0
1:
    cmp x3, x21
    bge 2f
    ldrb w4, [x19, x3]
    strb w4, [x20, x3]
    add x3, x3, #1
    b 1b
2:
    mov x0, x20
    bl bmp_get_info
    mov x22, x0
    mov x23, x1
    mov x24, x2
    mov x25, x3

    mov x26, #0
gris_row:
    cmp x26, x24
    bge gris_done
    mul x27, x26, x25
    add x27, x27, x22
    mov x28, #0
gris_col:
    cmp x28, x23
    bge gris_next_row

    add x9, x20, x27
    ldrb w10, [x9, #0]      // B
    ldrb w11, [x9, #1]      // G
    ldrb w12, [x9, #2]      // R

    // Y = (306*R + 601*G + 117*B + 512) >> 10
    mov w13, #306
    mul w13, w13, w12
    mov w14, #601
    mul w14, w14, w11
    add w13, w13, w14
    mov w14, #117
    mul w14, w14, w10
    add w13, w13, w14
    add w13, w13, #512
    lsr w13, w13, #10

    cbnz x26, 3f
    cbnz x28, 3f
    stp x10, x11, [sp, #-32]!
    stp x12, x13, [sp, #16]
    ldr x0, =msg_px0_hdr
    bl print_str
    ldr x0, =msg_orig
    bl print_str
    mov w0, w12
    bl print_int
    ldr x0, =msg_g
    bl print_str
    mov w0, w11
    bl print_int
    ldr x0, =msg_b
    bl print_str
    mov w0, w10
    bl print_int
    ldr x0, =msg_gris
    bl print_str
    mov w0, w13
    bl print_int
    ldr x0, =msg_end_px
    bl print_str
    ldp x12, x13, [sp, #16]
    ldp x10, x11, [sp], #32
3:
    add x9, x20, x27
    strb w13, [x9, #0]
    strb w13, [x9, #1]
    strb w13, [x9, #2]

    add x27, x27, #3
    add x28, x28, #1
    b gris_col

gris_next_row:
    add x26, x26, #1
    b gris_row

gris_done:
    ldp x27, x28, [sp, #80]
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #96
    ret

// ==========================================================
// apply_negative(x0=buf_src, x1=buf_dst, x2=file_size)
// ==========================================================
apply_negative:
    stp x29, x30, [sp, #-96]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]
    stp x27, x28, [sp, #80]

    mov x19, x0
    mov x20, x1
    mov x21, x2

    mov x3, #0
1:
    cmp x3, x21
    bge 2f
    ldrb w4, [x19, x3]
    strb w4, [x20, x3]
    add x3, x3, #1
    b 1b
2:
    mov x0, x20
    bl bmp_get_info
    mov x22, x0
    mov x23, x1
    mov x24, x2
    mov x25, x3

    mov x26, #0
neg_row:
    cmp x26, x24
    bge neg_done
    mul x27, x26, x25
    add x27, x27, x22
    mov x28, #0
neg_col:
    cmp x28, x23
    bge neg_next_row

    add x9, x20, x27
    ldrb w10, [x9, #0]
    ldrb w11, [x9, #1]
    ldrb w12, [x9, #2]

    eor w13, w12, #0xFF     // R'
    eor w14, w11, #0xFF     // G'
    eor w15, w10, #0xFF     // B'

    cbnz x26, 3f
    cbnz x28, 3f
    stp x10, x11, [sp, #-32]!
    stp x12, x13, [sp, #16]
    stp x14, x15, [sp, #-16]!
    ldr x0, =msg_px0_hdr
    bl print_str
    ldr x0, =msg_orig
    bl print_str
    mov w0, w12
    bl print_int
    ldr x0, =msg_g
    bl print_str
    mov w0, w11
    bl print_int
    ldr x0, =msg_b
    bl print_str
    mov w0, w10
    bl print_int
    ldr x0, =msg_neg
    bl print_str
    mov w0, w13
    bl print_int
    ldr x0, =msg_g
    bl print_str
    mov w0, w14
    bl print_int
    ldr x0, =msg_b
    bl print_str
    mov w0, w15
    bl print_int
    ldr x0, =msg_end_px
    bl print_str
    ldp x14, x15, [sp], #16
    ldp x12, x13, [sp, #16]
    ldp x10, x11, [sp], #32
3:
    add x9, x20, x27
    strb w15, [x9, #0]
    strb w14, [x9, #1]
    strb w13, [x9, #2]

    add x27, x27, #3
    add x28, x28, #1
    b neg_col

neg_next_row:
    add x26, x26, #1
    b neg_row

neg_done:
    ldp x27, x28, [sp, #80]
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #96
    ret
