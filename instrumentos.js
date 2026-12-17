.pragma library
// Nombres en español de los 128 instrumentos General MIDI, en orden.
var nombres = [
    "Piano de cola", "Piano brillante", "Piano eléctrico de cola", "Piano de cantina",
    "Piano eléctrico 1", "Piano eléctrico 2", "Clavecín", "Clavinet",
    "Celesta", "Glockenspiel", "Caja de música", "Vibráfono", "Marimba", "Xilofón", "Campanas tubulares", "Salterio",
    "Órgano Hammond", "Órgano percusivo", "Órgano de rock", "Órgano de iglesia", "Armonio", "Acordeón", "Armónica", "Bandoneón",
    "Guitarra criolla", "Guitarra acústica", "Guitarra de jazz", "Guitarra eléctrica limpia",
    "Guitarra apagada", "Guitarra saturada", "Guitarra distorsionada", "Armónicos de guitarra",
    "Contrabajo acústico", "Bajo con dedos", "Bajo con púa", "Bajo sin trastes", "Bajo slap 1", "Bajo slap 2", "Bajo sintetizado 1", "Bajo sintetizado 2",
    "Violín", "Viola", "Violonchelo", "Contrabajo", "Cuerdas con trémolo", "Cuerdas pizzicato", "Arpa", "Timbales",
    "Cuerdas 1", "Cuerdas 2", "Cuerdas sintetizadas 1", "Cuerdas sintetizadas 2", "Coro aah", "Voces ooh", "Voz sintetizada", "Golpe de orquesta",
    "Trompeta", "Trombón", "Tuba", "Trompeta con sordina", "Corno francés", "Bronces", "Bronces sintetizados 1", "Bronces sintetizados 2",
    "Saxo soprano", "Saxo alto", "Saxo tenor", "Saxo barítono", "Oboe", "Corno inglés", "Fagot", "Clarinete",
    "Flautín", "Flauta", "Flauta dulce", "Zampoña", "Botella soplada", "Flauta japonesa", "Silbido", "Ocarina",
    "Solista onda cuadrada", "Solista diente de sierra", "Solista calíope", "Solista chiff", "Solista charango", "Solista voz", "Solista quintas", "Solista bajo",
    "Fondo new age", "Fondo cálido", "Fondo polisinte", "Fondo coro", "Fondo arco", "Fondo metálico", "Fondo halo", "Fondo barrido",
    "Efecto lluvia", "Efecto película", "Efecto cristal", "Efecto atmósfera", "Efecto brillo", "Efecto duendes", "Efecto ecos", "Efecto ciencia ficción",
    "Sitar", "Banjo", "Shamisen", "Koto", "Kalimba", "Gaita", "Violín folk", "Shanai",
    "Campanita", "Agogó", "Tambor metálico", "Caja china", "Tambor taiko", "Tom melódico", "Tambor sintetizado", "Platillo invertido",
    "Ruido de trastes", "Respiración", "Olas del mar", "Pájaros", "Teléfono", "Helicóptero", "Aplausos", "Disparo"]

function nombre(i) {
    if (i.banco === 128) return "Batería: " + i.nombre
    if (i.banco === 0) return nombres[i.programa]
    return i.nombre + " (banco " + i.banco + ")"
}
