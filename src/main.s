.data
msg_ask_path:   .asciz "\nIngrese la ruta del archivo BMP: "
msg_ask_out:    .asciz "Ingrese la ruta del archivo BMP de salida: "
msg_ask_msg:    .asciz "Ingrese el mensaje ASCII a ocultar: "
msg_menu:       .asciz "\n==== MENU PRINCIPAL ====\n
                        1. Aplicar filtro sepia\n
                        2. Aplicar escala de grises\n
                        3. Aplicar negativo fotografico\n
                        4. Ocultar mensaje en la imagen\n
                        5. Extraer mensaje de la imagen\n
                        6. Salir\n
                        ========================\n
                        Seleccione una opcion: "
msg_inv_opt:    .asciz "Opcion invalida\n"
msg_bye:        .asciz "Fin del programa\n"

.bss
.align 4
.equ MAX_IMG_SIZE, 16777216   // 16 MB
img_src:        .space MAX_IMG_SIZE
img_dst:        .space MAX_IMG_SIZE
path_in:        .space 512
path_out:       .space 512
opt_buf:        .space 16
msg_buf:        .space 2048
ext_buf:        .space 128

.text
.align 2
.global _start

_start:
ask_input:
    ldr x0, =msg_ask_path
    bl print_str
    ldr x0, =path_in
    mov x1, #511
    bl read_line
    ldr x0, =path_in
    ldr x1, =img_src
    ldr x2, =MAX_IMG_SIZE
    bl load_and_validate_bmp
    cmp x0, #0
    blt ask_input
    mov x19, x0             // guarda tamaño del archivo bmp

menu_loop:
    ldr x0, =msg_menu
    bl print_str
    ldr x0, =opt_buf
    mov x1, #15
    bl read_line
    ldr x0, =opt_buf
    ldrb w20, [x0]          // primer caracter de la opcion
    cmp w20, #'1'
    beq opt_sepia
    cmp w20, #'2'
    beq opt_gris
    cmp w20, #'3'
    beq opt_neg
    cmp w20, #'4'
    beq opt_hide
    cmp w20, #'5'
    beq opt_extract
    cmp w20, #'6'
    beq opt_exit
    ldr x0, =msg_inv_opt
    bl print_str
    b menu_loop

opt_sepia:
    ldr x0, =img_src
    ldr x1, =img_dst
    mov x2, x19
    bl apply_sepia
    b ask_and_save

opt_gris:
    ldr x0, =img_src
    ldr x1, =img_dst
    mov x2, x19
    bl apply_grayscale
    b ask_and_save

opt_neg:
    ldr x0, =img_src
    ldr x1, =img_dst
    mov x2, x19
    bl apply_negative
    b ask_and_save

opt_hide:
    ldr x0, =msg_ask_msg
    bl print_str
    ldr x0, =msg_buf
    mov x1, #2047
    bl read_line
    mov x4, x0              // largo del mensaje
    ldr x0, =img_src
    ldr x1, =img_dst
    mov x2, x19
    ldr x3, =msg_buf
    bl hide_message
    cmp x0, #0
    blt menu_loop
    b ask_and_save

opt_extract:
    ldr x0, =img_src
    ldr x1, =ext_buf
    bl extract_message
    b menu_loop

ask_and_save:
    ldr x0, =msg_ask_out
    bl print_str
    ldr x0, =path_out
    mov x1, #511
    bl read_line
    ldr x0, =path_out
    ldr x1, =img_dst
    mov x2, x19
    bl save_bmp
    b menu_loop
    
opt_exit:
    ldr x0, =msg_bye
    bl print_str
    mov x0, #0
    mov x8, #93             // syscall exit
    svc #0
