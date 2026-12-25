# IM1 - Instrumento musical para Runik

Instrumento en pantalla con 16 teclas. Se sostiene el celular con los pulgares por
detrás, pantalla hacia arriba, y se toca con 4 dedos de cada mano.

- **Columna izquierda, graves:** DO RE MI FA SOL LA SI DO', de arriba abajo.
- **Columna derecha, agudas:** RE' MI' FA' SOL' LA' SI' DO'' RE'', de arriba abajo.

Una comilla es la segunda octava y dos, la tercera. Se ve **siempre vertical**, aunque se gire el
celular: con la APK nueva de Runik la pantalla no gira; con una anterior se acomoda el contenido.

## Con teclado físico

Cada tecla de la pantalla muestra la nota y, en un recuadro, la letra del teclado que la toca:

| Fila del teclado | Notas |
|---|---|
| `A S D F G H J K` | DO RE MI FA SOL LA SI DO' |
| `Q W E R T Y U I` | RE' MI' FA' SOL' LA' SI' DO'' RE'' |

Se pueden apretar varias juntas, y sirve también para el tutorial. En el modo AGUJEROS, de A a K son las 8 zonas.

- **Ctrl + ←** y **Ctrl + →**: instrumento anterior y siguiente. El nombre se ve un momento arriba.
- **Ctrl + R**: vuelve a empezar el tutorial.

## El candado

Arriba a la derecha.

- **Cerrado:** se ven solo las teclas. Es para tocar y para seguir el tutorial.
- **Abierto:** se ve el menú junto con las teclas, que sirven solo para probar los sonidos. Si hay
  un tutorial empezado, queda en pausa.

## El menú

- **Instrumento:** `<` y `>` pasan al anterior y al siguiente. Tocando el nombre se abre la lista con
  todos los del SoundFont cargado (136 con TimGM6mb: los 128 de General MIDI y 8 baterías).
- **SENSORES SÍ / NO:** prende o apaga el efecto de la inclinación y la brújula.
- **TECLADO / AGUJEROS:** el modo de tocar. En TECLADO cada tecla es una nota. En AGUJEROS hay 8
  zonas, como en una flauta: se cuentan las tapadas seguidas desde la 1, y las 8 = DO', 7 = RE',
  6 = MI', 5 = FA', 4 = SOL', 3 = LA', 2 = SI', 1 = DO''.
- **TUTORIAL:** elige una canción.

## Tutorial

Al elegir la canción se cierra el candado y empieza:

- La tecla que hay que tocar se marca en **rojo**, con su letra del teclado físico. Al tocarla suena y se marca la siguiente.
- Las otras no suenan ni hacen avanzar. Si la nota se repite, hay que soltar y tocar otra vez.
- Los sensores no cambian la tonalidad.
- Al terminar la canción se ve **¡MUY BIEN!** arriba y, 3 segundos después, empieza otra vez la misma. Para
  elegir otra o salir, abrir el candado: **TUTORIAL** o **FIN TUTORIAL**.
- Si la nota lleva sostenido o bemol, la tecla cambia de nombre (FA#, MIb) y suena así esa vez.

Canciones: Feliz cumpleaños, Jingle Bells (estribillo) e Himno Nacional Argentino (la estrofa, de
"Oíd, mortales" a "salud"). Están en `canciones.js`.

El Himno se pasó a DO mayor desde la partitura de
[Cantorion](https://cantorion.org/music/3787/), en SI bemol, que no incluye el coro.

## Sonido

Lo hace **FluidSynth**, con el plugin
[runik-fluidsynth-plugin](https://github.com/nextsigner/runik-fluidsynth-plugin). La primera vez se
descarga solo. Si no se puede cargar, im1 funciona con los WAV de `sonidos/` (`SonidosWav.qml`), sin
instrumentos ni tutorial, y el menú dice por qué.

## Los sensores cambian la tonalidad

- **Inclinación (acelerómetro):** con el celular acostado, pantalla arriba, la nota es justa.
  Al desnivelarlo sube de a poco, hasta 2 semitonos a los 45 grados.
- **Norte (brújula):** apuntando al norte está en DO. Cada 30 grados de desvío, hacia cualquiera de
  los dos lados, baja 1 semitono; apuntando al sur baja 6.

Se ajusta en `main.qml` con `maxInclinacion` y `gradosPorSemitono`. Con los WAV, los sensores
distorsionan el sonido en lugar de cambiar la tonalidad.

## Archivos WAV de reserva

Cada nota tiene 3 capas (limpia, `_dist` y `_mod`). Se generan con
`python3 herramientas/generar_sonidos.py` (necesita numpy).
