## Representación de Matrices y Transformación de Píxeles

En el procesamiento de imágenes BMP de 24 bits sin compresión en arquitectura ARM64 (AArch64), los datos de la imagen se manipulan como arreglos lineales en memoria que representan estructuras matriciales.

### 1. Matriz de Imagen (Píxeles BGR y Row Padding)

Aunque conceptualmente una imagen de ancho $W$ y alto $H$ es una matriz de $H \times W$ píxeles, en el archivo BMP se almacena de forma lineal a partir del byte `54` (inmediatamente después de la cabecera). Cada celda de la matriz contiene **3 bytes** en orden **BGR** (*Blue, Green, Red*) y en formato *Little Endian*.

$$
\text{Imagen}_{H \times W} = \begin{pmatrix}
(B_{0,0}, G_{0,0}, R_{0,0}) & (B_{0,1}, G_{0,1}, R_{0,1}) & \cdots & (B_{0,W-1}, G_{0,W-1}, R_{0,W-1}) \\
(B_{1,0}, G_{1,0}, R_{1,0}) & (B_{1,1}, G_{1,1}, R_{1,1}) & \cdots & (B_{1,W-1}, G_{1,W-1}, R_{1,W-1}) \\
\vdots & \vdots & \ddots & \vdots \\
(B_{H-1,0}, G_{H-1,0}, R_{H-1,0}) & (B_{H-1,1}, G_{H-1,1}, R_{H-1,1}) & \cdots & (B_{H-1,W-1}, G_{H-1,W-1}, R_{H-1,W-1})
\end{pmatrix}
$$

#### Cálculo de *Stride* (Alineación a 4 bytes)
El estándar BMP exige que la longitud en bytes de cada fila sea múltiplo de 4. Si $W \times 3$ no es múltiplo de 4, se agregan entre 1 y 3 bytes de relleno (*padding*) al final de cada fila:

$$\text{stride} = ((W \times 3) + 3) \ \& \ \sim 3$$

La dirección en memoria de un píxel en la fila $y$ y columna $x$ se obtiene como:

$$\text{offset}(x, y) = 54 + (y \times \text{stride}) + (x \times 3)$$

---

### 2. Matriz de Transformación del Filtro Sepia

Para aplicar el filtro Sepia, cada píxel original $(R, G, B)$ se multiplica por la siguiente matriz de transformación $3 \times 3$:

$$
\begin{pmatrix} R' \\ G' \\ B' \end{pmatrix} =
\begin{pmatrix}
0.393 & 0.769 & 0.189 \\
0.349 & 0.686 & 0.168 \\
0.272 & 0.534 & 0.131
\end{pmatrix}
\begin{pmatrix} R \\ G \\ B \end{pmatrix}
$$

#### Conversión a Aritmética de Punto Fijo (Sin FPU)
Para evitar el uso de instrucciones de punto flotante en ARM64, cada coeficiente se escala multiplicándolo por $1024$ ($2^{10}$), se efectúan las multiplicaciones y sumas enteras, y finalmente se divide entre $1024$ mediante un desplazamiento lógico a la derecha (`lsr #10`):

$$
\begin{pmatrix} R' \\ G' \\ B' \end{pmatrix} =
\left(
\begin{pmatrix}
402 & 787 & 194 \\
357 & 702 & 172 \\
279 & 547 & 134
\end{pmatrix}
\begin{pmatrix} R \\ G \\ B \end{pmatrix}
\right) \gg 10
$$

*(Posteriormente, cada componente resultante se limita al rango $[0, 255]$ mediante **clamping**: si el valor supera `255`, se fija en `255`).*

---

### 3. Ecuación Matricial de Escala de Grises y Negativo

* **Escala de Grises:** Proyección lineal de los 3 canales hacia un mismo valor de luminancia $Y$:
  $$Y = \frac{R + G + B}{3} \implies \begin{pmatrix} R' \\ G' \\ B' \end{pmatrix} = \begin{pmatrix} Y \\ Y \\ Y \end{pmatrix}$$

* **Negativo Fotográfico:** Complemento a `255` de cada componente de la matriz:
  $$\begin{pmatrix} R' \\ G' \\ B' \end{pmatrix} = \begin{pmatrix} 255 - R \\ 255 - G \\ 255 - B \end{pmatrix}$$
