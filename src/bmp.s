.data
msg_err_abs:    .asciz "Error: La ruta debe iniciar con /"
msg_err_open:   .asciz "Error: No se pudo abrir el archivo BMP"
msg_err_size:   .asciz "Error: Archivo muy pequeño o vacío"
msg_err_bm:     .asciz "Error: El archivo no tiene firma BM"
msg_err_bpp:    .asciz "Error: La imagen no es de 24 bits por píxel"
msg_err_comp:   .asciz "Error: La imagen BMP tiene compresión, debe ser 0"
msg_err_dim:    .asciz "Error: Ancho o alto inválidos, deben ser mayores a 0"
msg_err_write:  .asciz "Error: No se pudo crear o escribir el archivo de salida"
msg_ok_load:    .asciz "Imagen BMP cargada y validada"
msg_ok_save:    .asciz "Archivo guardado: "
msg_nl:         .asciz "\n"

.text
.align 2
.global load_and_validate_bmp
.global save_bmp
.global bmp_get_info

// carga el bmp y revisa que cumpla las validaciones
// recibe: x0=ruta, x1=buffer, x2=max bytes
// devuelve: x0=bytes leidos o -1 si falla
load_and_validate_bmp:
    stp x29, x30, [sp, #-64]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    mov x19, x0             // ruta
    mov x20, x1             // buffer
    mov x21, x2             // max bytes

    // revisa que la ruta sea absoluta
    ldrb w3, [x19]
    cmp w3, #'/'
    bne err_abs

    // abre el archivo solo lectura
    mov x0, #-100
    mov x1, x19
    mov x2, #0
    mov x3, #0
    mov x8, #56
    svc #0
    cmp x0, #0
    blt err_open
    mov x22, x0             // fd

    // lee el archivo al buffer
    mov x0, x22
    mov x1, x20
    mov x2, x21
    mov x8, #63
    svc #0
    mov x19, x0             // bytes leidos

    // cierra el archivo
    mov x0, x22
    mov x8, #57
    svc #0
    cmp x19, #54
    blt err_size

    // revisa firma BM al inicio
    ldrb w3, [x20, #0]
    cmp w3, #'B'
    bne err_bm
    ldrb w3, [x20, #1]
    cmp w3, #'M'
    bne err_bm

    // revisa que sea de 24 bpp en offset 0x1C
    ldrh w3, [x20, #0x1C]
    cmp w3, #24
    bne err_bpp

    // revisa que no tenga compresion en offset 0x1E
    ldr w3, [x20, #0x1E]
    cmp w3, #0
    bne err_comp

    // revisa ancho y alto validos en 0x12 y 0x16
    ldr w3, [x20, #0x12]
    cmp w3, #0
    ble err_dim
    ldr w4, [x20, #0x16]
    cmp w4, #0
    beq err_dim
    ldr x0, =msg_ok_load
    bl print_str
    mov x0, x19             // devuelve bytes leidos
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

// saca offset, ancho, alto positivo y stride de la cabecera
// recibe: x0=buffer
// devuelve: x0=offset, x1=ancho, x2=alto, x3=stride
bmp_get_info:
    ldr w4, [x0, #0x0A]     // offset pixeles
    ldr w1, [x0, #0x12]     // ancho
    ldrsw x2, [x0, #0x16]   // alto con signo
    cmp x2, #0
    bge calc_stride
    neg x2, x2              // lo pasa a positivo

calc_stride:
    // alinea cada fila a multiplo de 4 bytes
    mov x3, #3
    mul x3, x1, x3
    add x3, x3, #3
    and x3, x3, #-4
    mov x0, x4
    ret

// guarda el buffer en un archivo bmp nuevo
// recibe: x0=ruta salida, x1=buffer, x2=tamano
save_bmp:
    stp x29, x30, [sp, #-48]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    mov x19, x0             // ruta
    mov x20, x1             // buffer
    mov x21, x2             // tamaño

    // abre o crea el archivo en modo escritura
    mov x0, #-100
    mov x1, x19
    mov x2, #0x241
    mov x3, #0644
    mov x8, #56
    svc #0
    cmp x0, #0
    blt save_err
    mov x22, x0

    // escribe todo el buffer
    mov x0, x22
    mov x1, x20
    mov x2, x21
    mov x8, #64
    svc #0

    // cierra el archivo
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
    b save_end

save_err:
    ldr x0, =msg_err_write
    bl print_str
    mov x0, #-1
    
save_end:
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #48
    ret
