package fr.overlearn.app

import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.height
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.enfant.EtapeDeSerie
import fr.overlearn.app.ui.enfant.EtatDeSerie
import fr.overlearn.app.ui.enfant.EtiquettesEnfant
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
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * LE LECTEUR D'EXERCICE, SUR UN VRAI APPAREIL.
 *
 * Ces tests défendent les règles que seule la composition peut trahir :
 *
 * 1. l'EXPLICATION n'apparaît pas tant que la question n'est pas réglée — la
 *    donner après un premier essai raté rendrait le second sans objet ;
 * 2. la bonne réponse absente (`settled_exercise_answer` a rendu `null`) est un
 *    cas NORMAL : l'écran s'affiche sans elle, il ne casse pas ;
 * 3. le verdict est écrit, et pas seulement coloré ;
 * 4. le choix coché repart à zéro quand la QUESTION change, et pas entre deux
 *    essais sur la même ;
 * 5. valider sans avoir coché n'envoie rien.
 */
class SerieEcranTest {
    @get:Rule val regle = createComposeRule()

    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[" + key + "]]"
        override fun containsKey(key: String): Boolean = true
    }

    private fun poser(contenu: @androidx.compose.runtime.Composable () -> Unit) {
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

    private fun question(id: String = "q1") = QuestionDExercice(
        id = id,
        type = TypeDExercice.COMPREHENSION,
        codeDeMatiere = "francais",
        consigne = "Que fait Lina ?",
        explication = "Parce que les fruits sont au fond.",
        choix = listOf(ChoixDeReponse("a", "Elle hésite"), ChoixDeReponse("b", "Elle part")),
    )

    /** Des libellés assez longs pour passer à la ligne sur un téléphone. */
    private fun questionAuxLonguesReponses() = question().copy(
        choix = listOf(
            ChoixDeReponse(
                "a",
                "Elle hésite longuement devant l'étal du marchand de fruits et de légumes",
            ),
            ChoixDeReponse(
                "b",
                "Elle part sans rien acheter parce qu'elle a oublié son porte-monnaie",
            ),
        ),
    )

    private fun serie(reglees: Int = 0, total: Int = 2) = SerieDEntrainement(
        session = SessionDeSerie(id = "s1", idEnfant = "c1"),
        plafondDEssais = 2,
        montrerLeChrono = false,
        questions = List(total) { index ->
            QuestionDeLaSerie(
                question = question("q" + (index + 1)),
                essais = 0,
                correcte = false,
                sautee = false,
                reglee = index < reglees,
            )
        },
        nombreDeReglees = reglees,
        idDeLaQuestionEnCours = "q" + (reglees + 1),
    )

    private fun ecran(
        etat: EtatDeSerie,
        onRepondre: (String, String) -> Unit = { _, _ -> },
        onContinuer: () -> Unit = {},
        onTerminer: () -> Unit = {},
        onRetour: () -> Unit = {},
    ) {
        poser {
            SerieEcran(
                etat = etat,
                onRepondre = onRepondre,
                onContinuer = onContinuer,
                onTerminer = onTerminer,
                onRetourAccueil = onRetour,
            )
        }
    }

    // --------------------------------------------- les cibles tactiles

    /**
     * DEUX CIBLES QUI SE TOUCHENT, C'EST UNE MAUVAISE RÉPONSE VALIDÉE SANS
     * L'AVOIR VOULU.
     *
     * Relevé en recette A5 : quand un libellé passe à la ligne, les réponses
     * se collent. La colonne n'avait AUCUN espacement vertical, et rien ne
     * distinguait une réponse de la suivante — le doigt d'un enfant de huit
     * ans fait sept à dix millimètres.
     *
     * Le test mesure, il ne relit pas : il lit les bornes réelles des deux
     * réponses avec des libellés assez longs pour passer à la ligne.
     */
    @Test
    fun deux_reponses_ne_se_touchent_pas_meme_quand_le_libelle_passe_a_la_ligne() {
        ecran(
            EtatDeSerie(
                etape = EtapeDeSerie.Question(questionAuxLonguesReponses()),
                serie = serie(),
            ),
        )

        val premiere = regle.onNodeWithTag(EtiquettesEnfant.choix("a")).getUnclippedBoundsInRoot()
        val seconde = regle.onNodeWithTag(EtiquettesEnfant.choix("b")).getUnclippedBoundsInRoot()

        val ecart = seconde.top - premiere.bottom
        assertTrue(
            "Les deux réponses doivent être séparées d'au moins " +
                OverLearnSpace.stackXs + " ; mesuré : " + ecart + ".",
            ecart >= OverLearnSpace.stackXs,
        )
    }

    /**
     * LA RÈGLE DE 44 PX DE LA CHARTE, MESURÉE SUR CHAQUE RÉPONSE.
     *
     * Une réponse d'une seule ligne est le pire cas : c'est elle qui peut
     * descendre sous la cible minimale.
     */
    @Test
    fun chaque_reponse_fait_au_moins_la_cible_tactile_minimale() {
        ecran(EtatDeSerie(etape = EtapeDeSerie.Question(question()), serie = serie()))

        listOf("a", "b").forEach { identifiant ->
            val hauteur = regle.onNodeWithTag(EtiquettesEnfant.choix(identifiant))
                .getUnclippedBoundsInRoot()
                .height
            assertTrue(
                "La réponse « " + identifiant + " » doit faire au moins " +
                    OverLearnSize.touchTarget + " de haut ; mesuré : " + hauteur + ".",
                hauteur >= OverLearnSize.touchTarget,
            )
        }
    }

    // ------------------------------------------------------- la question

    @Test
    fun l_explication_n_est_pas_montree_tant_que_la_question_n_est_pas_reglee() {
        // Un essai vient d'échouer, il en reste un : on annonce l'erreur, et
        // SURTOUT PAS l'explication — le second essai ne mesurerait plus rien.
        ecran(
            EtatDeSerie(
                etape = EtapeDeSerie.Question(question(), essaisRestants = 1),
                serie = serie(),
            ),
        )

        regle.onNodeWithTag(EtiquettesEnfant.SERIE_ESSAIS_RESTANTS).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_EXPLICATION).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_BONNE_REPONSE).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_VERDICT).assertDoesNotExist()
    }

    @Test
    fun le_premier_affichage_d_une_question_n_annonce_aucune_erreur() {
        ecran(EtatDeSerie(etape = EtapeDeSerie.Question(question()), serie = serie()))

        regle.onNodeWithTag(EtiquettesEnfant.SERIE_CONSIGNE).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_ESSAIS_RESTANTS).assertDoesNotExist()
    }

    @Test
    fun valider_sans_avoir_coche_envoie_le_choix_vide_et_pas_une_reponse_inventee() {
        var envoye: Pair<String, String>? = null
        ecran(
            EtatDeSerie(etape = EtapeDeSerie.Question(question()), serie = serie()),
            onRepondre = { q, c -> envoye = q to c },
        )

        regle.onNodeWithTag(EtiquettesEnfant.SERIE_VALIDER).performClick()
        // L'écran ne choisit à la place de personne : c'est le modèle qui
        // refuse un choix vide, avec son message.
        assertEquals("q1" to "", envoye)
    }

    @Test
    fun le_choix_coche_part_a_la_question_et_le_modele_le_recoit() {
        var envoye: Pair<String, String>? = null
        ecran(
            EtatDeSerie(etape = EtapeDeSerie.Question(question()), serie = serie()),
            onRepondre = { q, c -> envoye = q to c },
        )

        regle.onNodeWithTag(EtiquettesEnfant.choix("b")).performClick()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_VALIDER).performClick()
        assertEquals("q1" to "b", envoye)
    }

    @Test
    fun le_compteur_dit_la_question_en_cours_sur_les_questions_montrables() {
        ecran(
            EtatDeSerie(
                etape = EtapeDeSerie.Question(question("q2")),
                serie = serie(reglees = 1, total = 2),
            ),
        )
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_COMPTEUR).assertIsDisplayed()
    }

    @Test
    fun terminer_est_offert_pendant_la_serie() {
        // Arrêter en cours de route doit mener au même écran de fin : le bouton
        // existe donc sur chaque question.
        var termine = false
        ecran(
            EtatDeSerie(etape = EtapeDeSerie.Question(question()), serie = serie()),
            onTerminer = { termine = true },
        )
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_TERMINER).performClick()
        assertTrue(termine)
    }

    // ------------------------------------------- le retour sur la réponse

    @Test
    fun une_question_reglee_montre_le_verdict_la_bonne_reponse_puis_l_explication() {
        ecran(
            EtatDeSerie(
                etape = EtapeDeSerie.Retour(
                    question = question(),
                    reussie = false,
                    bonneReponse = "Elle hésite",
                    encoreUneQuestion = true,
                ),
                serie = serie(reglees = 1),
            ),
        )

        regle.onNodeWithTag(EtiquettesEnfant.SERIE_VERDICT).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_BONNE_REPONSE).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_EXPLICATION).assertIsDisplayed()
    }

    @Test
    fun une_bonne_reponse_absente_est_un_cas_normal_et_non_une_erreur() {
        // `settled_exercise_answer` a rendu `null` : la base a refusé de dire,
        // et l'écran n'a rien à afficher — mais il s'affiche.
        ecran(
            EtatDeSerie(
                etape = EtapeDeSerie.Retour(
                    question = question(),
                    reussie = true,
                    bonneReponse = null,
                    encoreUneQuestion = false,
                ),
                serie = serie(reglees = 2),
            ),
        )

        regle.onNodeWithTag(EtiquettesEnfant.SERIE_VERDICT).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_BONNE_REPONSE).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_EXPLICATION).assertIsDisplayed()
    }

    @Test
    fun le_verdict_est_ecrit_et_pas_seulement_colore() {
        // JAMAIS LA COULEUR SEULE : c'est la phrase que le lecteur d'écran
        // annonce, et c'est elle qu'un enfant daltonien lit.
        ecran(
            EtatDeSerie(
                etape = EtapeDeSerie.Retour(question(), reussie = true, null, true),
                serie = serie(reglees = 1),
            ),
        )

        val verdict = regle.onNodeWithTag(EtiquettesEnfant.SERIE_VERDICT)
            .fetchSemanticsNode()
            .config.getOrNull(SemanticsProperties.Text)?.joinToString("").orEmpty()
        assertTrue("Le verdict est vide : " + verdict, verdict.isNotBlank())
    }

    // ------------------------------------------------------ la fin de série

    @Test
    fun la_fin_de_serie_affiche_le_score_de_la_base() {
        ecran(
            EtatDeSerie(
                etape = EtapeDeSerie.Finie(
                    chiffres = ChiffresDeLEnfant(questionsCommencees = 2, solved = 2),
                    positionnement = false,
                ),
                serie = serie(reglees = 2),
            ),
        )

        regle.onNodeWithTag(EtiquettesEnfant.SERIE_FIN).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_SCORE).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_FELICITATIONS).assertIsDisplayed()
        // Un entraînement ne dit rien du niveau : cette phrase est celle du
        // positionnement.
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_POSITIONNEMENT_SANS_EFFET)
            .assertDoesNotExist()
    }

    @Test
    fun la_fin_d_un_positionnement_dit_que_le_niveau_ne_change_pas() {
        ecran(
            EtatDeSerie(
                etape = EtapeDeSerie.Finie(
                    chiffres = ChiffresDeLEnfant(questionsCommencees = 3, solved = 1),
                    positionnement = true,
                ),
                serie = serie(reglees = 3),
            ),
        )
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_POSITIONNEMENT_SANS_EFFET)
            .assertIsDisplayed()
    }

    @Test
    fun une_serie_echouee_laisse_un_chemin_vers_l_accueil() {
        // Un enfant ne reste pas bloqué devant un refus.
        var retour = false
        ecran(
            EtatDeSerie(etape = EtapeDeSerie.Echec("error.notFound")),
            onRetour = { retour = true },
        )
        regle.onNodeWithTag(EtiquettesEnfant.ERREUR).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.SERIE_RETOUR_ACCUEIL).performClick()
        assertTrue(retour)
    }

    // ------------------------------------------------ rien en dur à l'écran

    @Test
    fun aucun_texte_d_interface_n_est_ecrit_en_dur() {
        ecran(
            EtatDeSerie(
                etape = EtapeDeSerie.Question(question(), essaisRestants = 1),
                serie = serie(),
            ),
        )

        // Ce qui vient de `ui_strings` s'écrit `[[clé]]`. Le reste vient de la
        // BASE — la consigne et les réponses de l'exercice.
        val duContenu = listOf("Que fait Lina ?", "Elle hésite", "Elle part")
        val enDur = regle.onAllNodes(hasText("[[", substring = true).not())
            .fetchSemanticsNodes()
            .mapNotNull { noeud ->
                noeud.config.getOrNull(SemanticsProperties.Text)
                    ?.joinToString("")
                    ?.takeIf { it.isNotBlank() && !it.startsWith("[[") && it !in duContenu }
            }
        assertTrue("Textes écrits en dur : " + enDur, enDur.isEmpty())
    }
}
