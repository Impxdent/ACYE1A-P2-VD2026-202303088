# Proyecto 2: Editor de Imágenes BMP y Esteganografía LSB en ARM64

**Curso:** Arquitectura de Computadores y Ensambladores 1  
**Nombre:** Eldan Andre Escobar Asturias
**Carnet:** 202303088  
**Fecha de entrega:** 28 de diciembre de 2026  

## 1. Descripción General
Aplicación de consola desarrollada íntegramente en ensamblador **ARM64 (AArch64)** para Linux, sin librerías estándar de C (`printf`, `malloc`), sin instrucciones de punto flotante (`fmul`, `fadd`) y sin SIMD/NEON. Permite cargar imágenes **BMP de 24 bits sin compresión**, aplicar filtros fotográficos con aritmética de punto fijo y ocultar/extraer mensajes ASCII mediante esteganografía **LSB (Least Significant Bit)**.

## 2. Arquitectura y Módulos
El código está estructurado en módulos independientes que cumplen con la convención de llamadas **AAPCS64** (`x0–x7` para argumentos, preservación de `x19–x28`, `x29` y `x30` en el stack):

| Archivo | Responsabilidad |
| :--- | :--- |
| `src/main.s` | Punto de entrada (`_start`), buffers en `.bss` (10 MB src/dst) y menú interactivo de 6 opciones. |
| `src/bmp.s` | Apertura (`openat`), validación de firma `"BM"`, 24 bpp, compresión `0`, dimensiones y escritura de nuevos archivos. |
| `src/filtros.s` | Implementación de **Sepia**, **Escala de Grises** y **Negativo**, incluyendo *clamping* a `[0, 255]` y detalle del primer píxel. |
| `src/esteganografia.s` | Ocultamiento y extracción LSB saltando el *padding* de cada fila, validación de capacidad y terminador nulo `0x00`. |
| `src/utils.s` | Rutinas de E/S por syscalls (`write`, `read`), conversión entero-ASCII y manipulación de cadenas. |
| `Makefile` | Ensamblado con `aarch64-linux-gnu-as`, enlazado con `aarch64-linux-gnu-ld` y ejecución en `qemu-aarch64`. |

## 3. Formato BMP y Padding
Una imagen BMP de 24 bits sin compresión consta de una cabecera de **54 bytes**:
* `0x00`: Firma `'BM'`
* `0x0A`: Offset donde inicia la matriz de píxeles
* `0x12`: Ancho en píxeles
* `0x16`: Alto en píxeles
* `0x1C`: Profundidad de color (`24` bits/píxel)
* `0x1E`: Compresión (`0` = BI_RGB)

Los píxeles se almacenan en orden **B, G, R** y cada fila se alinea a múltiplos de 4 bytes (*stride*):
`stride = ((ancho * 3) + 3) & ~3`

## 4. Fórmulas de Filtros (Aritmética Entera x1024)
Para evitar punto flotante, los coeficientes se escalan por **1024**, se suma **512** para redondeo y se aplica corrimiento lógico a la derecha `lsr #10`:

* **Sepia:**
  * `R' = clamp((402*R + 787*G + 194*B + 512) >> 10, 0, 255)`
  * `G' = clamp((357*R + 702*G + 172*B + 512) >> 10, 0, 255)`
  * `B' = clamp((279*R + 547*G + 134*B + 512) >> 10, 0, 255)`
* **Escala de Grises:**
  * `Y = (306*R + 601*G + 117*B + 512) >> 10` (asignado a R, G y B)
* **Negativo Fotográfico:**
  * `canal' = canal EOR 0xFF` (equivalente a `255 - canal`)

## 5. Esteganografía LSB
* **Capacidad máxima:** `(len(mensaje) + 1) * 8 <= ancho * alto * 3`
* **Ocultar:** Se limpia el bit menos significativo (`AND 0xFE`) y se inserta el bit correspondiente del carácter (`ORR bit`), saltando el *padding* de cada fila y finalizando con el byte nulo `0x00`.
* **Extraer:** Se reconstruyen bytes leyendo 8 LSB consecutivos (saltando *padding*) hasta encontrar `0x00` o alcanzar el límite de 100 caracteres.

## 6. Diagrama de Flujo
```text
[Inicio]
   |
   v
[Solicitar ruta absoluta BMP]
   |
   v
[Validar cabecera 54 bytes] --(Error)--> [Mostrar error y reintentar]
   | (Válido)
   v
[Mostrar Menú Principal]
   |-- 1. Filtro Sepia ----------> [Procesar + imprimir px0] --> [Guardar BMP nuevo]
   |-- 2. Escala de Grises ------> [Procesar + imprimir px0] --> [Guardar BMP nuevo]
   |-- 3. Negativo --------------> [Procesar + imprimir px0] --> [Guardar BMP nuevo]
   |-- 4. Ocultar mensaje LSB ---> [Validar capacidad + LSB] --> [Guardar BMP nuevo]
   |-- 5. Extraer mensaje LSB ---> [Leer LSB hasta 0x00] ------> [Imprimir mensaje]
   |-- 6. Salir -----------------> [syscall exit(0)]
