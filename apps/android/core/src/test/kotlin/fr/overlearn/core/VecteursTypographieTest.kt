package fr.overlearn.core

import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.applyTypography
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.DynamicTest
import org.junit.jupiter.api.TestFactory

/** Les cas de `typographie.json`, un test nommé par cas. */
class VecteursTypographieTest {
    @TestFactory
    fun `espaces fines du francais, cas par cas`(): List<DynamicTest> =
        Vecteurs.cas("typographie.json").map { cas ->
            val nom = Vecteurs.texte(cas, "cas")
            DynamicTest.dynamicTest(nom) {
                val entree = Vecteurs.texte(cas, "entree")
                val locale = OverlearnLocale.resolve(Vecteurs.texte(cas, "locale"))
                val obtenu = applyTypography(entree, locale)
                assertEquals(Vecteurs.texte(cas, "attendu"), obtenu, nom)

                // IDEMPOTENCE : appliquer la règle deux fois ne double jamais
                // l'espace. Ce n'est pas dans les vecteurs et c'est une
                // propriété du port, donc elle se vérifie ici.
                assertEquals(
                    obtenu,
                    applyTypography(obtenu, locale),
                    "non idempotent : $nom",
                )
            }
        }
}
