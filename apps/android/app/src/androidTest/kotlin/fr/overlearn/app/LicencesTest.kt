package fr.overlearn.app

import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performScrollTo
import androidx.test.platform.app.InstrumentationRegistry
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.parent.EtiquettesParent
import fr.overlearn.app.ui.parent.LicencesEcran
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import org.junit.Rule
import fr.overlearn.app.ui.theme.LICENCES_EMBARQUEES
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

    @get:Rule val regle = createComposeRule()

    /**
     * LES CINQ BLOCS SONT À L'ÉCRAN, ET PAS SEULEMENT DANS L'APK.
     *
     * La recette descend cet écran à la main pour vérifier chaque licence. Elle
     * n'y arrive pas toujours : quatre textes OFL entiers la séparent du
     * dernier bloc, et son budget de défilement s'épuise avant — vu le
     * 2026-12-09, sur « OpenDyslexic ». L'échec était celui du SCRIPT, pas de
     * l'écran : la liste est construite depuis `LICENCES_EMBARQUEES`, donc
     * aucune entrée ne peut manquer sans que le compte change.
     *
     * Ce test le dit en deux secondes, et pour les cinq.
     */
    @Test
    fun les_cinq_licences_sont_affichees_dans_l_ecran() {
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(
                    LocalTextes provides Translator(
                        strings = object : Map<String, String> by emptyMap() {
                            override fun get(key: String): String = "[[" + key + "]]"
                            override fun containsKey(key: String): Boolean = true
                        },
                        locale = OverlearnLocale.DEFAULT,
                    ),
                ) { LicencesEcran() }
            }
        }

        for (licence in LICENCES_EMBARQUEES) {
            regle.onNodeWithTag(EtiquettesParent.licence(licence.famille))
                .performScrollTo()
                .assertIsDisplayed()
        }
    }

    @Test
    fun tout_ce_qui_est_embarque_a_sa_licence_dans_l_apk() {
        // Quatre polices et un jeu d'icônes voyagent dans l'APK, donc cinq
        // textes. Le compte est écrit ici pour qu'un sixième élément ajouté
        // sans sa licence fasse échouer ce test.
        assertEquals(5, LICENCES_EMBARQUEES.size)

        for (licence in LICENCES_EMBARQUEES) {
            val texte = texteDeLaLicence(contexte, licence)
            assertTrue(
                "La licence de ${licence.famille} est absente ou vide dans l'APK.",
                texte.length > 500,
            )
        }
    }

    @Test
    fun les_quatre_polices_portent_bien_l_ofl_et_sa_clause_de_copie() {
        val polices = LICENCES_EMBARQUEES.filterNot { it.famille == "lucide" }
        assertEquals(4, polices.size)

        for (licence in polices) {
            val texte = texteDeLaLicence(contexte, licence)
            // Le titre de la licence doit y être, sinon le fichier n'est pas
            // celui qu'on croit.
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
    fun les_icones_portent_l_isc_et_sa_clause_de_copie() {
        // Les icônes de badge sont converties depuis lucide (A5) : l'ISC
        // demande que son texte accompagne les copies, et un APK en est une.
        val lucide = LICENCES_EMBARQUEES.first { it.famille == "lucide" }
        val texte = texteDeLaLicence(contexte, lucide)

        assertTrue("Le fichier de lucide ne porte pas l'ISC.", texte.contains("ISC License"))
        assertTrue(
            "La licence de lucide ne contient pas la clause de copie.",
            texte.contains("appear in all copies"),
        )
    }

    @Test
    fun chaque_famille_a_une_etiquette_distincte() {
        // Deux familles qui tomberaient sur la même étiquette rendraient la
        // recette aveugle à l'une des deux.
        val etiquettes = LICENCES_EMBARQUEES.map {
            fr.overlearn.app.ui.parent.EtiquettesParent.licence(it.famille)
        }
        assertEquals(etiquettes.size, etiquettes.toSet().size)
    }
}
