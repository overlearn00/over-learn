package fr.overlearn.app

import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.test.junit4.createComposeRule
import fr.overlearn.app.ui.enfant.VoixDuTelephone
import fr.overlearn.app.ui.enfant.rememberVoix
import fr.overlearn.core.enfant.motsDeLecture
import fr.overlearn.core.i18n.OverlearnLocale
import org.junit.Assert.assertEquals
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

/**
 * QUITTER LA RELECTURE FAIT TAIRE LA VOIX.
 *
 * POURQUOI UNE ÉPREUVE À PART, alors que le lot A8 a déjà traité le cas pour
 * l'onglet « Cours » : le chemin d'entrée n'est pas le même. Dans l'onglet, le
 * lecteur est la surface — la quitter ferme l'onglet. Pendant une série, la
 * relecture s'ouvre PAR-DESSUS des questions qui restent composées derrière :
 * seule la fonction de relecture quitte la composition. Si la voix était créée
 * un cran plus haut, elle survivrait au retour et continuerait de lire le texte
 * par-dessus la question. C'est ce défaut que cette épreuve interdit.
 *
 * CE QU'ELLE MESURE VRAIMENT : la libération que `rememberVoix` fait dans son
 * `onDispose`, telle que la vit un écran qu'on démonte alors que la voix parle.
 * Le PLACEMENT de `rememberVoix` dans `RelectureDuTexte`, lui, est tenu par la
 * barrière `scripts/check-android-voix.mjs`, qui se vérifie sans appareil. Il
 * fallait les deux : la barrière lit du texte et ne saurait rien dire du
 * silence, l'épreuve mesure le silence et ne saurait rien dire du placement.
 *
 * SANS MOTEUR DE SYNTHÈSE installé dans la langue d'affichage, il n'y a rien à
 * faire taire : l'épreuve s'abstient (`assumeTrue`) au lieu de passer pour de
 * fausses raisons. L'émulateur de recette en a un ; un appareil nu peut ne pas
 * en avoir.
 */
class VoixDeLaRelectureTest {
    @get:Rule val regle = createComposeRule()

    private companion object {
        /** De quoi parler assez longtemps pour qu'on puisse interrompre. */
        const val PAGE = "Lina choisit des pâtes, du riz, puis elle compte ce qui lui reste."
        const val ATTENTE_MS = 5_000L
    }

    @Test
    fun revenirAuxQuestionsPendantQueLaVoixParleLaFaitTaire() {
        val relectureOuverte = mutableStateOf(true)
        var captee: VoixDuTelephone? = null

        // La relecture, réduite à ce qui compte ici : une fonction qui crée la
        // voix et que l'on démonte, pendant qu'autre chose reste composé.
        regle.setContent {
            if (relectureOuverte.value) {
                captee = rememberVoix(OverlearnLocale.DEFAULT)
            }
        }
        regle.waitForIdle()

        val voix = requireNotNull(captee) { "La relecture n'a pas créé de voix." }
        val moteurPret = runCatching {
            regle.waitUntil(ATTENTE_MS) { voix.etat.value.disponible }
        }.isSuccess
        assumeTrue("Aucun moteur de synthèse sur cet appareil.", moteurPret)

        regle.runOnUiThread { voix.lireLaPage(PAGE, motsDeLecture(PAGE), 1.0) }
        regle.waitUntil(ATTENTE_MS) { voix.etat.value.litLaPage }

        // L'enfant revient aux questions : la relecture quitte la composition.
        relectureOuverte.value = false
        regle.waitForIdle()

        regle.waitUntil(ATTENTE_MS) { !voix.etat.value.litLaPage }
        assertEquals(null, voix.etat.value.enonce)
        assertEquals(null, voix.etat.value.motPrononce)
    }
}
