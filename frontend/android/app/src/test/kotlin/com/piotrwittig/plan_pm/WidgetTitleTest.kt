package com.piotrwittig.plan_pm

import org.junit.Assert.assertEquals
import org.junit.Test

// Uruchamianie: cd frontend/android && ./gradlew :app:testDebugUnitTest --tests '*WidgetTitleTest'
class WidgetTitleTest {
    // Atrapa pomiaru: mieści się, jeśli ma najwyżej `max` znaków.
    private fun fitTo(name: String, max: Int) = WidgetTitle.fit(name) { it.length <= max }

    @Test
    fun `zgloszenie - spojniki i krotkie skroty zostaja`() {
        assertEquals(
            listOf(
                "P. w silnikach graficznych i VR",
                "P. w S.Graficznych i VR",
                "P. w S.G. i VR",
            ),
            WidgetTitle.candidates("Programowanie w silnikach graficznych i VR"),
        )
    }

    @Test
    fun `bazy danych - format bez zmian`() {
        assertEquals(listOf("B.Danych", "B.D."), WidgetTitle.candidates("Bazy danych"))
        assertEquals("B.Danych", fitTo("Bazy danych", 8))
    }

    @Test
    fun `nazwa ktora sie miesci zostaje 1 do 1`() {
        assertEquals("Bazy danych", fitTo("Bazy danych", 100))
        assertEquals("Bazy  danych", fitTo("Bazy  danych", 100))
    }

    @Test
    fun `skraca od lewej tylko tyle ile trzeba`() {
        val name = "Programowanie w silnikach graficznych i VR"
        assertEquals("P. w silnikach graficznych i VR", fitTo(name, 31))
        assertEquals("P. w S.Graficznych i VR", fitTo(name, 30))
        assertEquals("P. w S.G. i VR", fitTo(name, 22))
    }

    @Test
    fun `nic sie nie miesci - najkrotsza wersja, reszte robi ellipsize`() {
        assertEquals("P. w S.G. i VR", fitTo("Programowanie w silnikach graficznych i VR", 3))
    }

    @Test
    fun `jedno slowo albo same krotkie tokeny - bez zmian`() {
        assertEquals("Seminarium", fitTo("Seminarium", 3))
        assertEquals(emptyList<String>(), WidgetTitle.candidates("Seminarium"))
        assertEquals("AI i ML", fitTo("AI i ML", 3))
    }

    @Test
    fun `ostatnie slowo skracane dopiero na koncu`() {
        // Zgłoszenie 12.2026: na wąskim widżecie było „Systemy transporto…".
        assertEquals(listOf("S.Transportowe", "S.T."), WidgetTitle.candidates("Systemy transportowe"))
        assertEquals("S.T.", fitTo("Systemy transportowe", 13))
        assertEquals("S.Transportowe", fitTo("Systemy transportowe", 14))
        assertEquals("O.T.Morskiego", fitTo("Ochrona transportu morskiego", 13))
        assertEquals("O.T.M.", fitTo("Ochrona transportu morskiego", 12))
        assertEquals("K.M. i G.I.", fitTo("Komunikacja medialna i grafika internetowa", 5))
        // Ostatni token, którego się nie skraca, zostaje.
        assertEquals("G. 3D", fitTo("Grafika 3D", 3))
    }

    @Test
    fun `krotkie slowa zachowuja wielkosc liter`() {
        assertEquals(
            "P. do A. na I. i W.",
            WidgetTitle.candidates("Przygotowanie do Analizy na Informatyce i Wydziale").last(),
        )
        assertEquals("M. I", WidgetTitle.candidates("Matematyka I").last())
        assertEquals("F. II", WidgetTitle.candidates("Fizyka II").last())
    }

    @Test
    fun `akronimy, liczby i nawiasy nie sa skracane`() {
        assertEquals("P. B+R", WidgetTitle.candidates("Projekty B+R").last())
        assertEquals("P. 4.0 w P.", WidgetTitle.candidates("Przemysł 4.0 w praktyce").last())
        assertEquals("M. III", WidgetTitle.candidates("Matematyka III").last())
        // „dla" ma 3 litery, więc już idzie do inicjału.
        assertEquals("J. (ang.) D.M.", WidgetTitle.candidates("Język (ang.) dla marynarzy").last())
    }

    @Test
    fun `myslnik zostaje osobnym tokenem`() {
        assertEquals(
            "P.P.S.W.T. i R. – P. i W.",
            WidgetTitle.candidates(
                "Podstawy prawne, system wspierania termomodernizacji i remontów – przepisy i wymagania"
            ).last(),
        )
    }
}
