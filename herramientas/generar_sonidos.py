#!/usr/bin/env python3
# Genera los WAV que usa main.qml (carpeta sonidos/). Por cada nota hay 3 capas:
#   <nota>.wav       flauta limpia
#   <nota>_dist.wav  saturada/distorsionada (se mezcla según la inclinación)
#   <nota>_mod.wav   ondulante, desafinada y con sub-octava (según la brújula)
# Cada archivo es un bucle continuo: tiene un número entero de ciclos de la
# nota y del trémolo, así se puede repetir sin cortes con SoundEffect.Infinite.
# Uso: python3 herramientas/generar_sonidos.py
import os
import wave
import numpy as np

SR = 44100
DURACION = 1.0          # segundos aproximados de cada bucle
TREMOLO_HZ = 5.0        # "vibrato" suave de volumen
VOLUMEN = 0.55

NOTAS = [
    ("do",       523.25),
    ("re",       587.33),
    ("mi",       659.25),
    ("fa",       698.46),
    ("sol",      783.99),
    ("la",       880.00),
    ("si",       987.77),
    ("do_agudo", 1046.50),
    # Las demás de las 16 teclas (al final, para no cambiar las de arriba)
    ("do_grave", 261.63),
    ("re_grave", 293.66),
    ("mi_grave", 329.63),
    ("fa_grave", 349.23),
    ("sol_grave", 392.00),
    ("la_grave", 440.00),
    ("si_grave", 493.88),
    ("re_agudo", 1174.66),
]

# Armónicos de una flauta: fundamental fuerte, pocos armónicos.
ARMONICOS = [1.0, 0.45, 0.18, 0.08, 0.04]

carpeta = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sonidos")
os.makedirs(carpeta, exist_ok=True)
rng = np.random.default_rng(7)

for nombre, f in NOTAS:
    ciclos = round(f * DURACION)
    n = round(ciclos * SR / f)          # muestras del bucle
    f_real = ciclos * SR / n            # frecuencia ajustada para cerrar justo
    t = np.arange(n) / SR
    largo = n / SR

    onda = np.zeros(n)
    for k, a in enumerate(ARMONICOS, start=1):
        onda += a * np.sin(2 * np.pi * k * f_real * t)

    # Trémolo con número entero de ciclos dentro del bucle
    trem_ciclos = max(1, round(TREMOLO_HZ * largo))
    onda *= 1.0 + 0.08 * np.sin(2 * np.pi * trem_ciclos * t / largo)

    # Soplido: ruido filtrado, circular para que el bucle no tenga salto
    ruido = rng.standard_normal(n)
    espectro = np.fft.rfft(ruido)
    frec = np.fft.rfftfreq(n, 1 / SR)
    espectro *= np.exp(-((frec - f_real * 2) / (f_real * 1.5)) ** 2)
    ruido = np.fft.irfft(espectro, n)
    ruido /= np.max(np.abs(ruido)) + 1e-9
    onda += 0.06 * ruido

    def guardar(sufijo, senal):
        senal = senal / (np.max(np.abs(senal)) + 1e-9) * VOLUMEN
        datos = (senal * 32767).astype("<i2").tobytes()
        ruta = os.path.join(carpeta, nombre + sufijo + ".wav")
        with wave.open(ruta, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(datos)
        print(ruta, f"{f_real:.2f} Hz", n, "muestras")

    limpia = onda / np.max(np.abs(onda))
    guardar("", limpia)

    # Distorsión: ganancia fuerte + recorte asimétrico (tipo pedal overdrive)
    d = np.tanh(6.0 * limpia + 0.3) - np.tanh(0.3)
    d = np.clip(d * 1.3, -0.85, 0.95)
    guardar("_dist", d)

    # Modulada: dos voces desafinadas que "baten" + sub-octava + trémolo rápido.
    # Todas las frecuencias tienen un número entero de ciclos en el bucle.
    f_desaf = (ciclos + 4) / largo           # 4 batidos por segundo aprox.
    f_sub = (ciclos // 2) / largo            # una octava abajo
    m = (np.sin(2 * np.pi * f_real * t) + 0.8 * np.sin(2 * np.pi * f_desaf * t)
         + 0.6 * np.sin(2 * np.pi * f_sub * t) + 0.25 * np.sin(2 * np.pi * 3 * f_desaf * t))
    trem_rapido = max(1, round(11 * largo))
    m *= 0.6 + 0.4 * np.sin(2 * np.pi * trem_rapido * t / largo)
    guardar("_mod", m)
