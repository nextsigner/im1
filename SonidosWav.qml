import QtQuick
import QtMultimedia

// Sonido de reserva de IM1, con los WAV de sonidos/: se usa cuando el plugin de
// FluidSynth no está disponible (Runik viejo, sin internet la primera vez...).
// Cada nota tiene 3 capas que suenan juntas; los sensores cambian el volumen
// de cada una: inclinación = capa distorsionada, desvío del norte = ondulante.
Item {
    id: raiz
    property var instrumento: null    // la ventana de main.qml

    readonly property var archivos: [
        "do_grave", "re_grave", "mi_grave", "fa_grave", "sol_grave", "la_grave", "si_grave",
        "do", "re", "mi", "fa", "sol", "la", "si", "do_agudo", "re_agudo"]
    readonly property bool hayAcel: instrumento ? instrumento.hayAcel : false
    readonly property bool hayBrujula: instrumento ? instrumento.hayBrujula : false
    readonly property bool fx: instrumento ? instrumento.efectosActivos : false
    readonly property bool error: sonidos.count > 0 && sonidos.objectAt(0).limpio.status === SoundEffect.Error

    // Cantidad de cada efecto, de 0 a 1 (con una zona muerta para que
    // quieto y al norte suene limpio)
    property real cantDist: fx && hayAcel ? Math.min(1, Math.max(0, (instrumento.inclinacion - 5) / 40)) : 0
    property real cantMod: fx && hayBrujula ? Math.min(1, Math.max(0, (instrumento.desvioNorte - 10) / 110)) : 0
    property real wLimpio: (1 - cantDist) * (1 - cantMod)
    property real wDist: cantDist * (1 - 0.5 * cantMod)
    property real wMod: cantMod * (1 - 0.5 * cantDist)

    function sonar(i) {
        let s = sonidos.objectAt(i)
        if (s) s.arrancar()
    }
    function callar(i) {
        let s = sonidos.objectAt(i)
        if (s && s.sonando()) s.apagar.start()
    }
    function ruta(i, sufijo) {
        return Qt.resolvedUrl("sonidos/" + archivos[i] + sufijo + ".wav")
    }

    Instantiator {
        id: sonidos
        model: 16
        delegate: QtObject {
            id: nota
            // envolvente: queda en 1; al soltar baja a 0 y vuelve a 1 al parar
            // (igual que la primera versión, que sonaba bien)
            property real nivel: 1.0

            property SoundEffect limpio: SoundEffect {
                source: raiz.ruta(index, "")
                loops: SoundEffect.Infinite
                volume: nota.nivel * raiz.wLimpio
            }
            property SoundEffect dist: SoundEffect {
                source: raiz.ruta(index, "_dist")
                loops: SoundEffect.Infinite
                volume: nota.nivel * raiz.wDist
            }
            property SoundEffect modulada: SoundEffect {
                source: raiz.ruta(index, "_mod")
                loops: SoundEffect.Infinite
                volume: nota.nivel * raiz.wMod
            }
            // Bajada corta de volumen al soltar, para que no haga "click"
            property NumberAnimation apagar: NumberAnimation {
                target: nota
                property: "nivel"
                to: 0.0
                duration: 70
                onFinished: nota.parar()
            }

            function arrancar() {
                apagar.stop()
                nivel = 1.0
                if (!limpio.playing) limpio.play()
                // Las capas de efecto solo arrancan si hay sensores funcionando
                if (raiz.hayAcel && !dist.playing) dist.play()
                if (raiz.hayBrujula && !modulada.playing) modulada.play()
            }
            function parar() {
                limpio.stop()
                dist.stop()
                modulada.stop()
                nivel = 1.0
            }
            function sonando() {
                return limpio.playing || dist.playing || modulada.playing
            }
        }
    }
}
