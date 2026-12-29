.text
.align 2
.global print_str
.global print_int
.global read_line
.global str_len
.global str_copy

// imprime una cadena terminada en '\0'
// recibe: x0=direccion de la cadena
print_str:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    str x19, [sp, #16]
    mov x19, x0             // guarda puntero
    bl str_len
    mov x2, x0              // largo
    mov x1, x19             // buffer
    mov x0, #1              // stdout
    mov x8, #64             // syscall write
    svc #0
    ldr x19, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

// saca el largo de una cadena sin contar '\0'
// recibe: x0=direccion de la cadena
// devuelve: x0=largo
str_len:
    mov x1, x0
len_loop:
    ldrb w2, [x1], #1
    cbnz w2, len_loop
    sub x0, x1, x0
    sub x0, x0, #1
    ret

// copia una cadena terminada en '\0'
// recibe: x0=destino, x1=origen
str_copy:
copy_loop:
    ldrb w2, [x1], #1
    strb w2, [x0], #1
    cbnz w2, copy_loop
    ret

// lee desde stdin y cambia salto de linea por '\0'
// recibe: x0=buffer destino, x1=max bytes
// devuelve: x0=largo leido
read_line:
    stp x29, x30, [sp, #-32]!
    mov x29, sp
    stp x19, x20, [sp, #16]
    mov x19, x0             // buffer
    mov x2, x1              // max bytes
    mov x1, x0              // buffer
    mov x0, #0              // stdin
    mov x8, #63             // syscall read
    svc #0
    cmp x0, #0
    ble read_end
    mov x20, #0             // indice

read_loop:
    cmp x20, x0
    bge read_put_null
    ldrb w3, [x19, x20]
    cmp w3, #0x0A           // '\n'
    beq read_put_null
    cmp w3, #0x0D           // '\r'
    beq read_put_null
    add x20, x20, #1
    b read_loop

read_put_null:
    strb wzr, [x19, x20]    // cierra cadena con '\0'
    mov x0, x20             // devuelve largo

read_end:
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #32
    ret

// imprime un entero con signo de 64 bits en decimal
// recibe: x0=numero
print_int:
    stp x29, x30, [sp, #-64]!
    mov x29, sp
    add x9, sp, #48         // fin del buffer en stack
    strb wzr, [x9]          // terminador nulo
    mov x10, #0             // bandera negativo
    cmp x0, #0
    bge int_positive
    mov x10, #1
    neg x0, x0

int_positive:
    mov x11, #10
    cbz x0, int_zero

int_loop:
    udiv x12, x0, x11
    msub x13, x12, x11, x0  // residuo = x0 - x12 * 10
    add w13, w13, #'0'
    sub x9, x9, #1
    strb w13, [x9]
    mov x0, x12
    cbnz x0, int_loop
    b int_sign

int_zero:
    mov w13, #'0'
    sub x9, x9, #1
    strb w13, [x9]

int_sign:
    cbz x10, int_print
    mov w13, #'-'
    sub x9, x9, #1
    strb w13, [x9]
    
int_print:
    mov x0, x9
    bl print_str
    ldp x29, x30, [sp], #64
    ret
