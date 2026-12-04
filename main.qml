import QtQuick
import QtQuick.Controls
import QtMultimedia

// IM1 - Instrumento musical tipo flauta para Runik.
// 8 zonas táctiles: se sostiene el celular con los pulgares por detrás
// y se toca con 4 dedos de cada mano sobre la pantalla.
// Pantalla dividida en 2: mitad izquierda = notas graves (mano izquierda),
// mitad derecha = notas agudas (mano derecha). 4 zonas por mitad, de arriba abajo.
Window {
    id: app
    width: Qt.platform.os === 'android' ? 640 : 1000
    height: Qt.platform.os === 'android' ? 480 : 600
    visibility: Qt.platform.os === 'android' ? Window.FullScreen : Window.Windowed
    title: "IM1 Flauta"
    color: 'black'

    property bool apaisado: width > height
    property int fs: Math.min(width, height) * 0.07

    // false = modo teclado (cada zona una nota, se pueden tocar varias juntas)
    // true  = modo flauta (la cantidad de zonas tapadas seguidas desde la 1 elige la nota)
    property bool modoFlauta: false

    readonly property var nombres: ["DO", "RE", "MI", "FA", "SOL", "LA", "SI", "DO'"]
    readonly property var archivos: ["do", "re", "mi", "fa", "sol", "la", "si", "do_agudo"]

    property var tapadas: [false, false, false, false, false, false, false, false]
    property var sonando: [false, false, false, false, false, false, false, false]
    property int notaFlauta: -1

    // ---------- Efectos por sensores ----------
    // Inclinación (acelerómetro): celular acostado pantalla arriba = limpio;
    // cuanto más se desnivela, más se mezcla la capa distorsionada.
    // Brújula: apuntando al norte = limpio; cuanto más se aleja del norte,
    // más se mezcla la capa ondulante.
    property bool efectosActivos: true
    property real inclinacion: 0     // 0 a 90 grados (o más si está boca abajo)
    property real desvioNorte: 0     // 0 a 180 grados
    property bool hayAcel: false
    property bool hayBrujula: false
    property bool faltaModulo: false
    property var acel: null
    property var brujula: null

    // Cantidad de cada efecto, de 0 a 1 (con una zona muerta para que
    // quieto y al norte suene limpio)
    property real cantDist: efectosActivos && hayAcel ? Math.min(1, Math.max(0, (inclinacion - 5) / 40)) : 0
    property real cantMod: efectosActivos && hayBrujula ? Math.min(1, Math.max(0, (desvioNorte - 10) / 110)) : 0
    property real wLimpio: (1 - cantDist) * (1 - cantMod)
    property real wDist: cantDist * (1 - 0.5 * cantMod)
    property real wMod: cantMod * (1 - 0.5 * cantDist)

    Component.onCompleted: crearSensores()

    // Los sensores se crean en tiempo de ejecución: si Runik todavía no trae
    // Qt Sensors, la app igual funciona (sin efectos) y lo avisa arriba.
    function crearSensores() {
        try {
            acel = Qt.createQmlObject(
                'import QtSensors; Accelerometer { dataRate: 30; active: true }', app, 'acel')
            acel.readingChanged.connect(function () {
                let r = app.acel.reading
                if (!r) return
                let g = Math.sqrt(r.x * r.x + r.y * r.y + r.z * r.z)
                if (g < 0.5) return
                let ang = Math.acos(Math.max(-1, Math.min(1, r.z / g))) * 180 / Math.PI
                app.inclinacion = app.inclinacion * 0.7 + ang * 0.3
                app.hayAcel = true
            })
        } catch (e) {
            acel = null
            faltaModulo = true
        }
        try {
            brujula = Qt.createQmlObject(
                'import QtSensors; Compass { dataRate: 20; active: true }', app, 'brujula')
            brujula.readingChanged.connect(function () {
                let r = app.brujula.reading
                if (!r) return
                let az = ((r.azimuth % 360) + 360) % 360
                let d = az > 180 ? 360 - az : az
                app.desvioNorte = app.desvioNorte * 0.7 + d * 0.3
                app.hayBrujula = true
            })
        } catch (e) {
            brujula = null
            faltaModulo = true
        }
    }

    function textoSensores() {
        let s0 = sonidos.objectAt(0)
        if (s0 && s0.limpio.status === SoundEffect.Error) return "ERROR AL CARGAR LOS SONIDOS"
        if (faltaModulo) return "SIN SENSORES (actualizar Runik)"
        if (!efectosActivos) return "EFECTOS APAGADOS"
        let t = []
        t.push(hayAcel ? "INCL " + Math.round(inclinacion) + "°" : "INCL --")
        t.push(hayBrujula ? "NORTE " + Math.round(desvioNorte) + "°" : "NORTE --")
        return t.join("   ")
    }

    // ---------- Sonidos ----------
    // Cada nota tiene 3 capas que suenan juntas; los sensores cambian el
    // volumen de cada capa.
    function ruta(i, sufijo) {
        return Qt.resolvedUrl("sonidos/" + archivos[i] + sufijo + ".wav")
    }

    Instantiator {
        id: sonidos
        model: 8
        delegate: QtObject {
            id: nota
            // envolvente: queda en 1; al soltar baja a 0 y vuelve a 1 al parar
            // (igual que la primera versión, que sonaba bien)
            property real nivel: 1.0

            property SoundEffect limpio: SoundEffect {
                source: app.ruta(index, "")
                loops: SoundEffect.Infinite
                volume: nota.nivel * app.wLimpio
            }
            property SoundEffect dist: SoundEffect {
                source: app.ruta(index, "_dist")
                loops: SoundEffect.Infinite
                volume: nota.nivel * app.wDist
            }
            property SoundEffect modulada: SoundEffect {
                source: app.ruta(index, "_mod")
                loops: SoundEffect.Infinite
                volume: nota.nivel * app.wMod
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
                if (app.hayAcel && !dist.playing) dist.play()
                if (app.hayBrujula && !modulada.playing) modulada.play()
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

    function sonar(i) {
        let s = sonidos.objectAt(i)
        if (!s) return
        s.arrancar()
        marcarSonando(i, true)
    }

    function callar(i) {
        let s = sonidos.objectAt(i)
        if (!s) return
        if (s.sonando()) s.apagar.start()
        marcarSonando(i, false)
    }

    function marcarSonando(i, v) {
        let a = sonando.slice()
        a[i] = v
        sonando = a
    }

    function callarTodo() {
        for (let i = 0; i < 8; i++) callar(i)
        notaFlauta = -1
        tapadas = [false, false, false, false, false, false, false, false]
    }

    // ---------- Lógica de toques ----------
    function zonaEn(x, y) {
        let col = x < zonas.width / 2 ? 0 : 1
        let fila = Math.max(0, Math.min(3, Math.floor(y / (zonas.height / 4))))
        return col * 4 + fila
    }

    function recalcular() {
        let nuevas = [false, false, false, false, false, false, false, false]
        let pts = toque.touchPoints
        for (let k = 0; k < pts.length; k++) {
            let p = pts[k]
            if (p.pressed) nuevas[zonaEn(p.x, p.y)] = true
        }

        if (!modoFlauta) {
            for (let i = 0; i < 8; i++) {
                if (nuevas[i] && !tapadas[i]) sonar(i)
                else if (!nuevas[i] && tapadas[i]) callar(i)
            }
        } else {
            let alguna = nuevas.indexOf(true) >= 0
            let nota = -1
            if (alguna) {
                let n = 0
                while (n < 8 && nuevas[n]) n++
                // 8 tapadas = DO, 7 = RE ... 2 = SI, 1 o 0 = DO agudo
                nota = n <= 1 ? 7 : 8 - n
            }
            if (nota !== notaFlauta) {
                if (notaFlauta >= 0) callar(notaFlauta)
                if (nota >= 0) sonar(nota)
                notaFlauta = nota
            }
        }
        tapadas = nuevas
    }

    function textoNotas() {
        let t = []
        for (let i = 0; i < 8; i++) if (sonando[i]) t.push(nombres[i])
        return t.length ? t.join(" ") : "—"
    }

    // ---------- Barra superior ----------
    component Boton: Rectangle {
        id: boton
        property alias texto: txt.text
        property real fs: 20
        property real alto: 40
        signal tocado()
        width: txt.contentWidth + boton.fs * 1.0
        height: boton.alto
        radius: boton.fs * 0.3
        color: 'black'
        border.color: 'white'
        border.width: Math.max(2, boton.fs * 0.1)
        Text {
            id: txt
            anchors.centerIn: parent
            color: 'white'
            font.pixelSize: boton.fs * 0.8
            font.bold: true
        }
        MouseArea {
            anchors.fill: parent
            onClicked: boton.tocado()
        }
        Accessible.role: Accessible.Button
        Accessible.name: txt.text
        Accessible.onPressAction: boton.tocado()
    }

    Rectangle {
        id: barra
        width: parent.width
        height: app.fs * 2.0
        color: 'black'

        Column {
            anchors.left: parent.left
            anchors.leftMargin: app.fs * 0.5
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - botones.width - app.fs * 1.5
            Text {
                width: parent.width
                text: app.textoNotas()
                color: 'white'
                font.pixelSize: app.fs * 0.95
                font.bold: true
                elide: Text.ElideRight
                Accessible.role: Accessible.StaticText
                Accessible.name: "Sonando: " + text
            }
            Text {
                width: parent.width
                text: app.textoSensores()
                color: 'white'
                font.pixelSize: app.fs * 0.6
                font.bold: true
                elide: Text.ElideRight
            }
        }

        Row {
            id: botones
            anchors.right: parent.right
            anchors.rightMargin: app.fs * 0.5
            anchors.verticalCenter: parent.verticalCenter
            spacing: app.fs * 0.4
            Boton {
                fs: app.fs
                alto: barra.height * 0.8
                texto: app.efectosActivos ? "FX SÍ" : "FX NO"
                onTocado: app.efectosActivos = !app.efectosActivos
            }
            Boton {
                fs: app.fs
                alto: barra.height * 0.8
                texto: app.modoFlauta ? "FLAUTA" : "TECLADO"
                onTocado: {
                    app.callarTodo()
                    app.modoFlauta = !app.modoFlauta
                }
            }
        }
    }

    // ---------- Las 8 zonas ----------
    Item {
        id: zonas
        anchors.top: barra.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right

        Row {
            anchors.fill: parent
            Repeater {
                model: 2   // 0 = mitad izquierda (graves), 1 = mitad derecha (agudas)
                Column {
                    id: mitad
                    property int col: index
                    width: zonas.width / 2
                    height: zonas.height
                    Repeater {
                        model: 4
                        Item {
                            property int zona: mitad.col * 4 + index
                            width: mitad.width
                            height: mitad.height / 4

                            Rectangle {
                                id: rect
                                anchors.fill: parent
                                anchors.margins: Math.max(3, app.fs * 0.12)
                                // separación más ancha en el medio de la pantalla
                                anchors.leftMargin: mitad.col === 1 ? app.fs * 0.4 : Math.max(3, app.fs * 0.12)
                                anchors.rightMargin: mitad.col === 0 ? app.fs * 0.4 : Math.max(3, app.fs * 0.12)
                                radius: app.fs * 0.3
                                property bool activa: app.tapadas[parent.zona]
                                color: activa ? 'white' : 'black'
                                border.color: 'white'
                                border.width: Math.max(2, app.fs * 0.1)

                                Text {
                                    anchors.centerIn: parent
                                    text: app.modoFlauta ? String(parent.parent.zona + 1) : app.nombres[parent.parent.zona]
                                    color: rect.activa ? 'black' : 'white'
                                    font.pixelSize: app.fs * 1.5
                                    font.bold: true
                                }
                            }
                        }
                    }
                }
            }
        }

        MultiPointTouchArea {
            id: toque
            anchors.fill: parent
            minimumTouchPoints: 1
            maximumTouchPoints: 10
            touchPoints: [
                TouchPoint { }, TouchPoint { }, TouchPoint { }, TouchPoint { }, TouchPoint { },
                TouchPoint { }, TouchPoint { }, TouchPoint { }, TouchPoint { }, TouchPoint { }
            ]
            onPressed: app.recalcular()
            onUpdated: app.recalcular()
            onReleased: app.recalcular()
            onCanceled: app.callarTodo()
        }
    }

    onApaisadoChanged: callarTodo()
    onActiveChanged: if (!active) callarTodo()
}
