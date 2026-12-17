.pragma library
// Canciones del tutorial.
// Cada nota es: do re mi fa sol la si, más # (sostenido) o b (bemol) si hace falta,
// más ' si es de la segunda octava o '' si es de la tercera.
// Las 16 teclas van de do a re''. Los espacios y renglones de más no importan.

var lista = [
    { nombre: "FELIZ CUMPLEAÑOS",
      notas: "do do re do fa mi   do do re do sol fa " +
             "do do do' la fa mi re   sib sib la fa sol fa" },

    { nombre: "JINGLE BELLS",     // James Pierpont, 1857. El estribillo
      notas: "mi mi mi  mi mi mi  mi sol do re mi " +
             "fa fa fa fa fa mi mi mi mi re re mi re sol " +
             "mi mi mi  mi mi mi  mi sol do re mi " +
             "fa fa fa fa fa mi mi mi mi sol sol fa re do" },

    { nombre: "HIMNO NACIONAL",   // Blas Parera, 1813. De "Oíd, mortales" a "salud"; en DO mayor
      notas: "sol la si " +
             "do' do' mi' re' do' si la  sol mi do  mi sol fa  fa la sol  la si do' " +
             "do do re  mi mi mi mi sol fa# la  la sol  sol si la la do' fa# fa# la sol " +
             "sol la si  do' sol sol lab sol fa mib  mib re  sol sol do' re' re' mib' fa# fa# sol " +
             "sol sol do' do' do' re' re' re' mib' do'  sol sol do' do' do' re' re' re' mib' do' " +
             "do' mib' mib' re' re' do' re' do' si do' sol " +
             "sol la si  do' do' si la sol fa mi  sol fa  fa la sol do' mi sol sol fa mi re mi " +
             "sol la si  do' do' si la sol fa mi  sol fa  fa la sol do' do' mi' mi' re' do' si do'" }
]

var nombres = ["do", "re", "mi", "fa", "sol", "la", "si"]

// "mib'" -> { tecla: 9, alteracion: -1 }
function leer(texto) {
    return texto.trim().split(/\s+/).map(function (t) {
        var m = /^(do|re|mi|fa|sol|la|si)([#b]?)('*)$/.exec(t)
        if (!m) throw new Error("Nota mal escrita: " + t)
        return { tecla: nombres.indexOf(m[1]) + 7 * m[3].length,
                 alteracion: m[2] === "#" ? 1 : m[2] === "b" ? -1 : 0 }
    })
}
