package fr.overlearn.core

import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.formatMessage
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.DynamicTest
import org.junit.jupiter.api.TestFactory

/**
 * Les vingt-trois cas d'`icu.json`, **un test nommé par cas**.
 *
 * `@TestFactory` et non une boucle dans un seul `@Test` : un échec doit dire
 * LEQUEL des vingt-trois cas a cassé, avec le nom écrit dans le fichier. Un
 * `for` donnerait « un test rouge » et laisserait chercher.
 */
class VecteursIcuTest {
    @TestFactory
    fun `pluriels et variables, cas par cas`(): List<DynamicTest> =
        Vecteurs.cas("icu.json").map { cas ->
            val nom = Vecteurs.texte(cas, "cas")
            DynamicTest.dynamicTest(nom) {
                val obtenu = formatMessage(
                    template = Vecteurs.texte(cas, "gabarit"),
                    vars = Vecteurs.variables(cas),
                    locale = OverlearnLocale.resolve(Vecteurs.texte(cas, "locale")),
                )
                assertEquals(Vecteurs.texte(cas, "attendu"), obtenu, nom)
            }
        }
}
