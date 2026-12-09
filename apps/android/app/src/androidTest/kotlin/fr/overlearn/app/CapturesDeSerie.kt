package fr.overlearn.app

import android.graphics.Bitmap
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.test.platform.app.InstrumentationRegistry
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.enfant.EtapeDeSerie
import fr.overlearn.app.ui.enfant.EtatDeSerie
import fr.overlearn.app.ui.enfant.SerieEcran
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.ChoixDeReponse
import fr.overlearn.core.enfant.QuestionDExercice
import fr.overlearn.core.enfant.QuestionDeLaSerie
import fr.overlearn.core.enfant.SerieDEntrainement
import fr.overlearn.core.enfant.SessionDeSerie
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import org.json.JSONObject
import java.io.File
import org.junit.Rule
import org.junit.Test

/**
 * LES CAPTURES DU LECTEUR, PRISES SUR L'APPAREIL AVEC DES DONNÉES FABRIQUÉES.
 *
 * POURQUOI ELLES EXISTENT : en Recette, les seules questions publiées sont au
 * niveau « 4e », et l'application ne propose que CP, CE1, CE2 et CM1
 * (`school_levels.is_active`). Aucun enfant ne peut donc ouvrir une série, et
 * la recette ne traverse jamais le lecteur. Ces captures montrent les écrans
 * réels, composés par le vrai code, avec une question et des chiffres écrits
 * ici.
 *
 * CE QU'ELLES NE SONT PAS : une preuve que le parcours fonctionne contre la
 * base. Elles sont donc rangées à part, sous `fabriquees/`, et le rapport le
 * dit. Le jour où du contenu sera publié à un niveau proposé, la recette
 * traversera le lecteur pour de vrai et ces captures deviendront inutiles.
 *
 * Les textes d'interface viennent du repli français embarqué : ce sont les
 * vraies phrases d'`ui_strings`, et non des `[[clés]]`.
 */
class CapturesDeSerie {
    @get:Rule val regle = createComposeRule()

    private fun traducteur(): Translator {
        val contexte = InstrumentationRegistry.getInstrumentation().targetContext
        val brut = contexte.assets.open("fallback.fr.json").bufferedReader().use { it.readText() }
        val objet = JSONObject(brut)
        val textes = buildMap {
            objet.keys().forEach { cle -> put(cle, objet.getString(cle)) }
        }
        return Translator(strings = textes, locale = OverlearnLocale.DEFAULT)
    }

    private val question = QuestionDExercice(
        id = "q1",
        type = TypeDExercice.COMPREHENSION,
        codeDeMatiere = "francais",
        consigne = "Samedi matin, Lina part faire les courses avec trente euros. " +
            "Que doit-elle faire avant de payer ?",
        explication = "Elle additionne les prix pour vérifier qu'elle a assez d'argent.",
        choix = listOf(
            ChoixDeReponse("a", "Additionner les prix de ses achats"),
            ChoixDeReponse("b", "Compter les articles du panier"),
            ChoixDeReponse("c", "Demander au vendeur de choisir"),
        ),
    )

    private val serie = SerieDEntrainement(
        session = SessionDeSerie(id = "s1", idEnfant = "c1"),
        plafondDEssais = 2,
        montrerLeChrono = false,
        questions = listOf(
            QuestionDeLaSerie(question, essais = 0, correcte = false, sautee = false, reglee = false),
            QuestionDeLaSerie(
                question.copy(id = "q2"), essais = 0, correcte = false,
                sautee = false, reglee = false,
            ),
        ),
        nombreDeReglees = 1,
        idDeLaQuestionEnCours = "q1",
    )

    private fun capturer(nom: String, mode: ModeDeTheme, etat: EtatDeSerie) {
        regle.setContent {
            ThemeOverLearn(mode = mode) {
                CompositionLocalProvider(LocalTextes provides traducteur()) {
                    SerieEcran(
                        etat = etat,
                        onRepondre = { _, _ -> },
                        onContinuer = {},
                        onTerminer = {},
                        onRetourAccueil = {},
                    )
                }
            }
        }
        regle.waitForIdle()
        val image = regle.onRoot().captureToImage().asAndroidBitmap()
        val contexte = InstrumentationRegistry.getInstrumentation().targetContext
        val dossier = File(contexte.getExternalFilesDir(null), "captures").apply { mkdirs() }
        File(dossier, nom + ".png").outputStream().use {
            image.compress(Bitmap.CompressFormat.PNG, 100, it)
        }
    }

    @Test
    fun question_clair() = capturer(
        "a3b-serie-question-clair", ModeDeTheme.CLAIR,
        EtatDeSerie(etape = EtapeDeSerie.Question(question), serie = serie),
    )

    @Test
    fun question_sombre() = capturer(
        "a3b-serie-question-sombre", ModeDeTheme.SOMBRE,
        EtatDeSerie(etape = EtapeDeSerie.Question(question), serie = serie),
    )

    @Test
    fun essai_restant_clair() = capturer(
        "a3b-serie-essai-restant-clair", ModeDeTheme.CLAIR,
        EtatDeSerie(
            etape = EtapeDeSerie.Question(question, essaisRestants = 1),
            serie = serie,
        ),
    )

    @Test
    fun retour_clair() = capturer(
        "a3b-serie-retour-clair", ModeDeTheme.CLAIR,
        EtatDeSerie(
            etape = EtapeDeSerie.Retour(
                question = question,
                reussie = false,
                bonneReponse = "Additionner les prix de ses achats",
                encoreUneQuestion = true,
            ),
            serie = serie,
        ),
    )

    @Test
    fun retour_sombre() = capturer(
        "a3b-serie-retour-sombre", ModeDeTheme.SOMBRE,
        EtatDeSerie(
            etape = EtapeDeSerie.Retour(
                question = question,
                reussie = true,
                bonneReponse = "Additionner les prix de ses achats",
                encoreUneQuestion = true,
            ),
            serie = serie,
        ),
    )

    @Test
    fun fin_clair() = capturer(
        "a3b-serie-fin-clair", ModeDeTheme.CLAIR,
        EtatDeSerie(
            etape = EtapeDeSerie.Finie(
                chiffres = ChiffresDeLEnfant(questionsCommencees = 2, solved = 2),
                positionnement = false,
            ),
            serie = serie,
        ),
    )

    @Test
    fun fin_sombre() = capturer(
        "a3b-serie-fin-sombre", ModeDeTheme.SOMBRE,
        EtatDeSerie(
            etape = EtapeDeSerie.Finie(
                chiffres = ChiffresDeLEnfant(questionsCommencees = 3, solved = 1),
                positionnement = true,
            ),
            serie = serie,
        ),
    )
}
