.text
.align 2

.global print_str
.global print_int
.global read_line
.global str_len
.global str_copy

// ==========================================================
// print_str: Imprime una cadena terminada en '\0'
// Entrada: x0 = dirección de la cadena
// ==========================================================
print_str:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x19, [sp, #16]

    mov x19, x0             // Guardar puntero
    bl str_len              // x0 = longitud
    mov x2, x0              // x2 = longitud
    mov x1, x19             // x1 = buffer
    mov x0, #1              // fd = stdout
    mov x8, #64             // syscall write
    svc #0

    ldr x19, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

// ==========================================================
// str_len: Calcula la longitud de una cadena terminada en '\0'
// Entrada: x0 = dirección de la cadena
// Salida:  x0 = longitud (sin contar '\0')
// ==========================================================
str_len:
    mov x1, x0
1:
    ldrb w2, [x1], #1
    cbnz w2, 1b
    sub x0, x1, x0
    sub x0, x0, #1
    ret

// ==========================================================
// str_copy: Copia una cadena terminada en '\0'
// Entrada: x0 = destino, x1 = origen
// ==========================================================
str_copy:
1:
    ldrb w2, [x1], #1
    strb w2, [x0], #1
    cbnz w2, 1b
    ret

// ==========================================================
// read_line: Lee desde stdin y reemplaza '\n' (0x0A) por '\0'
// Entrada: x0 = buffer destino, x1 = tamaño máximo
// Salida:  x0 = longitud leída (sin '\n')
// ==========================================================
read_line:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x19, x20, [sp, #16]

    mov x19, x0             // x19 = buffer
    mov x2, x1              // x2 = max bytes
    mov x1, x0              // x1 = buffer
    mov x0, #0              // fd = stdin
    mov x8, #63             // syscall read
    svc #0

    cmp x0, #0
    ble 3f

    mov x20, #0             // índice
1:
    cmp x20, x0
    bge 2f
    ldrb w3, [x19, x20]
    cmp w3, #0x0A           // '\n'
    beq 2f
    cmp w3, #0x0D           // '\r'
    beq 2f
    add x20, x20, #1
    b 1b
2:
    strb wzr, [x19, x20]    // Poner '\0'
    mov x0, x20             // Retornar longitud
3:
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

// ==========================================================
// print_int: Imprime un entero con signo de 64 bits en decimal
// Entrada: x0 = número entero
// ==========================================================
print_int:
    stp x29, x30, [sp, #-64]!
    mov x29, sp
    add x9, sp, #48         // Fin del buffer temporal en el stack
    strb wzr, [x9]          // Terminador nulo

    mov x10, #0             // Bandera negativo
    cmp x0, #0
    bge 1f
    mov x10, #1
    neg x0, x0
1:
    mov x11, #10
    cbz x0, 3f
2:
    udiv x12, x0, x11
    msub x13, x12, x11, x0  // residuo = x0 - x12*10
    add w13, w13, #'0'
    sub x9, x9, #1
    strb w13, [x9]
    mov x0, x12
    cbnz x0, 2b
    b 4f
3:
    mov w13, #'0'
    sub x9, x9, #1
    strb w13, [x9]
4:
    cbz x10, 5f
    mov w13, #'-'
    sub x9, x9, #1
    strb w13, [x9]
5:
    mov x0, x9
    bl print_str

    ldp x29, x30, [sp], #64
    ret
