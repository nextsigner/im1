import QtQuick
import "canciones.js" as Canciones
import "instrumentos.js" as Instrumentos

// IM1 - Instrumento musical para Runik.
// 16 teclas: 8 en la columna izquierda (graves) y 8 en la derecha (agudas), de
// arriba abajo. Se sostiene el celular con los pulgares por detrás, siempre vertical.
// Candado cerrado: solo las teclas. Candado abierto: menú y teclas para probar sonidos.
Window {
    id: app
    visible: true
    width: 480
    height: 960
    visibility: Qt.platform.os === 'android' ? Window.FullScreen : Window.Windowed
    title: "IM1"
    color: 'black'

    property int fs: pantalla.width * 0.065

    property bool candadoCerrado: false
    // false = modo teclado (cada tecla una nota, se pueden tocar varias juntas)
    // true  = modo agujeros (8 zonas; las tapadas seguidas desde la 1 eligen la nota)
    property bool modoAgujeros: false

    readonly property var nombres: ["DO", "RE", "MI", "FA", "SOL", "LA", "SI"]
    readonly property var notasMidi: [60, 62, 64, 65, 67, 69, 71, 72, 74, 76, 77, 79, 81, 83, 84, 86]
    readonly property int filas: modoAgujeros ? 4 : 8      // por columna
    readonly property int primeraAgujeros: 7               // el modo agujeros toca de DO' a DO''

    property var tapadas: lista(false)      // zonas con un dedo encima
    property var sonando: lista(false)      // notas que suenan
    property var alteradas: lista(0)        // semitonos de más o de menos con que suenan
    property int notaAgujeros: -1

    function lista(v) { return Array(16).fill(v) }

    // ---------- Siempre vertical ----------
    // Runik nuevo le pide a Android que no gire la pantalla. Con uno anterior, si el
    // sistema la gira, se gira el contenido al revés para que quede igual.
    readonly property bool fijaOrientacion: typeof dispositivo !== 'undefined'
                                            && typeof dispositivo.orientacion === 'function'
    onWidthChanged: callarTodo()
    onClosing: if (fijaOrientacion) dispositivo.orientacion("libre")

    // ---------- Sensores ----------
    // Con el plugin de FluidSynth los sensores cambian la tonalidad:
    //   Inclinación: celular acostado pantalla arriba = nota justa; cuanto más se
    //     desnivela, más sube, de a poco, hasta "maxInclinacion" semitonos.
    //   Norte: apuntando al norte = DO mayor; cada 30 grados de desvío baja
    //     todo 1 semitono, hasta 6 apuntando al sur.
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

    property real subida: efectosActivos && hayAcel && !enTutorial
                          ? Math.min(1, Math.max(0, (inclinacion - 5) / 40)) * maxInclinacion : 0
    property int pasosNorte: 0       // semitonos según el norte, 0 a 6
    property int bajada: efectosActivos && hayBrujula && !enTutorial ? pasosNorte : 0
    property real tono: subida - bajada
    onTonoChanged: if (sinte) sinte.afinar(canal, tono)

    // Cambia de semitono recién al pasar bien la mitad, así la brújula no lo hace temblar
    onDesvioNorteChanged: {
        let t = desvioNorte / gradosPorSemitono
        if (Math.abs(t - pasosNorte) > 0.62) pasosNorte = Math.round(t)
    }

    // Los sensores se crean en tiempo de ejecución: si Runik no trae Qt Sensors,
    // la app igual funciona (sin efectos) y lo avisa en el menú.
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

    // ---------- Sintetizador (plugin de FluidSynth) ----------
    readonly property string nombrePlugin: "runik-fluidsynth-plugin"
    readonly property int canal: 16      // canales 16 a 31: para tocar en vivo
    property var sinte: null
    property string avisoPlugin: ""
    property var instrumentos: []        // todos los del SoundFont: {banco, programa, nombre, texto}
    property int instrumento: -1

    function elegirInstrumento(i) {
        if (!sinte || instrumentos.length === 0) return
        callarTodo()
        instrumento = (i + instrumentos.length) % instrumentos.length
        let x = instrumentos[instrumento]
        sinte.programa(canal, x.programa, x.banco)
    }

    Component.onCompleted: {
        if (fijaOrientacion) dispositivo.orientacion("vertical")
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
        s.afinar(canal, tono)
        callarTodo()     // lo que estuviera sonando con los WAV
        sinte = s
        avisoPlugin = ""
        instrumentos = s.instrumentos().map(function (x) {
            return { banco: x.banco, programa: x.programa, texto: Instrumentos.nombre(x).toUpperCase() }
        }).sort(function (a, b) { return a.banco - b.banco || a.programa - b.programa })
        let flauta = instrumentos.findIndex(function (x) { return x.banco === 0 && x.programa === 73 })
        elegirInstrumento(Math.max(0, flauta))
    }

    // ---------- Tutorial ----------
    // Con el candado cerrado marca en rojo la tecla que hay que tocar. Solo suena
    // esa: al tocarla pasa a la siguiente. Al abrir el candado queda en pausa.
    // Los sensores no cambian la tonalidad. Las canciones están en canciones.js
    property var notas: []              // de la canción elegida (vacío = sin tutorial)
    property string cancion: ""
    property int paso: 0
    readonly property bool conCancion: notas.length > 0
    readonly property bool enTutorial: conCancion && candadoCerrado
    readonly property bool completa: conCancion && paso >= notas.length
    readonly property int esperada: enTutorial && !completa ? notas[paso].tecla : -1

    function empezarCancion(c) {
        callarTodo()
        modoAgujeros = false
        paso = 0
        cancion = c.nombre
        notas = Canciones.leer(c.notas)
        listaCanciones.visible = false
        candadoCerrado = true
    }
    function deNuevo() {
        callarTodo()
        paso = 0
        candadoCerrado = true
    }
    function salirTutorial() {
        callarTodo()
        notas = []
        cancion = ""
        paso = 0
        candadoCerrado = false
    }

    function nombreNota(i) {
        let alt = i === esperada ? notas[paso].alteracion : alteradas[i]
        return nombres[i % 7] + (alt > 0 ? "#" : alt < 0 ? "b" : "") + "'".repeat(Math.floor(i / 7))
    }

    // ---------- Sonidos ----------
    // Sonido de reserva con archivos WAV: solo se carga si no está el plugin
    Loader {
        id: wav
        active: app.sinte === null
        source: "SonidosWav.qml"
        onLoaded: item.instrumento = app
    }

    function conValor(a, i, v) {
        let b = a.slice()
        b[i] = v
        return b
    }
    function sonar(i, alteracion) {
        if (sinte) sinte.tocar(canal, notasMidi[i] + alteracion, 105)
        else if (wav.item) wav.item.sonar(i)
        alteradas = conValor(alteradas, i, alteracion)
        sonando = conValor(sonando, i, true)
    }
    function callar(i) {
        if (!sonando[i]) return
        if (sinte) sinte.soltar(canal, notasMidi[i] + alteradas[i])
        else if (wav.item) wav.item.callar(i)
        sonando = conValor(sonando, i, false)
        alteradas = conValor(alteradas, i, 0)
    }
    function callarTodo() {
        for (let i = 0; i < 16; i++) callar(i)
        if (sinte) sinte.callar()
        notaAgujeros = -1
        tapadas = lista(false)
        conLetra = lista(false)
    }

    // ---------- Teclado físico ----------
    // Dos filas de 8 letras: A a K son las graves y Q a I las agudas. Van por el número de
    // tecla de la pantalla y hacen lo mismo que tocarla con el dedo, también en el tutorial.
    readonly property string letras: "ASDFGHJKQWERTYUI"
    property var conLetra: lista(false)     // teclas apretadas en el teclado físico
    readonly property bool sePuedeTocar: !listaCanciones.visible && !listaInstrumentos.visible && !final.visible

    function teclaDe(e) {
        if (e.key < Qt.Key_A || e.key > Qt.Key_Z) return -1
        let i = letras.indexOf(String.fromCharCode(e.key))
        return i < filas * 2 ? i : -1
    }
    function apretar(e) {
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return
        let i = teclaDe(e)
        if (i < 0) return
        e.accepted = true
        if (e.isAutoRepeat || conLetra[i] || !sePuedeTocar) return
        conLetra = conValor(conLetra, i, true)
        recalcular()
    }
    function levantar(e) {
        let i = teclaDe(e)
        if (i < 0) return
        e.accepted = true
        if (e.isAutoRepeat || !conLetra[i]) return
        conLetra = conValor(conLetra, i, false)
        recalcular()
    }

    component Atajo: Shortcut {
        signal usado()
        onActivated: usado()
        onActivatedAmbiguously: usado()
    }
    Atajo { sequence: "Ctrl+Left"; onUsado: app.pasarInstrumento(-1) }
    Atajo { sequence: "Ctrl+Right"; onUsado: app.pasarInstrumento(1) }
    Atajo { sequence: "Ctrl+R"; autoRepeat: false; onUsado: app.reiniciarTutorial() }

    function pasarInstrumento(cuanto) {
        if (!sinte || instrumentos.length === 0) { avisar("SIN INSTRUMENTOS"); return }
        elegirInstrumento(instrumento + cuanto)
        if (listaInstrumentos.visible) vista.positionViewAtIndex(instrumento, ListView.Center)
        avisar(instrumentos[instrumento].texto)
    }
    function reiniciarTutorial() {
        if (!conCancion) { avisar("NO HAY TUTORIAL"); return }
        listaCanciones.visible = false
        listaInstrumentos.visible = false
        deNuevo()
        avisar("DESDE EL PRINCIPIO")
    }

    // Se ve un momento arriba, al lado del candado
    property string aviso: ""
    Timer { id: borrarAviso; interval: 3000; onTriggered: app.aviso = "" }
    function avisar(t) {
        aviso = t
        borrarAviso.restart()
    }

    // ---------- Lógica de toques ----------
    function zonaEn(x, y) {
        let col = x < teclas.width / 2 ? 0 : 1
        let fila = Math.max(0, Math.min(filas - 1, Math.floor(y / (teclas.height / filas))))
        return col * filas + fila
    }

    function recalcular() {
        let nuevas = lista(false)
        let pts = toque.touchPoints
        for (let k = 0; k < pts.length; k++) {
            let p = pts[k]
            if (p.pressed) nuevas[zonaEn(p.x, p.y)] = true
        }
        for (let i = 0; i < 16; i++) if (conLetra[i]) nuevas[i] = true

        if (enTutorial) {
            for (let i = 0; i < 16; i++) {
                if (nuevas[i] && !tapadas[i] && i === esperada) {
                    sonar(i, notas[paso].alteracion)
                    paso++
                } else if (!nuevas[i]) callar(i)
            }
        } else if (!modoAgujeros) {
            for (let i = 0; i < 16; i++) {
                if (nuevas[i] && !tapadas[i]) sonar(i, 0)
                else if (!nuevas[i]) callar(i)
            }
        } else {
            let nota = -1
            if (nuevas.indexOf(true) >= 0) {
                let n = 0
                while (n < 8 && nuevas[n]) n++
                // 8 tapadas = DO, 7 = RE ... 2 = SI, 1 o 0 = DO agudo
                nota = primeraAgujeros + (n <= 1 ? 7 : 8 - n)
            }
            if (nota !== notaAgujeros) {
                if (notaAgujeros >= 0) callar(notaAgujeros)
                if (nota >= 0) sonar(nota, 0)
                notaAgujeros = nota
            }
        }
        tapadas = nuevas
    }

    // ---------- Textos del menú ----------
    function textoNotas() {
        let t = []
        for (let i = 0; i < 16; i++) if (sonando[i]) t.push(nombreNota(i))
        return t.length ? t.join(" ") : "PROBAR SONIDOS"
    }
    function textoEstado() {
        if (avisoPlugin !== "") return avisoPlugin
        if (!sinte && wav.item && wav.item.error) return "ERROR AL CARGAR LOS SONIDOS"
        if (conCancion) return cancion + ": NOTA " + Math.min(paso + 1, notas.length) + " DE " + notas.length
                               + ". Cerrá el candado para seguir."
        if (faltaModulo) return "SIN SENSORES (actualizar Runik)"
        if (!efectosActivos) return "SENSORES APAGADOS"
        return (hayAcel ? "INCL " + Math.round(inclinacion) + "°" + (sinte ? " (+" + subida.toFixed(1) + ")" : "") : "INCL --")
             + "   " + (hayBrujula ? "NORTE " + Math.round(desvioNorte) + "°" + (sinte ? " (-" + bajada + ")" : "") : "NORTE --")
    }

    // ---------- Componentes ----------
    component Boton: Rectangle {
        id: boton
        property string texto: ""
        property real tam: app.fs
        signal tocado()
        height: app.fs * 2.1
        radius: app.fs * 0.3
        color: zonaBoton.pressed ? 'white' : 'black'
        border.color: 'white'
        border.width: Math.max(2, app.fs * 0.1)
        Text {
            anchors.fill: parent
            anchors.margins: app.fs * 0.3
            text: boton.texto
            color: zonaBoton.pressed ? 'black' : 'white'
            font.pixelSize: boton.tam
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: 10
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        MouseArea {
            id: zonaBoton
            anchors.fill: parent
            onClicked: boton.tocado()
        }
        Accessible.role: Accessible.Button
        Accessible.name: boton.texto
        Accessible.onPressAction: boton.tocado()
    }

    component Titulo: Text {
        width: parent ? parent.width : 0
        color: 'white'
        font.pixelSize: app.fs * 1.3
        font.bold: true
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        Accessible.role: Accessible.StaticText
        Accessible.name: text
    }

    Item {
        id: pantalla
        focus: true
        Keys.onPressed: (e) => app.apretar(e)
        Keys.onReleased: (e) => app.levantar(e)
        property bool girar: Qt.platform.os === 'android' && app.width > app.height
        anchors.centerIn: parent
        width: girar ? app.height : app.width
        height: girar ? app.width : app.height
        rotation: !girar ? 0 : Screen.orientation === Qt.InvertedLandscapeOrientation ? 90 : -90

        // ---------- Barra de arriba: con el candado cerrado, solo el candado ----------
        Item {
            id: barra
            width: parent.width
            height: app.fs * 2.6

            Text {
                visible: text !== ""
                anchors.left: parent.left
                anchors.leftMargin: app.fs * 0.4
                anchors.right: candado.left
                anchors.verticalCenter: parent.verticalCenter
                text: app.aviso !== "" ? app.aviso : app.candadoCerrado ? "" : app.textoNotas()
                color: 'white'
                font.pixelSize: app.fs * 1.1
                font.bold: true
                fontSizeMode: Text.HorizontalFit
                minimumPixelSize: app.fs * 0.7
                elide: Text.ElideRight
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }

            Item {
                id: candado
                objectName: "candado"
                anchors.right: parent.right
                width: app.fs * 3
                height: parent.height
                // Arco: abierto se corre hacia un costado
                Item {
                    width: app.fs * 1.0
                    height: app.fs * 0.9
                    x: cuerpo.x + (app.candadoCerrado ? (cuerpo.width - width) / 2 : cuerpo.width * 0.68)
                    y: cuerpo.y - height + 1
                    clip: true
                    Rectangle {
                        width: parent.width
                        height: parent.height * 2
                        radius: width / 2
                        color: 'transparent'
                        border.color: 'white'
                        border.width: app.fs * 0.22
                    }
                }
                Rectangle {
                    id: cuerpo
                    x: (parent.width - width) / 2 - (app.candadoCerrado ? 0 : app.fs * 0.3)
                    y: app.fs * 1.15
                    width: app.fs * 1.5
                    height: app.fs * 1.15
                    radius: app.fs * 0.15
                    color: 'white'
                    Rectangle {
                        anchors.centerIn: parent
                        width: app.fs * 0.22
                        height: app.fs * 0.5
                        radius: width / 2
                        color: 'black'
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: candado.cambiar()
                }
                function cambiar() {
                    app.callarTodo()
                    app.candadoCerrado = !app.candadoCerrado
                }
                Accessible.role: Accessible.Button
                Accessible.name: app.candadoCerrado ? "Candado cerrado. Abrir el menú" : "Candado abierto. Dejar solo las teclas"
                Accessible.onPressAction: cambiar()
            }
        }

        // ---------- Menú ----------
        Column {
            id: menu
            visible: !app.candadoCerrado
            anchors.top: barra.bottom
            x: app.fs * 0.4
            width: parent.width - app.fs * 0.8
            spacing: app.fs * 0.4
            bottomPadding: app.fs * 0.3

            Text {
                width: parent.width
                text: app.textoEstado()
                color: 'white'
                font.pixelSize: app.fs * 0.75
                font.bold: true
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
                Accessible.role: Accessible.StaticText
                Accessible.name: text
            }
            Row {     // instrumento: anterior, lista completa, siguiente
                visible: app.instrumentos.length > 0
                spacing: app.fs * 0.4
                Boton {
                    width: app.fs * 2.4
                    texto: "<"
                    tam: app.fs * 1.4
                    Accessible.name: "Instrumento anterior"
                    onTocado: app.elegirInstrumento(app.instrumento - 1)
                }
                Boton {
                    width: menu.width - app.fs * 5.6
                    texto: app.instrumento >= 0 ? app.instrumentos[app.instrumento].texto : ""
                    Accessible.name: "Instrumento: " + texto + ". Ver la lista"
                    onTocado: {
                        app.callarTodo()
                        listaInstrumentos.visible = true
                        vista.positionViewAtIndex(app.instrumento, ListView.Center)
                    }
                }
                Boton {
                    width: app.fs * 2.4
                    texto: ">"
                    tam: app.fs * 1.4
                    Accessible.name: "Instrumento siguiente"
                    onTocado: app.elegirInstrumento(app.instrumento + 1)
                }
            }
            Grid {
                columns: 2
                spacing: app.fs * 0.4
                readonly property real ancho: (menu.width - spacing) / 2
                Boton {
                    width: parent.ancho
                    texto: app.efectosActivos ? "SENSORES SÍ" : "SENSORES NO"
                    onTocado: app.efectosActivos = !app.efectosActivos
                }
                Boton {
                    visible: !app.conCancion
                    width: parent.ancho
                    texto: app.modoAgujeros ? "AGUJEROS" : "TECLADO"
                    onTocado: { app.callarTodo(); app.modoAgujeros = !app.modoAgujeros }
                }
                Boton {
                    visible: app.conCancion
                    width: parent.ancho
                    texto: "DE NUEVO"
                    onTocado: app.deNuevo()
                }
                Boton {
                    visible: app.conCancion
                    width: parent.ancho
                    texto: "TUTORIAL"
                    onTocado: { app.callarTodo(); listaCanciones.visible = true }
                }
                Boton {
                    visible: app.conCancion
                    width: parent.ancho
                    texto: "FIN TUTORIAL"
                    onTocado: app.salirTutorial()
                }
            }
            Boton {
                visible: app.sinte !== null && !app.conCancion
                width: menu.width
                texto: "TUTORIAL"
                onTocado: { app.callarTodo(); listaCanciones.visible = true }
            }
        }

        // ---------- Teclas ----------
        Item {
            id: teclas
            anchors.top: app.candadoCerrado ? barra.bottom : menu.bottom
            anchors.bottom: parent.bottom
            width: parent.width

            Repeater {
                model: app.filas * 2
                Rectangle {
                    id: tecla
                    required property int index
                    readonly property int col: index < app.filas ? 0 : 1
                    readonly property real margen: Math.max(2, app.fs * 0.1)
                    readonly property bool activa: app.tapadas[index]
                    readonly property bool pedida: index === app.esperada
                    // separación más ancha en el medio de la pantalla
                    x: col === 0 ? margen : teclas.width / 2 + app.fs * 0.3
                    y: (index % app.filas) * teclas.height / app.filas + margen
                    width: teclas.width / 2 - margen - app.fs * 0.3
                    height: teclas.height / app.filas - margen * 2
                    radius: app.fs * 0.3
                    color: activa ? 'white' : pedida ? '#d00000' : 'black'
                    border.color: 'white'
                    border.width: Math.max(2, app.fs * 0.1)
                    readonly property real letra: Math.min(app.fs * 1.6, height * 0.7)
                    // Nombre de la nota
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: app.fs * 0.3
                        anchors.right: tapita.left
                        anchors.rightMargin: app.fs * 0.2
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 10
                        text: app.modoAgujeros ? String(tecla.index + 1) : app.nombreNota(tecla.index)
                        color: tecla.activa ? 'black' : 'white'
                        font.pixelSize: tecla.letra
                        font.bold: true
                    }
                    // Letra del teclado físico que la toca
                    Rectangle {
                        id: tapita
                        anchors.right: parent.right
                        anchors.rightMargin: app.fs * 0.35
                        anchors.verticalCenter: parent.verticalCenter
                        width: tecla.letra * 1.35
                        height: Math.min(tecla.letra * 1.35, tecla.height * 0.86)
                        radius: app.fs * 0.25
                        color: tecla.activa ? 'black' : 'white'
                        Text {
                            anchors.centerIn: parent
                            text: app.letras[tecla.index]
                            color: tecla.activa ? 'white' : 'black'
                            font.pixelSize: tecla.letra
                            font.bold: true
                        }
                    }
                }
            }

            MultiPointTouchArea {
                id: toque
                anchors.fill: parent
                enabled: app.sePuedeTocar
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

        // ---------- Lista de instrumentos ----------
        Rectangle {
            id: listaInstrumentos
            objectName: "listaInstrumentos"
            anchors.fill: parent
            visible: false
            color: 'black'
            MouseArea { anchors.fill: parent }   // que no se toque lo de atrás

            Titulo {
                id: tituloInstrumentos
                y: app.fs * 0.5
                text: app.instrumentos.length + " INSTRUMENTOS"
            }
            ListView {
                id: vista
                anchors.top: tituloInstrumentos.bottom
                anchors.bottom: volverInstrumentos.top
                anchors.margins: app.fs * 0.5
                x: app.fs * 0.4
                width: parent.width - app.fs * 0.8
                clip: true
                spacing: app.fs * 0.3
                model: app.instrumentos
                delegate: Boton {
                    required property var modelData
                    required property int index
                    width: vista.width
                    texto: modelData.texto
                    border.color: index === app.instrumento ? '#d00000' : 'white'
                    border.width: index === app.instrumento ? app.fs * 0.25 : Math.max(2, app.fs * 0.1)
                    onTocado: { app.elegirInstrumento(index); listaInstrumentos.visible = false }
                }
            }
            Boton {
                id: volverInstrumentos
                anchors.bottom: parent.bottom
                anchors.bottomMargin: app.fs * 0.5
                x: app.fs * 0.4
                width: parent.width - app.fs * 0.8
                texto: "VOLVER"
                onTocado: listaInstrumentos.visible = false
            }
        }

        // ---------- Lista de canciones ----------
        Rectangle {
            id: listaCanciones
            anchors.fill: parent
            visible: false
            color: 'black'
            MouseArea { anchors.fill: parent }
            Column {
                anchors.centerIn: parent
                width: parent.width - app.fs * 1.6
                spacing: app.fs * 0.7
                Titulo { text: "¿QUÉ CANCIÓN?" }
                Repeater {
                    model: Canciones.lista
                    Boton {
                        required property var modelData
                        width: parent.width
                        height: app.fs * 2.8
                        tam: app.fs * 1.2
                        texto: modelData.nombre
                        onTocado: app.empezarCancion(modelData)
                    }
                }
                Boton {
                    width: parent.width
                    height: app.fs * 2.8
                    tam: app.fs * 1.2
                    texto: "VOLVER"
                    onTocado: listaCanciones.visible = false
                }
            }
        }

        // ---------- Canción completa ----------
        Rectangle {
            id: final
            anchors.fill: parent
            // espera a que se suelte la última nota
            visible: app.enTutorial && app.completa && !listaCanciones.visible
                     && app.sonando.indexOf(true) < 0 && app.tapadas.indexOf(true) < 0
            color: 'black'
            MouseArea { anchors.fill: parent }
            Column {
                anchors.centerIn: parent
                width: parent.width - app.fs * 1.6
                spacing: app.fs * 0.7
                Titulo { text: "¡MUY BIEN!\n" + app.cancion }
                Boton {
                    width: parent.width
                    height: app.fs * 2.8
                    tam: app.fs * 1.2
                    texto: "DE NUEVO"
                    onTocado: app.deNuevo()
                }
                Boton {
                    width: parent.width
                    height: app.fs * 2.8
                    tam: app.fs * 1.2
                    texto: "OTRA CANCIÓN"
                    onTocado: listaCanciones.visible = true
                }
                Boton {
                    width: parent.width
                    height: app.fs * 2.8
                    tam: app.fs * 1.2
                    texto: "FIN TUTORIAL"
                    onTocado: app.salirTutorial()
                }
            }
        }
    }

    onActiveChanged: if (active) pantalla.forceActiveFocus(); else callarTodo()
}
