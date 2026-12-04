# IM1 - Instrumento musical para Runik

Flauta en pantalla con 8 zonas táctiles. Se sostiene el celular con los
pulgares por detrás, pantalla hacia arriba, y se toca con 4 dedos de cada mano.

La pantalla está dividida en 2 mitades (en Android, a pantalla completa):

- **Mitad izquierda (mano izquierda), graves:** DO RE MI FA, de arriba abajo.
- **Mitad derecha (mano derecha), agudas:** SOL LA SI DO', de arriba abajo.

## Modos

- **MODO TECLADO** (al abrir): cada zona es una nota, DO RE MI FA SOL LA SI DO'.
  Suena mientras el dedo está apoyado y se pueden tocar varias juntas.
- **MODO FLAUTA:** como tapar agujeros. Se cuentan las zonas tapadas seguidas
  desde la 1 (1 a 4 a la izquierda, 5 a 8 a la derecha): las 8 = DO, 7 = RE, 6 = MI, 5 = FA, 4 = SOL, 3 = LA, 2 = SI,
  1 = DO agudo. Suena una sola nota a la vez.

El botón de arriba a la derecha cambia de modo.

## Sonidos

Los WAV de `sonidos/` se generan con `python3 herramientas/generar_sonidos.py`
(necesita numpy). Ahí se pueden cambiar las notas o el timbre.
