.data
msg_err_cap:    .asciz "Error: El mensaje excede la capacidad de la imagen.\n"
msg_ok_hide:    .asciz "Mensaje ocultado correctamente en el buffer.\n"
msg_extracted:  .asciz "Mensaje extraido: "
msg_no_msg:     .asciz "Error: No se encontro un mensaje valido (sin terminador nulo en 100 caracteres).\n"
msg_nl:         .asciz "\n"
msg_segunda:    .asciz "Segunda letra: \""
msg_q_arrow:    .asciz "\" > "
msg_arrow:      .asciz " > "
msg_dash:       .asciz "-----------------\n"

.text
.align 2

.global hide_message
.global extract_message

// ==========================================================
// hide_message(x0=src, x1=dst, x2=file_size, x3=msg_ptr, x4=msg_len)
// Salida: x0 = 0 si éxito, -1 si error
// ==========================================================
hide_message:
    stp x29, x30, [sp, #-96]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]
    stp x27, x28, [sp, #80]

    mov x19, x0             // src
    mov x20, x1             // dst
    mov x21, x2             // file_size
    mov x22, x3             // msg_ptr
    mov x23, x4             // msg_len

    // Copiar archivo completo
    mov x5, #0
1:
    cmp x5, x21
    bge 2f
    ldrb w6, [x19, x5]
    strb w6, [x20, x5]
    add x5, x5, #1
    b 1b
2:
    mov x0, x20
    bl bmp_get_info         // x0=offset, x1=ancho, x2=alto, x3=stride
    mov x24, x0             // offset
    mov x25, x1             // ancho
    mov x26, x2             // alto
    mov x27, x3             // stride

    // Validar capacidad: (msg_len + 1) * 8 <= ancho * alto * 3
    add x5, x23, #1
    lsl x5, x5, #3
    mul x6, x25, x26
    mov x7, #3
    mul x6, x6, x7
    cmp x5, x6
    bgt hide_err_cap

    // row_bytes_util = ancho * 3
    mov x7, #3
    mul x28, x25, x7        // bytes útiles por fila

    // Índice lineal de bytes útiles -> convertimos a (fila, col_byte)
    mov x9, #0              // índice de carácter (0..msg_len inclusive '\0')
    mov x10, #0             // índice de byte útil global

hide_char_loop:
    cmp x9, x23
    bgt hide_done
    beq 3f
    ldrb w11, [x22, x9]     // carácter actual
    b 4f
3:
    mov w11, #0             // byte nulo '\0'
4:
    // Si es el segundo carácter (x9 == 1) y no es '\0', imprimir encabezado
    cmp x9, #1
    bne 5f
    cmp x9, x23
    bge 5f

    stp x9, x10, [sp, #-32]!
    stp x11, x12, [sp, #16]

    ldr x0, =msg_segunda
    bl print_str

    // Imprimir el carácter literal (w11) con write(1, &char, 1)
    sub sp, sp, #16
    strb w11, [sp]
    mov x0, #1
    mov x1, sp
    mov x2, #1
    mov x8, #64
    svc #0
    add sp, sp, #16

    ldr x0, =msg_q_arrow
    bl print_str

    // Releer w11 desde [sp, #16] y mostrar en binario de 8 bits
    ldr w0, [sp, #16]
    bl print_bin8

    ldr x0, =msg_nl
    bl print_str

    ldp x11, x12, [sp, #16]
    ldp x9, x10, [sp], #32

5:
    mov x12, #0             // bit index (0..7)
hide_bit_loop:
    cmp x12, #8
    bge hide_next_char

    // fila = x10 / x28, col_byte = x10 % x28
    udiv x13, x10, x28
    msub x14, x13, x28, x10
    mul x15, x13, x27
    add x15, x15, x14
    add x15, x15, x24       // offset en dst

    ldrb w16, [x20, x15]    // byte original
    mov w6, w16             // respaldar byte original para imprimir
    and w16, w16, #0xFE     // limpiar LSB
    lsr w17, w11, w12       // bit deseado en posición 0
    and w17, w17, #1
    orr w16, w16, w17       // insertar bit (byte modificado)
    strb w16, [x20, x15]

    // Imprimir traza si es el segundo carácter (x9 == 1) y no es '\0'
    cmp x9, #1
    bne 6f
    cmp x9, x23
    bge 6f

    stp x9, x10, [sp, #-48]!
    stp x11, x12, [sp, #16]
    stp x6, x16, [sp, #32]

    mov w0, w6
    bl print_bin8

    ldr x0, =msg_arrow
    bl print_str

    ldr w0, [sp, #40]       // w16 guardado en [sp + 32 + 8]
    bl print_bin8

    ldr x0, =msg_nl
    bl print_str

    // Separador cada 3 bytes (después de bit 2 y bit 5)
    ldr x12, [sp, #24]
    cmp x12, #2
    beq 7f
    cmp x12, #5
    beq 7f
    b 8f
7:
    ldr x0, =msg_dash
    bl print_str
8:
    ldp x6, x16, [sp, #32]
    ldp x11, x12, [sp, #16]
    ldp x9, x10, [sp], #48

6:
    add x10, x10, #1
    add x12, x12, #1
    b hide_bit_loop

hide_next_char:
    add x9, x9, #1
    b hide_char_loop

hide_err_cap:
    ldr x0, =msg_err_cap
    bl print_str
    mov x0, #-1
    b hide_exit

hide_done:
    ldr x0, =msg_ok_hide
    bl print_str
    mov x0, #0

hide_exit:
    ldp x27, x28, [sp, #80]
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #96
    ret

// ==========================================================
// extract_message(x0=bmp_buf, x1=out_buf)
// ==========================================================
extract_message:
    stp x29, x30, [sp, #-96]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]
    stp x27, x28, [sp, #80]

    mov x19, x0             // bmp_buf
    mov x20, x1             // out_buf

    mov x0, x19
    bl bmp_get_info         // x0=offset, x1=ancho, x2=alto, x3=stride
    mov x24, x0             // offset
    mov x25, x1             // ancho
    mov x26, x2             // alto
    mov x27, x3             // stride

    mov x7, #3
    mul x28, x25, x7        // bytes útiles por fila

    mov x9, #0              // caracteres leídos (max 100)
    mov x10, #0             // índice de byte útil global

ext_char_loop:
    cmp x9, #100
    bge ext_no_null

    mov w11, #0             // byte reconstruido
    mov x12, #0             // bit index (0..7)
ext_bit_loop:
    cmp x12, #8
    bge ext_check_char

    udiv x13, x10, x28
    msub x14, x13, x28, x10
    mul x15, x13, x27
    add x15, x15, x14
    add x15, x15, x24

    ldrb w16, [x19, x15]
    and w16, w16, #1
    lsl w16, w16, w12
    orr w11, w11, w16

    add x10, x10, #1
    add x12, x12, #1
    b ext_bit_loop

ext_check_char:
    strb w11, [x20, x9]
    cbz w11, ext_found
    add x9, x9, #1
    b ext_char_loop

ext_found:
    ldr x0, =msg_extracted
    bl print_str
    mov x0, x20
    bl print_str
    ldr x0, =msg_nl
    bl print_str
    b ext_exit

ext_no_null:
    ldr x0, =msg_no_msg
    bl print_str

ext_exit:
    ldp x27, x28, [sp, #80]
    ldp x25, x26, [sp, #64]
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #96
    ret

// Entrada: w0 = byte (0..255)
print_bin8:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x19, [sp, #16]
    mov w19, w0

    mov x2, #7              // desde bit 7 hasta bit 0
    sub sp, sp, #16         // buffer temporal de 8 bytes en el stack
    mov x3, sp
1:
    lsr w4, w19, w2
    and w4, w4, #1
    add w4, w4, #'0'
    strb w4, [x3], #1
    subs x2, x2, #1
    b.ge 1b

    // write(1, sp, 8)
    mov x0, #1
    mov x1, sp
    mov x2, #8
    mov x8, #64
    svc #0

    add sp, sp, #16
    ldr x19, [sp, #16]
    ldp x29, x30, [sp], #32
    ret
