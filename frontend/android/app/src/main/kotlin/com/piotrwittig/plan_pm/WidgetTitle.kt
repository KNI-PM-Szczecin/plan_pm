package com.piotrwittig.plan_pm

// Skracanie nazwy przedmiotu na wąskim widżecie. Czysta logika bez Androida —
// pomiar szerokości wstrzykuje provider (`fits`), więc da się to testować na JVM
// (test: src/test/kotlin/.../WidgetTitleTest.kt).
//
// Zasady:
// - ostatnie słowo skracamy dopiero na samym końcu, gdy reszta to już inicjały i dalej
//   się nie mieści („Systemy transportowe" → „S.Transportowe" → „S.T."); nazwa
//   jednowyrazowa zostaje bez zmian (fallback: ellipsize);
// - słowa 1–2 znakowe (spójniki, przyimki: „w", „i", „na", skróty jak „VR", „3D",
//   myślnik „–") zostają dokładnie jak są — wcześniej robiło się z nich „W."/„I."
//   i „Programowanie w silnikach graficznych i VR" wychodziło „P.W.S.G.I.VR";
// - tak samo zostają tokeny bez małej litery albo z cyfrą („III", „B+R", „4.0")
//   i niezaczynające się od litery („(ang.)") — inicjał nic by z nich nie zostawił;
// - pozostałe słowa skracamy do inicjału OD LEWEJ, po jednym, aż nazwa się zmieści
//   (najpierw „P. w silnikach graficznych i VR", potem „P. w S.G. i VR").
//
// Format jak dotąd („Bazy danych" → „B.Danych"): inicjał jest sklejony z następnym
// inicjałem albo długim słowem, a to słowo dostaje wielką literę (wyznacza granicę).
// Krótkie słowa oddziela spacja z obu stron, żeby „w"/„i" nie zlewały się z inicjałami.
internal object WidgetTitle {
    private val WHITESPACE = Regex("\\s+")

    // Pełna nazwa, jeśli się mieści; inaczej najdłuższa (najmniej skrócona) wersja,
    // która się mieści; a gdy nic się nie mieści — najkrótsza (TextView ma
    // maxLines=1 + ellipsize=end jako ostateczny fallback).
    fun fit(name: String, fits: (String) -> Boolean): String {
        if (fits(name)) return name
        val candidates = candidates(name)
        return candidates.firstOrNull(fits) ?: candidates.lastOrNull() ?: name
    }

    // Kolejne wersje nazwy, każda z jednym inicjałem więcej (od lewej, ostatnie słowo
    // na samym końcu). Pusta lista = nie ma czego skracać (jedno słowo albo same
    // krótkie tokeny).
    fun candidates(name: String): List<String> {
        val words = name.trim().split(WHITESPACE).filter { it.isNotEmpty() }
        if (words.size < 2) return emptyList()
        val order = words.indices.filter { isAbbreviable(words[it]) }
        return order.indices.map { n -> join(words, order.take(n + 1).toSet()) }
    }

    fun isAbbreviable(word: String): Boolean =
        word.length > 2 &&
            word.first().isLetter() &&
            word.any { it.isLowerCase() } &&
            word.none { it.isDigit() }

    private fun join(words: List<String>, initials: Set<Int>): String {
        val out = StringBuilder()
        words.forEachIndexed { i, word ->
            val isInitial = i in initials
            val afterInitial = (i - 1) in initials
            // Sklejamy z poprzednim inicjałem: inicjał („S.G.") albo długie słowo („B.Danych").
            val glued = afterInitial && (isInitial || isAbbreviable(word))
            if (i > 0 && !glued) out.append(' ')
            out.append(
                when {
                    isInitial -> "${word.first().uppercaseChar()}."
                    glued -> word.replaceFirstChar { it.uppercaseChar() }
                    else -> word
                }
            )
        }
        return out.toString()
    }
}
