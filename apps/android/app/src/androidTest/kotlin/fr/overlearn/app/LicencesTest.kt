package fr.overlearn.app

import androidx.test.platform.app.InstrumentationRegistry
import fr.overlearn.app.ui.theme.LICENCES_DE_POLICES
import fr.overlearn.app.ui.theme.texteDeLaLicence
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * LES QUATRE LICENCES SONT DANS L'APK, ET ELLES SONT LISIBLES.
 *
 * C'est la vraie barrière de l'écran de licences. L'OFL demande que son texte
 * accompagne la fonte « in each copy » : l'APK est une copie. Un fichier
 * oublié dans `res/raw`, un fichier vide, un fichier tronqué — rien de tout
 * cela ne se voit en relisant le code, et l'écran, lui, affiche une chaîne
 * vide plutôt que de fermer l'application chez une famille. Ce test échoue à
 * la place.
 *
 * Il tourne sur appareil parce qu'il lit de VRAIES ressources d'application :
 * c'est l'empaquetage qu'on vérifie, pas une liste en Kotlin.
 */
class LicencesTest {
    private val contexte = InstrumentationRegistry.getInstrumentation().targetContext

    @Test
    fun les_quatre_polices_embarquees_ont_leur_licence() {
        // Quatre polices voyagent dans l'APK, donc quatre textes. Le compte
        // est écrit ici pour qu'une cinquième police ajoutée sans sa licence
        // fasse échouer ce test.
        assertEquals(4, LICENCES_DE_POLICES.size)

        for (licence in LICENCES_DE_POLICES) {
            val texte = texteDeLaLicence(contexte, licence)
            assertTrue(
                "La licence de ${licence.famille} est absente ou vide dans l'APK.",
                texte.length > 500,
            )
            // Les quatre sont sous OFL 1.1 : le titre de la licence doit y être,
            // sinon le fichier n'est pas celui qu'on croit.
            assertTrue(
                "La licence de ${licence.famille} ne porte pas le texte de l'OFL 1.1.",
                texte.contains("SIL OPEN FONT LICENSE Version 1.1"),
            )
            // Et la clause que l'écran existe pour satisfaire.
            assertTrue(
                "La licence de ${licence.famille} ne contient pas la clause de copie.",
                texte.contains("contains the above copyright notice and this license"),
            )
        }
    }

    @Test
    fun chaque_famille_a_une_etiquette_distincte() {
        // Deux familles qui tomberaient sur la même étiquette rendraient la
        // recette aveugle à l'une des deux.
        val etiquettes = LICENCES_DE_POLICES.map {
            fr.overlearn.app.ui.parent.EtiquettesParent.licence(it.famille)
        }
        assertEquals(etiquettes.size, etiquettes.toSet().size)
    }
}
