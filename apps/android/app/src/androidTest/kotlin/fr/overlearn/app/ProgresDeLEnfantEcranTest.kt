package fr.overlearn.app

import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performScrollTo
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.parent.ProgresDUnEnfant
import fr.overlearn.app.ui.parent.ProgresDeLEnfantEcran
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.i18n.NARROW_NBSP
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import fr.overlearn.core.parent.LigneDePositionnement
import fr.overlearn.core.parent.NiveauScolaire
import kotlinx.serialization.json.Json
import org.junit.Rule
import org.junit.Test

/** CE QUE LE PARENT LIT DU TEST DE POSITIONNEMENT : un niveau, une date, ou « aucun test ». */
class ProgresDeLEnfantEcranTest {

    @get:Rule
    val regle = createComposeRule()

    private val textes = Translator(
        strings = mapOf(
            "placement.suggestion" to "Niveau suggéré : {level}",
            "placement.taken" to "Test passé le {date}",
            "placement.none" to "Aucun test",
        ),
        locale = OverlearnLocale.DEFAULT,
    )

    private fun poser(ligne: String?) {
        val test = ligne?.let { Json.decodeFromString<LigneDePositionnement>(it) }
        val niveaux = Json.decodeFromString<List<NiveauScolaire>>(
            """[{"code":"cm2","label":{"fr":"CM2"},"is_active":true}]""",
        )
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(LocalTextes provides textes) {
                    ProgresDeLEnfantEcran(
                        prenom = "Lina",
                        progres = ProgresDUnEnfant(
                            idDeLEnfant = "e1",
                            chiffres = ChiffresDeLEnfant(),
                            positionnementLu = true,
                            positionnement = test,
                        ),
                        matieres = emptyList(),
                        niveaux = niveaux,
                        langue = "fr",
                        fuseau = "Europe/Paris",
                        onRetour = {},
                    )
                }
            }
        }
    }

    private fun lire(texte: String) =
        regle.onNodeWithText(texte).performScrollTo().assertIsDisplayed()

    @Test
    fun un_test_passe_sans_niveau_montre_sa_date() {
        // 23 h 30 en temps universel : déjà le lendemain à Paris.
        poser("""{"result":{},"ended_at":"2027-01-14T23:30:00+00:00"}""")
        lire("Test passé le 15 janvier 2027")
    }

    @Test
    fun le_niveau_suggere_passe_devant_la_date() {
        poser("""{"result":{"suggested_level":"cm2"},"ended_at":"2027-01-14T23:30:00+00:00"}""")
        // Le traducteur pose l'espace fine insécable du français devant « : ».
        lire("Niveau suggéré${NARROW_NBSP}: CM2")
    }

    @Test
    fun sans_test_la_phrase_reste() {
        poser(null)
        lire("Aucun test")
    }
}
