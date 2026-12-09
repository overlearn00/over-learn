package fr.overlearn.app

import androidx.activity.ComponentActivity
import androidx.compose.material3.Text
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.core.view.WindowInsetsControllerCompat
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.ui.theme.ThemeOverLearn
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * LA BARRE D'ÉTAT SUIT LE THÈME DE L'APPLICATION, PAS CELUI DU TÉLÉPHONE.
 *
 * Over'Learn règle son thème chez elle, dans les réglages du parent. Le système,
 * lui, ne connaît que le mode nuit de l'appareil : laissé à lui-même, il
 * dessinait l'heure et les icônes en sombre sur notre fond sombre. Un parent
 * qui met l'application en sombre sur un téléphone clair ne voyait plus
 * l'heure.
 *
 * CE TEST MESURE L'ÉTAT RÉEL DE LA FENÊTRE, pas ce que le code croit avoir
 * demandé : il lit `isAppearanceLightStatusBars` sur le contrôleur du système
 * après avoir posé chaque thème. L'émulateur de la recette tourne en mode clair
 * côté système, donc le cas SOMBRE est bien celui où les deux se contredisent.
 */
class BarresDuSystemeTest {
    @get:Rule val regle = createAndroidComposeRule<ComponentActivity>()

    private fun poserLeTheme(mode: ModeDeTheme) {
        regle.setContent { ThemeOverLearn(mode = mode) { Text("Over'Learn") } }
        regle.waitForIdle()
    }

    private fun barreClaire(): Boolean {
        val activite = regle.activity
        return WindowInsetsControllerCompat(activite.window, activite.window.decorView)
            .isAppearanceLightStatusBars
    }

    @Test
    fun le_theme_sombre_eclaircit_les_icones_du_systeme() {
        poserLeTheme(ModeDeTheme.SOMBRE)

        assertFalse(
            "En thème sombre, la barre d'état ne doit PAS être claire : " +
                "ses icônes seraient sombres sur un fond sombre.",
            barreClaire(),
        )
    }

    @Test
    fun le_theme_clair_assombrit_les_icones_du_systeme() {
        poserLeTheme(ModeDeTheme.CLAIR)

        assertTrue(
            "En thème clair, la barre d'état doit être claire, " +
                "pour que ses icônes soient sombres.",
            barreClaire(),
        )
    }
}
