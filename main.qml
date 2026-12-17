import QtQuick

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
    // Con el plugin de FluidSynth los sensores cambian la tonalidad:
    //   Inclinación: celular acostado pantalla arriba = nota justa; cuanto más se
    //     desnivela, más sube, de a poco, hasta "maxInclinacion" semitonos.
    //   Norte: apuntando al norte = DO mayor; cada 30 grados de desvío baja
    //     toda la flauta 1 semitono, hasta 6 apuntando al sur.
    // Sin el plugin se usan los WAV, y los sensores mezclan capas (SonidosWav.qml).
    readonly property real maxInclinacion: 2
    readonly property real gradosPorSemitono: 30
    property bool efectosActivos: true
    property real inclinacion: 0     // 0 a 90 grados (o más si está boca abajo)
    property real desvioNorte: 0     // 0 a 180 grados
    property bool hayAcel: false
    property bool hayBrujula: false
    property bool faltaModulo: false
    property var acel: null
    property var brujula: null

    property real subida: efectosActivos && hayAcel && !cancion
                          ? Math.min(1, Math.max(0, (inclinacion - 5) / 40)) * maxInclinacion : 0
    property int pasosNorte: 0       // semitonos según el norte, 0 a 6
    property int bajada: efectosActivos && hayBrujula && !cancion ? pasosNorte : 0
    property real tono: subida - bajada
    onTonoChanged: if (sinte) sinte.afinar(canal, tono)

    // Cambia de semitono recién al pasar bien la mitad, así la brújula no lo hace temblar
    onDesvioNorteChanged: {
        let t = desvioNorte / gradosPorSemitono
        if (Math.abs(t - pasosNorte) > 0.62) pasosNorte = Math.round(t)
    }

    // ---------- Sintetizador (plugin de FluidSynth) ----------
    readonly property string nombrePlugin: "runik-fluidsynth-plugin"
    readonly property int canal: 16      // canales 16 a 31: para tocar en vivo
    readonly property var notasMidi: [72, 74, 76, 77, 79, 81, 83, 84]   // DO5 a DO6
    readonly property var instrumentos: [
        { nombre: "FLAUTA", programa: 73 }, { nombre: "DULCE", programa: 74 },
        { nombre: "ZAMPOÑA", programa: 75 }, { nombre: "JAPONESA", programa: 77 },
        { nombre: "SILBIDO", programa: 78 }, { nombre: "OCARINA", programa: 79 }]
    property int instrumento: 0
    property var sinte: null
    property string avisoPlugin: ""

    onInstrumentoChanged: if (sinte) { callarTodo(); sinte.programa(canal, instrumentos[instrumento].programa) }

    Component.onCompleted: {
        crearSensores()
        iniciarPlugin()
    }

    // Si el plugin no está o no carga, se descarga; mientras tanto (o si falla)
    // se puede tocar igual con los WAV.
    function iniciarPlugin() {
        if (typeof plugins === 'undefined') {
            avisoPlugin = "Sonido básico: falta la APK nueva de Runik"
            return
        }
        if (plugins.cargar(nombrePlugin)) {
            crearSinte()
            return
        }
        avisoPlugin = "Descargando el sintetizador..."
        plugins.progreso.connect(function (nombre, recibido, total) {
            if (nombre === app.nombrePlugin)
                app.avisoPlugin = "Descargando el sintetizador: " + (recibido / 1048576).toFixed(1) + " MB"
        })
        plugins.instalado.connect(function (nombre, ok, error) {
            if (nombre !== app.nombrePlugin || app.sinte) return
            if (ok) app.crearSinte()
            else app.avisoPlugin = "Sonido básico: " + error
        })
        plugins.instalar(nombrePlugin)
    }

    function crearSinte() {
        let s = null
        try {
            s = Qt.createQmlObject('import runik.FluidSynth; FluidSynth { }', app, 'sinte')
        } catch (e) {
            avisoPlugin = "Sonido básico: " + e
            return
        }
        s.soundFont = plugins.carpeta(nombrePlugin) + "/soundfonts/TimGM6mb.sf2"
        if (!s.listo) {
            avisoPlugin = "Sonido básico: " + s.error
            s.destroy()
            return
        }
        s.volumen = 0.8
        s.programa(canal, instrumentos[instrumento].programa)
        s.afinar(canal, tono)
        callarTodo()     // lo que estuviera sonando con los WAV
        sinte = s
        avisoPlugin = ""
    }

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
        if (avisoPlugin !== "") return avisoPlugin
        if (!sinte && wav.item && wav.item.error) return "ERROR AL CARGAR LOS SONIDOS"
        if (faltaModulo) return "SIN SENSORES (actualizar Runik)"
        if (!efectosActivos) return "EFECTOS APAGADOS"
        let t = []
        t.push(hayAcel ? "INCL " + Math.round(inclinacion) + "°" + (sinte ? " (+" + subida.toFixed(1) + ")" : "") : "INCL --")
        t.push(hayBrujula ? "NORTE " + Math.round(desvioNorte) + "°" + (sinte ? " (-" + bajada + ")" : "") : "NORTE --")
        return t.join("   ")
    }

    // ---------- Tutorial ----------
    // Marca en rojo la zona que hay que tocar. Solo suena esa: al tocarla pasa a la
    // siguiente. Las notas son números de zona, de 0 (DO) a 7 (DO'). Con
    // "siBemol" la zona SI suena medio tono más abajo, como pide esa canción.
    // En el tutorial los sensores no cambian la tonalidad.
    readonly property var canciones: [
        { nombre: "FELIZ CUMPLEAÑOS", siBemol: true,        // en FA mayor
          notas: [0,0,1,0,3,2,  0,0,1,0,4,3,  0,0,7,5,3,2,1,  6,6,5,3,4,3] },
        { nombre: "JINGLE BELLS", siBemol: false,           // el estribillo, en DO mayor
          notas: [2,2,2, 2,2,2, 2,4,0,1,2,  3,3,3,3,3,2,2,2,2,1,1,2,1,4,
                  2,2,2, 2,2,2, 2,4,0,1,2,  3,3,3,3,3,2,2,2,2,4,4,3,1,0] }]
    property bool eligiendo: false      // se ve la lista de canciones
    property var cancion: null          // la que se está aprendiendo
    property int paso: 0
    property bool completa: cancion !== null && paso >= cancion.notas.length
    property int esperada: cancion && !completa ? cancion.notas[paso] : -1

    function empezarCancion(c) {
        callarTodo()
        modoFlauta = false
        paso = 0
        cancion = c
        eligiendo = false
    }
    function salirTutorial() {
        callarTodo()
        cancion = null
        paso = 0
        eligiendo = false
    }
    function esSiBemol(i) { return i === 6 && cancion !== null && cancion.siBemol }
    function nombreNota(i) { return esSiBemol(i) ? "SIb" : nombres[i] }
    function notaMidi(i) { return notasMidi[i] - (esSiBemol(i) ? 1 : 0) }
    function textoTutorial() {
        if (completa) return "¡MUY BIEN!"
        let sigue = cancion.notas.slice(paso + 1, paso + 4).map(nombreNota).join(" ")
        return "NOTA " + (paso + 1) + " DE " + cancion.notas.length + (sigue ? "   SIGUE: " + sigue : "")
    }

    // ---------- Sonidos ----------
    // Sonido de reserva con archivos WAV: solo se carga si no está el plugin
    Loader {
        id: wav
        active: app.sinte === null
        source: "SonidosWav.qml"
        onLoaded: item.instrumento = app
    }

    function sonar(i) {
        if (sinte) sinte.tocar(canal, notaMidi(i), 105)
        else if (wav.item) wav.item.sonar(i)
        marcarSonando(i, true)
    }

    function callar(i) {
        if (sinte) sinte.soltar(canal, notaMidi(i))
        else if (wav.item) wav.item.callar(i)
        marcarSonando(i, false)
    }

    function marcarSonando(i, v) {
        let a = sonando.slice()
        a[i] = v
        sonando = a
    }

    function callarTodo() {
        for (let i = 0; i < 8; i++) callar(i)
        if (sinte) sinte.callar()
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

        if (cancion) {
            for (let i = 0; i < 8; i++) {
                if (nuevas[i] && !tapadas[i] && i === esperada) {
                    sonar(i)
                    paso++
                } else if (!nuevas[i] && sonando[i]) callar(i)
            }
        } else if (!modoFlauta) {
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
        for (let i = 0; i < 8; i++) if (sonando[i]) t.push(nombreNota(i))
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
        // Vertical: textos arriba y botones abajo. Apaisado: todo en una línea
        property real altoBoton: app.fs * 1.6
        height: app.apaisado ? app.fs * 2.0 : app.cancion ? app.fs * 4.8 : app.fs * 6.6
        color: 'black'

        Column {
            anchors.left: parent.left
            anchors.leftMargin: app.fs * 0.5
            y: app.apaisado ? (barra.height - height) / 2 : app.fs * 0.2
            width: parent.width - app.fs - (app.apaisado ? botones.width + app.fs * 0.5 : 0)
            Text {
                width: parent.width
                text: app.cancion ? app.cancion.nombre : app.textoNotas()
                color: 'white'
                font.pixelSize: app.fs * 0.95
                font.bold: true
                elide: Text.ElideRight
                Accessible.role: Accessible.StaticText
                Accessible.name: (app.cancion ? "Tutorial: " : "Sonando: ") + text
            }
            Text {
                width: parent.width
                text: app.cancion ? app.textoTutorial() : app.textoSensores()
                color: 'white'
                font.pixelSize: app.fs * 0.6
                font.bold: true
                wrapMode: Text.WordWrap
                maximumLineCount: app.apaisado ? 1 : 2
                elide: Text.ElideRight
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
        }

        Grid {
            id: botones
            columns: app.apaisado ? 4 : 2
            horizontalItemAlignment: Grid.AlignRight
            anchors.right: parent.right
            anchors.rightMargin: app.fs * 0.5
            y: app.apaisado ? (barra.height - height) / 2 : barra.height - height - app.fs * 0.25
            spacing: app.fs * 0.4
            Boton {
                visible: app.sinte !== null && !app.cancion
                fs: app.fs
                alto: barra.altoBoton
                texto: app.instrumentos[app.instrumento].nombre
                onTocado: app.instrumento = (app.instrumento + 1) % app.instrumentos.length
            }
            Boton {
                fs: app.fs
                alto: barra.altoBoton
                visible: !app.cancion
                texto: app.efectosActivos ? "FX SÍ" : "FX NO"
                onTocado: app.efectosActivos = !app.efectosActivos
            }
            Boton {
                fs: app.fs
                alto: barra.altoBoton
                visible: !app.cancion
                texto: app.modoFlauta ? "AGUJEROS" : "TECLADO"
                onTocado: {
                    app.callarTodo()
                    app.modoFlauta = !app.modoFlauta
                }
            }
            Boton {
                visible: app.sinte !== null && !app.cancion
                fs: app.fs
                alto: barra.altoBoton
                texto: "TUTORIAL"
                onTocado: { app.callarTodo(); app.eligiendo = true }
            }
            Boton {
                visible: app.cancion !== null
                fs: app.fs
                alto: barra.altoBoton
                texto: "DE NUEVO"
                onTocado: app.empezarCancion(app.cancion)
            }
            Boton {
                visible: app.cancion !== null
                fs: app.fs
                alto: barra.altoBoton
                texto: "SALIR"
                onTocado: app.salirTutorial()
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
                                property bool pedida: app.esperada === parent.zona
                                color: activa ? 'white' : pedida ? '#d00000' : 'black'
                                border.color: 'white'
                                border.width: Math.max(2, app.fs * 0.1)

                                Text {
                                    anchors.centerIn: parent
                                    text: app.modoFlauta ? String(parent.parent.zona + 1) : app.nombreNota(parent.parent.zona)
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
            enabled: !cartel.visible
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

    // ---------- Lista de canciones y final del tutorial ----------
    Rectangle {
        id: cartel
        // El final espera a que se suelte la última nota
        property bool fin: app.completa && app.sonando.indexOf(true) < 0 && app.tapadas.indexOf(true) < 0
        anchors.fill: parent
        visible: app.eligiendo || fin
        color: 'black'
        MouseArea { anchors.fill: parent }   // que no se toque lo de atrás

        Column {
            anchors.centerIn: parent
            width: parent.width - app.fs * 2
            spacing: app.fs * 0.7
            Text {
                width: parent.width
                text: cartel.fin && !app.eligiendo ? "¡MUY BIEN!" : "¿QUÉ CANCIÓN?"
                color: 'white'
                font.pixelSize: app.fs * 1.3
                font.bold: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Boton {
                visible: cartel.fin && !app.eligiendo
                anchors.horizontalCenter: parent.horizontalCenter
                fs: app.fs * 1.3
                alto: app.fs * 2.4
                texto: "DE NUEVO"
                onTocado: app.empezarCancion(app.cancion)
            }
            Repeater {
                model: app.canciones
                Boton {
                    required property var modelData
                    visible: !app.cancion || modelData.nombre !== app.cancion.nombre
                    anchors.horizontalCenter: parent.horizontalCenter
                    fs: app.fs * 1.3
                    alto: app.fs * 2.4
                    texto: modelData.nombre
                    onTocado: app.empezarCancion(modelData)
                }
            }
            Boton {
                anchors.horizontalCenter: parent.horizontalCenter
                fs: app.fs * 1.3
                alto: app.fs * 2.4
                texto: "SALIR"
                onTocado: app.salirTutorial()
            }
        }
    }

    onApaisadoChanged: callarTodo()
    onActiveChanged: if (!active) callarTodo()
}
