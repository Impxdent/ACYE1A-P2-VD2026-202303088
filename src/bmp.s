.data
msg_err_abs:    .asciz "Error: La ruta debe ser absoluta (iniciar con '/').\n"
msg_err_open:   .asciz "Error: No se pudo abrir el archivo BMP.\n"
msg_err_size:   .asciz "Error: Archivo demasiado pequeño o vacío.\n"
msg_err_bm:     .asciz "Error: El archivo no tiene firma 'BM'.\n"
msg_err_bpp:    .asciz "Error: La imagen no es de 24 bits por píxel.\n"
msg_err_comp:   .asciz "Error: La imagen BMP tiene compresión (debe ser 0).\n"
msg_err_dim:    .asciz "Error: Ancho o alto inválidos (deben ser > 0).\n"
msg_err_write:  .asciz "Error: No se pudo crear/escribir el archivo de salida.\n"
msg_ok_load:    .asciz "Imagen BMP cargada y validada correctamente.\n"
msg_ok_save:    .asciz "Archivo guardado exitosamente: "
msg_nl:         .asciz "\n"

.text
.align 2

.global load_and_validate_bmp
.global save_bmp
.global bmp_get_info

// ==========================================================
// load_and_validate_bmp
// Entrada: x0 = ruta del archivo, x1 = buffer destino, x2 = max bytes
// Salida:  x0 = bytes leídos (>0 si éxito, -1 si error)
// ==========================================================
load_and_validate_bmp:
    stp x29, x30, [sp, #-64]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]

    mov x19, x0             // ruta
    mov x20, x1             // buffer
    mov x21, x2             // max bytes

    // 1. Validar ruta absoluta
    ldrb w3, [x19]
    cmp w3, #'/'
    bne err_abs

    // 2. openat(AT_FDCWD=-100, path, O_RDONLY=0, 0)
    mov x0, #-100
    mov x1, x19
    mov x2, #0
    mov x3, #0
    mov x8, #56
    svc #0
    cmp x0, #0
    blt err_open
    mov x22, x0             // fd

    // 3. read(fd, buffer, max_bytes)
    mov x0, x22
    mov x1, x20
    mov x2, x21
    mov x8, #63
    svc #0
    mov x19, x0             // bytes leídos

    // close(fd)
    mov x0, x22
    mov x8, #57
    svc #0

    cmp x19, #54
    blt err_size

    // 4. Validar firma 'BM' (0x00, 0x01)
    ldrb w3, [x20, #0]
    cmp w3, #'B'
    bne err_bm
    ldrb w3, [x20, #1]
    cmp w3, #'M'
    bne err_bm

    // 5. Validar 24 bits por píxel (offset 0x1C, 2 bytes)
    ldrh w3, [x20, #0x1C]
    cmp w3, #24
    bne err_bpp

    // 6. Validar compresión == 0 (offset 0x1E, 4 bytes)
    ldr w3, [x20, #0x1E]
    cmp w3, #0
    bne err_comp

    // 7. Validar ancho > 0 y alto != 0 (0x12 y 0x16)
    ldr w3, [x20, #0x12]
    cmp w3, #0
    ble err_dim
    ldr w4, [x20, #0x16]
    cmp w4, #0
    beq err_dim

    ldr x0, =msg_ok_load
    bl print_str
    mov x0, x19             // retornar bytes leídos
    b end_load

err_abs:
    ldr x0, =msg_err_abs
    bl print_str
    mov x0, #-1
    b end_load
err_open:
    ldr x0, =msg_err_open
    bl print_str
    mov x0, #-1
    b end_load
err_size:
    ldr x0, =msg_err_size
    bl print_str
    mov x0, #-1
    b end_load
err_bm:
    ldr x0, =msg_err_bm
    bl print_str
    mov x0, #-1
    b end_load
err_bpp:
    ldr x0, =msg_err_bpp
    bl print_str
    mov x0, #-1
    b end_load
err_comp:
    ldr x0, =msg_err_comp
    bl print_str
    mov x0, #-1
    b end_load
err_dim:
    ldr x0, =msg_err_dim
    bl print_str
    mov x0, #-1

end_load:
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #64
    ret

// ==========================================================
// bmp_get_info: Obtiene offset, ancho, alto (abs) y stride
// Entrada: x0 = buffer BMP
// Salida:  x0 = pixel_offset, x1 = ancho, x2 = alto_abs, x3 = stride
// ==========================================================
bmp_get_info:
    ldr w4, [x0, #0x0A]     // offset píxeles
    ldr w1, [x0, #0x12]     // ancho
    ldrsw x2, [x0, #0x16]   // alto con signo
    cmp x2, #0
    bge 1f
    neg x2, x2              // valor absoluto
1:
    // stride = ((ancho * 3) + 3) & ~3
    mov x3, #3
    mul x3, x1, x3
    add x3, x3, #3
    and x3, x3, #-4
    mov x0, x4
    ret

// ==========================================================
// save_bmp: Guarda un buffer BMP en un archivo nuevo
// Entrada: x0 = ruta salida, x1 = buffer, x2 = tamaño total
// ==========================================================
save_bmp:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]

    mov x19, x0             // ruta
    mov x20, x1             // buffer
    mov x21, x2             // tamaño

    // openat(AT_FDCWD=-100, path, O_WRONLY|O_CREAT|O_TRUNC=0x241, 0644)
    mov x0, #-100
    mov x1, x19
    mov x2, #0x241
    mov x3, #0644
    mov x8, #56
    svc #0
    cmp x0, #0
    blt 1f
    mov x22, x0

    // write(fd, buffer, size)
    mov x0, x22
    mov x1, x20
    mov x2, x21
    mov x8, #64
    svc #0

    // close(fd)
    mov x0, x22
    mov x8, #57
    svc #0

    ldr x0, =msg_ok_save
    bl print_str
    mov x0, x19
    bl print_str
    ldr x0, =msg_nl
    bl print_str
    mov x0, #0
    b 2f
1:
    ldr x0, =msg_err_write
    bl print_str
    mov x0, #-1
2:
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret
