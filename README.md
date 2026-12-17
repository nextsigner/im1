# IM1 - Instrumento musical para Runik

Flauta en pantalla con 8 zonas táctiles. Se sostiene el celular con los
pulgares por detrás, pantalla hacia arriba, y se toca con 4 dedos de cada mano.

La pantalla está dividida en 2 mitades (en Android, a pantalla completa):

- **Mitad izquierda (mano izquierda), graves:** DO RE MI FA, de arriba abajo.
- **Mitad derecha (mano derecha), agudas:** SOL LA SI DO', de arriba abajo.

## Sonido

El sonido lo hace **FluidSynth**, con el plugin
[runik-fluidsynth-plugin](https://github.com/nextsigner/runik-fluidsynth-plugin). La primera vez
se descarga solo (hace falta internet). Necesita una versión de Runik con carga de plugins.

Mientras se descarga, o si no se puede cargar, im1 funciona igual con los WAV de `sonidos/`
(`SonidosWav.qml`) y arriba dice por qué ("Sonido básico: ...").

## Botones

- **Instrumento:** FLAUTA, DULCE, ZAMPOÑA, JAPONESA (shakuhachi), SILBIDO y OCARINA.
- **FX SÍ / FX NO:** prende o apaga el efecto de los sensores.
- **TECLADO / AGUJEROS:** el modo de tocar.
  - **TECLADO** (al abrir): cada zona es una nota, DO RE MI FA SOL LA SI DO'.
    Suena mientras el dedo está apoyado y se pueden tocar varias juntas.
  - **AGUJEROS:** como una flauta. Se cuentan las zonas tapadas seguidas
    desde la 1 (1 a 4 a la izquierda, 5 a 8 a la derecha): las 8 = DO, 7 = RE, 6 = MI,
    5 = FA, 4 = SOL, 3 = LA, 2 = SI, 1 = DO agudo. Suena una sola nota a la vez.

## Los sensores cambian la tonalidad

- **Inclinación (acelerómetro):** con el celular acostado, pantalla arriba, la nota es justa.
  Al desnivelarlo sube de a poco, hasta 2 semitonos a los 45 grados.
- **Norte (brújula):** apuntando al norte, la flauta está en DO. Cada 30 grados de desvío, hacia
  cualquiera de los dos lados, baja 1 semitono; apuntando al sur baja 6.

Las dos cosas se suman y también mueven las notas que ya están sonando. Arriba se ven los grados
y, entre paréntesis, los semitonos. Se ajusta en `main.qml` con `maxInclinacion` y
`gradosPorSemitono`.

Sin el plugin, los sensores distorsionan el sonido en lugar de cambiar la tonalidad.

## Archivos WAV de reserva

Cada nota tiene 3 capas (limpia, `_dist` y `_mod`). Se generan con
`python3 herramientas/generar_sonidos.py` (necesita numpy).
