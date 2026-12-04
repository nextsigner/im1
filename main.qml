import QtQuick
import QtQuick.Controls
import QtMultimedia

// IM1 - Instrumento musical tipo flauta para Runik.
// 8 zonas táctiles: se sostiene el celular con los pulgares por detrás
// y se toca con 4 dedos de cada mano sobre la pantalla.
// Apaisado: 8 columnas (izquierda = mano izquierda).
// Vertical: 8 filas (arriba = mano izquierda).
Window {
    id: app
    width: Qt.platform.os === 'android' ? 640 : 1000
    height: Qt.platform.os === 'android' ? 480 : 600
    visible: true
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

    // ---------- Sonidos ----------
    Instantiator {
        id: sonidos
        model: 8
        delegate: QtObject {
            property SoundEffect efecto: SoundEffect {
                source: Qt.resolvedUrl("sonidos/" + app.archivos[index] + ".wav")
                loops: SoundEffect.Infinite
                volume: 1.0
            }
            // Bajada corta de volumen al soltar, para que no haga "click"
            property NumberAnimation apagar: NumberAnimation {
                target: efecto
                property: "volume"
                to: 0.0
                duration: 70
                onFinished: {
                    efecto.stop()
                    efecto.volume = 1.0
                }
            }
        }
    }

    function sonar(i) {
        let s = sonidos.objectAt(i)
        if (!s) return
        s.apagar.stop()
        s.efecto.volume = 1.0
        if (!s.efecto.playing) s.efecto.play()
        marcarSonando(i, true)
    }

    function callar(i) {
        let s = sonidos.objectAt(i)
        if (!s) return
        if (s.efecto.playing) s.apagar.start()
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
        let z = apaisado ? Math.floor(x / (zonas.width / 8))
                         : Math.floor(y / (zonas.height / 8))
        return Math.max(0, Math.min(7, z))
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
    Rectangle {
        id: barra
        width: parent.width
        height: app.fs * 2.2
        color: 'black'

        Text {
            anchors.left: parent.left
            anchors.leftMargin: app.fs * 0.5
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - botonModo.width - app.fs * 1.5
            text: app.textoNotas()
            color: 'white'
            font.pixelSize: app.fs * 1.2
            font.bold: true
            elide: Text.ElideRight
            Accessible.role: Accessible.StaticText
            Accessible.name: "Sonando: " + text
        }

        Rectangle {
            id: botonModo
            anchors.right: parent.right
            anchors.rightMargin: app.fs * 0.5
            anchors.verticalCenter: parent.verticalCenter
            width: txtModo.contentWidth + app.fs * 1.2
            height: parent.height * 0.8
            radius: app.fs * 0.3
            color: 'black'
            border.color: 'white'
            border.width: Math.max(2, app.fs * 0.1)

            Text {
                id: txtModo
                anchors.centerIn: parent
                text: app.modoFlauta ? "MODO FLAUTA" : "MODO TECLADO"
                color: 'white'
                font.pixelSize: app.fs * 0.9
                font.bold: true
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    app.callarTodo()
                    app.modoFlauta = !app.modoFlauta
                }
            }
            Accessible.role: Accessible.Button
            Accessible.name: txtModo.text + ". Tocar para cambiar de modo"
            Accessible.onPressAction: { app.callarTodo(); app.modoFlauta = !app.modoFlauta }
        }
    }

    // ---------- Las 8 zonas ----------
    Item {
        id: zonas
        anchors.top: barra.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right

        Grid {
            anchors.fill: parent
            columns: app.apaisado ? 8 : 1
            rows: app.apaisado ? 1 : 8

            Repeater {
                model: 8
                Item {
                    width: app.apaisado ? zonas.width / 8 : zonas.width
                    height: app.apaisado ? zonas.height : zonas.height / 8

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: Math.max(3, app.fs * 0.12)
                        radius: app.fs * 0.3
                        property bool activa: app.tapadas[index]
                        color: activa ? 'white' : 'black'
                        border.color: 'white'
                        border.width: Math.max(2, app.fs * 0.1)

                        Column {
                            anchors.centerIn: parent
                            spacing: app.fs * 0.2
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: app.modoFlauta ? String(index + 1) : app.nombres[index]
                                color: parent.parent.activa ? 'black' : 'white'
                                font.pixelSize: app.fs * 1.3
                                font.bold: true
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: !app.modoFlauta
                                text: index < 4 ? "IZQ" : "DER"
                                color: parent.parent.activa ? 'black' : 'white'
                                font.pixelSize: app.fs * 0.6
                                font.bold: true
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
