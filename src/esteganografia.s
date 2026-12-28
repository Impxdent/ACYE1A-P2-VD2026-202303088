.data
msg_err_cap:    .asciz "El mensaje excede la capacidad de la imagen"
msg_ok_hide:    .asciz "Mensaje ocultado correctamente"
msg_extracted:  .asciz "Mensaje extraido: "
msg_no_msg:     .asciz "No se encontro un mensaje valido"
msg_nl:         .asciz "\n"
msg_segunda:    .asciz "Segunda letra: \""
msg_q_arrow:    .asciz "\" > "
msg_arrow:      .asciz " > "
msg_dash:       .asciz "-----------------\n"

.text
.align 2

.global hide_message
.global extract_message

// Oculta una cadena terminada en \0 usando lsb en los bytes de pixeles
// Parámetros: x0=src, x1=dst, x2=file_size, x3=msg_ptr, x4=msg_len
// imprime:    x0=0 si todo salio bien, -1 si no cabe el mensaje
hide_message:
    stp x29, x30, [sp, #-96]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]
    stp x27, x28, [sp, #80]

    mov x19, x0             // buffer original
    mov x20, x1             // buffer destino
    mov x21, x2             // tamaño total del archivo bmp
    mov x22, x3             // dirección del mensaje
    mov x23, x4             // largo del mensaje

    // copiamos toda la imagen para no alterar la original
    mov x5, #0
copiar_archivo:
    cmp x5, x21
    bge leer_cabecera
    ldrb w6, [x19, x5]
    strb w6, [x20, x5]
    add x5, x5, #1
    b copiar_archivo

leer_cabecera:
    mov x0, x20
    bl bmp_get_info         // devuelve x0=offset, x1=ancho, x2=alto, x3=stride
    mov x24, x0             // offset donde empiezan los píxeles
    mov x25, x1             // ancho en píxeles
    mov x26, x2             // alto en píxeles
    mov x27, x3             // stride real de fila 

    // cada caracter necesita 8 bytes de color
    add x5, x23, #1
    lsl x5, x5, #3          // (msg_len + 1) * 8 bits
    mul x6, x25, x26
    mov x7, #3
    mul x6, x6, x7          // total de bytes útiles (ancho * alto * 3)
    cmp x5, x6
    bgt hide_err_cap

    mul x28, x25, x7        // bytes útiles por fila 
    mov x9, #0              // índice de carácter en el mensaje
    mov x10, #0             // índice lineal de byte útil en la imagen

bucle_caracter:
    cmp x9, x23
    bgt hide_done
    beq es_nulo
    ldrb w11, [x22, x9]
    b revisar_traza_header

es_nulo:
    mov w11, #0             // terminador \0 al final del mensaje

revisar_traza_header:
    // Si estamos en el segundo carácter y no es \0, imprimimos su valor
    cmp x9, #1
    bne iniciar_bits
    cmp x9, x23
    bge iniciar_bits

    stp x9, x10, [sp, #-32]!
    stp x11, x12, [sp, #16]

    ldr x0, =msg_segunda
    bl print_str

    // Imprimir la letra literal usando write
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

    ldr w0, [sp, #16]       // recuperar w11 para imprimirlo en binario
    bl print_bin8

    ldr x0, =msg_nl
    bl print_str

    ldp x11, x12, [sp, #16]
    ldp x9, x10, [sp], #32

iniciar_bits:
    mov x12, #0             // bit actual 

bucle_bits:
    cmp x12, #8
    bge siguiente_caracter

    // Convertir índice útil a fila y columna saltando el padding de cada fila
    udiv x13, x10, x28      // fila = x10 / (ancho * 3)
    msub x14, x13, x28, x10 // columna = x10 % (ancho * 3)
    mul x15, x13, x27       // fila * stride
    add x15, x15, x14
    add x15, x15, x24       // posición real dentro de dst

    ldrb w16, [x20, x15]    // leer byte actual del píxel
    mov w6, w16             // guardar copia original para la traza
    and w16, w16, #0xFE     // poner el bit menos significativo en 0
    lsr w17, w11, w12       // traer el bit del carácter a la posición 0
    and w17, w17, #1
    orr w16, w16, w17       // insertar el bit en el LSB
    strb w16, [x20, x15]

    // Mostrar comparación original > modificado solo para el segundo carácter
    cmp x9, #1
    bne avanzar_bit
    cmp x9, x23
    bge avanzar_bit

    stp x9, x10, [sp, #-48]!
    stp x11, x12, [sp, #16]
    stp x6, x16, [sp, #32]

    mov w0, w6
    bl print_bin8

    ldr x0, =msg_arrow
    bl print_str

    ldr w0, [sp, #40]       // w16 respaldado en el stack
    bl print_bin8

    ldr x0, =msg_nl
    bl print_str

    // Separador visual cada 3 bytes o sea un píxel RGB completo
    ldr x12, [sp, #24]
    cmp x12, #2
    beq imprimir_separador
    cmp x12, #5
    beq imprimir_separador
    b restaurar_traza

imprimir_separador:
    ldr x0, =msg_dash
    bl print_str

restaurar_traza:
    ldp x6, x16, [sp, #32]
    ldp x11, x12, [sp, #16]
    ldp x9, x10, [sp], #48

avanzar_bit:
    add x10, x10, #1
    add x12, x12, #1
    b bucle_bits

siguiente_caracter:
    add x9, x9, #1
    b bucle_caracter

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

// Extrae el mensaje oculto leyendo el LSB de cada byte de color hasta hallar \0
// Parámetros: x0=bmp_buf, x1=out_buf
extract_message:
    stp x29, x30, [sp, #-96]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    stp x25, x26, [sp, #64]
    stp x27, x28, [sp, #80]

    mov x19, x0             // buffer de la imagen
    mov x20, x1             // buffer donde guardaremos el texto

    mov x0, x19
    bl bmp_get_info
    mov x24, x0             // offset de píxeles
    mov x25, x1             // ancho
    mov x26, x2             // alto
    mov x27, x3             // stride

    mov x7, #3
    mul x28, x25, x7        // bytes útiles por fila

    mov x9, #0              // contador de caracteres leídos (máx 100)
    mov x10, #0             // índice de byte útil global

ext_char_loop:
    cmp x9, #100
    bge ext_no_null

    mov w11, #0             // acumulador del carácter actual
    mov x12, #0             // bit actual 

ext_bit_loop:
    cmp x12, #8
    bge ext_check_char

    udiv x13, x10, x28
    msub x14, x13, x28, x10
    mul x15, x13, x27
    add x15, x15, x14
    add x15, x15, x24

    ldrb w16, [x19, x15]
    and w16, w16, #1        // quedarnos solo con el LSB
    lsl w16, w16, w12       // ubicarlo en su posición original
    orr w11, w11, w16       // sumarlo al carácter

    add x10, x10, #1
    add x12, x12, #1
    b ext_bit_loop

ext_check_char:
    strb w11, [x20, x9]
    cbz w11, ext_found      // si es \0, terminamos de leer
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

// Imprime un byte (w0) como 8 caracteres binarios por consola.
print_bin8:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x19, [sp, #16]
    mov w19, w0

    mov x2, #7              // empezamos por el bit más significativo
    sub sp, sp, #16
    mov x3, sp

convertir_bit:
    lsr w4, w19, w2
    and w4, w4, #1
    add w4, w4, #'0'        // convertir 0/1 a ASCII '0'/'1'
    strb w4, [x3], #1
    subs x2, x2, #1
    b.ge convertir_bit

    mov x0, #1              // stdout
    mov x1, sp
    mov x2, #8
    mov x8, #64             // syscall write
    svc #0

    add sp, sp, #16
    ldr x19, [sp, #16]
    ldp x29, x30, [sp], #32
    ret
