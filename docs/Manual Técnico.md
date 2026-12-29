# Documentación Técnica: Editor de Imágenes BMP y Esteganografía LSB en ARM64

**Curso:** Arquitectura de Computadores y Ensambladores 1  
**Nombre:** Eldan Andre Escobar Asturias  
**Carnet:** 202303088  
**Fecha:** 28 de diciembre de 2026  

---

## 1. Arquitectura del Programa

El proyecto está escrito completamente en ensamblador **ARM64 (AArch64)** para Linux, sin librerías estándar de C (`printf`, `malloc`, etc.), sin instrucciones de punto flotante (`fmul`, `fadd`, etc.) y sin SIMD/NEON. Toda la entrada y salida se realiza mediante llamadas al sistema (*syscalls*) directas (`openat`, `read`, `write`, `close`, `exit`) y toda la aritmética usa enteros de 32/64 bits.

El código se divide en cinco módulos independientes que respetan la convención de llamadas **AAPCS64**:
* `x0–x7` para paso de argumentos y valor de retorno (`x0`).
* `x19–x28` como registros preservados (*callee-saved*) que cada rutina respalda y restaura en el *stack*.
* `x29` (*Frame Pointer*) y `x30` (*Link Register*) respaldados con `stp`/`ldp` al inicio y final de las rutinas no hoja.

| Archivo | Rol dentro del sistema |
| :--- | :--- |
| `src/main.s` | Punto de entrada (`_start`), reserva de buffers en `.bss` (**16 MB** para `img_src` e `img_dst`) y bucle del menú principal. |
| `src/bmp.s` | Carga y validación de cabecera BMP (54 bytes), cálculo de *stride*/*padding* y escritura de archivos de salida. |
| `src/filtros.s` | Implementación de **Sepia**, **Escala de Grises** y **Negativo**, *clamping* a $[0, 255]$ y traza del primer píxel. |
| `src/esteganografia.s` | Ocultamiento y extracción LSB saltando el *padding* de cada fila, validación de capacidad, límite de 100 caracteres y traza binaria del 2.º carácter (`print_bin8`). |
| `src/utils.s` | Rutinas auxiliares de E/S (`print_str`, `print_int`, `read_line`) y manejo de cadenas (`str_len`, `str_copy`). |

---

## 2. Flujo del Menú

El programa siempre opera sobre la imagen original cargada al inicio (`img_src`) y escribe los resultados en un buffer independiente (`img_dst`) para no corromper el archivo base en memoria:

1. **Carga inicial:** solicita la ruta absoluta del archivo BMP (debe iniciar con `'/'`). Si falla alguna validación, muestra el error y vuelve a pedir la ruta.
2. **Menú principal (6 opciones):**
   * `1` **Aplicar filtro sepia:** procesa `img_src` $\rightarrow$ `img_dst`, imprime el cálculo del primer píxel y pide la ruta de salida.
   * `2` **Aplicar escala de grises:** procesa `img_src` $\rightarrow$ `img_dst`, imprime el cálculo del primer píxel y pide la ruta de salida.
   * `3` **Aplicar negativo fotográfico:** procesa `img_src` $\rightarrow$ `img_dst`, imprime el cálculo del primer píxel y pide la ruta de salida.
   * `4` **Ocultar mensaje en la imagen:** lee el mensaje ASCII, valida la capacidad en la imagen, inserta bits por LSB, imprime la traza binaria del segundo carácter y pide la ruta de salida.
   * `5` **Extraer mensaje de la imagen:** lee los LSB de `img_src` hasta encontrar el terminador nulo `0x00` o alcanzar el límite de 100 caracteres e imprime el resultado.
   * `6` **Salir:** ejecuta `syscall exit(0)` (`x8 = #93`).
3. **Validación:** cualquier opción distinta de `1–6` muestra `"Opcion invalida. Intente de nuevo."` y regresa al menú.

---

## 3. Rutinas Principales

### `src/bmp.s`
* `load_and_validate_bmp(x0=ruta, x1=buffer, x2=max_bytes) -> x0`: valida ruta absoluta, abre con `openat` (`x8 = 56`), lee hasta 16 MB con `read` (`x8 = 63`), cierra con `close` (`x8 = 57`) y verifica firma `'BM'`, `24 bpp`, compresión `0` y dimensiones válidas. Retorna los bytes leídos o `-1` si hay error.
* `bmp_get_info(x0=buffer) -> (x0=offset, x1=ancho, x2=alto_abs, x3=stride)`: extrae los campos de la cabecera y calcula el *stride* alineado a múltiplos de 4 bytes.
* `save_bmp(x0=ruta, x1=buffer, x2=tamano) -> x0`: crea o trunca el archivo destino (`O_WRONLY | O_CREAT | O_TRUNC = 0x241`, permisos `0644`), escribe el buffer completo y cierra el descriptor.

### `src/filtros.s`
* `clamp_byte(w0) -> w0`: recorta cualquier canal calculado al rango $[0, 255]$.
* `apply_sepia(x0=src, x1=dst, x2=size)`: copia el archivo completo (cabecera + píxeles + padding) y aplica la matriz sepia en punto fijo ($\times 1024$) con redondeo y *clamping*.
* `apply_grayscale(x0=src, x1=dst, x2=size)`: calcula la luminancia `Y` en punto fijo y asigna el mismo valor a los canales `B`, `G` y `R`.
* `apply_negative(x0=src, x1=dst, x2=size)`: invierte cada canal con `eor #0xFF` (equivalente a `255 - canal`).

### `src/esteganografia.s`
* `hide_message(x0=src, x1=dst, x2=size, x3=msg, x4=len)`: verifica capacidad, copia la imagen base, inserta cada bit del mensaje (más el terminador nulo `0x00`) saltando el *padding* y llama a `print_bin8` para mostrar la traza del segundo carácter (índice `1`).
* `extract_message(x0=src, x1=out_buf)`: reconstruye bytes de 8 en 8 a partir de los LSB de cada canal útil hasta toparse con `0x00` o llegar a **100 caracteres**; si se excede el límite sin terminador nulo, muestra error.
* `print_bin8(w0)`: imprime un byte en formato binario (8 dígitos `'0'` o `'1'`).

### `src/utils.s`
* `print_str(x0=cadena)`: calcula el largo con `str_len` y escribe en `stdout` (`x8 = 64`).
* `print_int(x0=entero)`: convierte un entero con signo de 64 bits a ASCII decimal en el *stack* y lo imprime.
* `read_line(x0=buffer, x1=max) -> x0`: lee de `stdin` (`x8 = 63`) y reemplaza `\n` (`0x0A`) o `\r` (`0x0D`) por `\0`.
* `str_len(x0=cadena) -> x0` y `str_copy(x0=dst, x1=src)`: cálculo de longitud y copia de cadenas terminadas en `\0`.

---

## 4. Formato de la Cabecera BMP y Padding

Una imagen BMP de 24 bits sin compresión comienza con una cabecera de **54 bytes** en formato *Little Endian*:

| Offset | Tamaño | Descripción | Valor esperado |
| :--- | :---: | :--- | :--- |
| `0x00` | 2 bytes | Firma del archivo | `'B'`, `'M'` (`0x42 0x4D`) |
| `0x02` | 4 bytes | Tamaño total del archivo | Variable |
| `0x0A` | 4 bytes | Offset donde inicia la matriz de píxeles | Usualmente `54` (`0x36`) |
| `0x12` | 4 bytes | Ancho de la imagen en píxeles | $> 0$ |
| `0x16` | 4 bytes | Alto de la imagen en píxeles (con signo) | $\neq 0$ (se usa $|alto|$) |
| `0x1C` | 2 bytes | Bits por píxel (profundidad de color) | `24` (`0x18 0x00`) |
| `0x1E` | 4 bytes | Tipo de compresión | `0` (`BI_RGB`, sin compresión) |

Los píxeles se almacenan en orden **B, G, R** (3 bytes por píxel). Cada fila se alinea a múltiplos de **4 bytes** (*stride*):

$$\text{stride} = ((\text{ancho} \times 3) + 3) \mathbin{\&} \sim 3$$

El número de bytes de *padding* al final de cada fila es $\text{stride} - (\text{ancho} \times 3)$ (entre 0 y 3 bytes). Tanto los filtros como la esteganografía dejan estos bytes intactos.

---

## 5. Fórmulas de los Filtros (Aritmética Entera x1024)

Para evitar el uso de punto flotante, los coeficientes decimales se escalan por $2^{10} = 1024$, se suma **512** para redondear al entero más cercano y se divide entre 1024 usando un corrimiento lógico a la derecha (`lsr #10`).

### Sepia
$$R' = \text{clamp}\big(((402 \cdot R + 787 \cdot G + 194 \cdot B) + 512) \gg 10,\; 0,\; 255\big)$$
$$G' = \text{clamp}\big(((357 \cdot R + 702 \cdot G + 172 \cdot B) + 512) \gg 10,\; 0,\; 255\big)$$
$$B' = \text{clamp}\big(((279 \cdot R + 547 \cdot G + 134 \cdot B) + 512) \gg 10,\; 0,\; 255\big)$$

### Escala de Grises
$$Y = ((306 \cdot R + 601 \cdot G + 117 \cdot B) + 512) \gg 10$$
Se asigna $R' = G' = B' = Y$.

### Negativo Fotográfico
$$\text{canal}' = \text{canal} \oplus \text{0xFF} \quad (\text{equivalente a } 255 - \text{canal})$$

Al aplicar cualquiera de los tres filtros, la consola imprime el RGB original y el RGB resultante del primer píxel (`fila = 0, col = 0`) para facilitar la verificación contra el **Hex Editor**.

---

## 6. Procedimiento de Ocultación y Extracción LSB

### Ocultación (`hide_message`)
1. **Validación de capacidad:** comprueba que quepa el mensaje completo más el byte nulo terminador:
   $$(\text{len}(\text{mensaje}) + 1) \times 8 \le \text{ancho} \times \text{alto} \times 3$$
2. **Inserción bit a bit:** recorre cada carácter (del bit más significativo al menos significativo, `7` hasta `0`), limpia el último bit del byte de color destino con `AND 0xFE` e inserta el bit del carácter con `ORR bit`.
3. **Salto de padding:** usando la posición lineal del byte de color útil, se calcula fila y columna dentro de la fila mediante `udiv`/`msub` para saltar automáticamente los bytes de *padding* al final de cada fila.
4. **Traza binaria del 2.º carácter:** cuando se oculta el índice `1` del mensaje, imprime el carácter en binario y el cambio `original > modificado` de los 8 bytes de imagen utilizados.
5. **Terminador nulo:** al finalizar el texto, oculta un byte `0x00` adicional para marcar el fin del mensaje.

### Extracción (`extract_message`)
1. Recorre los bytes de color útiles desde el offset de píxeles saltando el *padding* de cada fila.
2. En bloques de 8 bytes, aísla el LSB con `AND #1` y reconstruye el byte con `LSL #1` y `ORR`.
3. Si el byte reconstruido es `0x00`, cierra la cadena e imprime el mensaje extraído.
4. Si se alcanzan **100 caracteres** sin encontrar `0x00`, detiene la lectura y muestra un mensaje de error.

---
