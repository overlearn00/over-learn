package fr.overlearn.app

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.junit4.createComposeRule
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.enfant.AccueilEnfantEcran
import fr.overlearn.app.ui.enfant.CoursEcran
import fr.overlearn.app.ui.enfant.EtapeDeSerie
import fr.overlearn.app.ui.enfant.EtatDeLecture
import fr.overlearn.app.ui.enfant.EtatDeSerie
import fr.overlearn.app.ui.enfant.EtatDesRecompenses
import fr.overlearn.app.ui.enfant.EtatModeEnfant
import fr.overlearn.app.ui.enfant.SerieEcran
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.enfant.ChoixDeReponse
import fr.overlearn.core.enfant.EntreeDeBibliotheque
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.enfant.QuestionDExercice
import fr.overlearn.core.enfant.QuestionDeLaSerie
import fr.overlearn.core.enfant.SaisieDeSerie
import fr.overlearn.core.enfant.SerieDEntrainement
import fr.overlearn.core.enfant.SessionDeSerie
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.core.enfant.TypeDeRessource
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import fr.overlearn.designtokens.OverLearnSize
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * LA RÈGLE DES 44 PX, MESURÉE — ET NON RELUE.
 *
 * La charte demande des cibles tactiles d'au moins 44 px, et le token existe
 * (`OverLearnSize.touchTarget`). Mais un token n'est une garantie que là où
 * quelqu'un a pensé à l'écrire : lire le code revient à faire confiance à
 * l'auteur de chaque écran, un par un, pour toujours.
 *
 * Ce test ne lit pas le code. Il POSE les écrans et mesure CHAQUE élément
 * cliquable tel que la composition l'a réellement disposé. Un écran futur qui
 * oublierait la règle la fait tomber ici, sans que personne ait à y penser.
 *
 * LA MESURE SE FAIT EN PIXELS, l'unité dans laquelle la composition dispose
 * vraiment : 44 dp valent 115,5 px sur cet appareil, et une comparaison en dp
 * ferait apparaître un écart d'arrondi qui n'existe pas à l'écran. Le seuil
 * est le token converti par la MÊME densité, donc aucune tolérance à inventer.
 */
class CiblesTactilesTest {
    @get:Rule val regle = createComposeRule()

    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[" + key + "]]"
        override fun containsKey(key: String): Boolean = true
    }

    private fun poser(contenu: @Composable () -> Unit) {
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(
                    LocalTextes provides Translator(
                        strings = CorpusQuiRepondATout(),
                        locale = OverlearnLocale.DEFAULT,
                    ),
                ) { contenu() }
            }
        }
    }

    /** Mesure tout ce qui se touche, et nomme ce qui est trop petit. */
    private fun mesurerLesCibles(ecran: String) {
        val minimum = with(regle.density) { OverLearnSize.touchTarget.roundToPx() }
        val noeuds = regle.onAllNodes(
            androidx.compose.ui.test.hasClickAction(),
            useUnmergedTree = false,
        ).fetchSemanticsNodes()

        assertTrue(
            "L'écran « " + ecran + " » n'expose aucun élément cliquable : " +
                "le test ne mesurerait rien.",
            noeuds.isNotEmpty(),
        )

        val tropPetits = noeuds.mapNotNull { noeud ->
            if (noeud.size.height >= minimum && noeud.size.width >= minimum) {
                null
            } else {
                val hauteur = with(regle.density) { noeud.size.height.toDp() }
                val largeur = with(regle.density) { noeud.size.width.toDp() }
                val nom = noeud.config.getOrNull(SemanticsProperties.TestTag)
                    ?: noeud.config.getOrNull(SemanticsProperties.Text)?.joinToString()
                    ?: "sans nom"
                nom + " : " + largeur + " × " + hauteur
            }
        }

        assertTrue(
            "Sur l'écran « " + ecran + " », ces cibles sont plus petites que " +
                OverLearnSize.touchTarget + " : " + tropPetits.joinToString(" ; "),
            tropPetits.isEmpty(),
        )
    }

    @Test
    fun les_cibles_de_l_accueil_font_la_taille_demandee() {
        poser {
            AccueilEnfantEcran(
                prenom = "Lina",
                niveau = "4e",
                etat = EtatModeEnfant(
                    chargement = false,
                    matieres = listOf(Matiere(code = "francais")),
                    aReprendre = listOf(ressourceCommencee()),
                ),
                onEntrainement = {},
                onCommencerLaSerie = {},
                onReprendre = {},
                onCours = {},
                recompenses = EtatDesRecompenses(),
                onProgres = {},
                onBadges = {},
                onAvatar = {},
                onConfort = {},
                onAide = {},
                onSortir = {},
            )
        }

        mesurerLesCibles("accueil")
    }

    @Test
    fun les_cibles_d_une_question_font_la_taille_demandee() {
        poser {
            SerieEcran(
                etat = EtatDeSerie(
                    etape = EtapeDeSerie.Question(question()),
                    serie = SerieDEntrainement(
                        session = SessionDeSerie(id = "s1", idEnfant = "c1"),
                        plafondDEssais = 2,
                        montrerLeChrono = false,
                        questions = listOf(
                            QuestionDeLaSerie(
                                question = question(),
                                essais = 0,
                                correcte = false,
                                sautee = false,
                                reglee = false,
                            ),
                        ),
                        nombreDeReglees = 0,
                        idDeLaQuestionEnCours = "q1",
                    ),
                ),
                // La SAISIE est tenue au-dessus de l'écran depuis le lot A9 :
                // ce test la tient comme l'application la tient.
                saisie = SaisieDeSerie.VIDE,
                onCocher = {},
                onRepondre = { _, _ -> },
                onContinuer = {},
                onTerminer = {},
                onRetourAccueil = {},
                onRelire = {},
            )
        }

        mesurerLesCibles("une question de série")
    }

    @Test
    fun les_cibles_de_la_bibliotheque_font_la_taille_demandee() {
        poser {
            CoursEcran(
                etat = EtatDeLecture(
                    bibliothequeLue = true,
                    entrees = listOf(ressourceCommencee()),
                ),
                nomDeMatiere = { "Français" },
                matieres = listOf("francais"),
                onFiltrer = { _, _ -> },
                onOuvrir = {},
                onFermer = {},
            )
        }

        mesurerLesCibles("la bibliothèque")
    }

    private fun question() = QuestionDExercice(
        id = "q1",
        type = TypeDExercice.COMPREHENSION,
        codeDeMatiere = "francais",
        consigne = "Que fait Lina ?",
        explication = "Parce que les fruits sont au fond.",
        choix = listOf(ChoixDeReponse("a", "Elle hésite"), ChoixDeReponse("b", "Elle part")),
        // RATTACHÉE À UN TEXTE, pour que « Relire le texte » (lot A9) soit à
        // l'écran et donc MESURÉ avec les autres cibles : un lien de 44 dp qui
        // ne l'est plus ne se verrait pas autrement.
        idDuTexte = "t1",
        slugDuTexte = "courses-budget-demo",
    )

    private fun ressourceCommencee() = EntreeDeBibliotheque(
        idDeLaRessource = "r1",
        type = TypeDeRessource.TEXTE,
        slug = "courses-budget-demo",
        titre = "Les courses de la semaine",
        resume = "",
        codeDeMatiere = "francais",
        codeDeNiveau = "4e",
        pagesEnTout = 3,
        pagesLues = 1,
        dernierePage = 2,
        terminee = false,
    )
}
