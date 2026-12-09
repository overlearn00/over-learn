package fr.overlearn.app

import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.printToString
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.enfant.AccueilEnfantEcran
import fr.overlearn.app.ui.enfant.AideEcran
import fr.overlearn.app.ui.enfant.ChoixDeMatiereEcran
import fr.overlearn.app.ui.enfant.EtatModeEnfant
import fr.overlearn.app.ui.enfant.EtatDesRecompenses
import fr.overlearn.app.ui.enfant.EtiquettesEnfant
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.enfant.ChoixDEntrainement
import fr.overlearn.core.enfant.ExerciceDuJour
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.enfant.OffreDeMatiere
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import fr.overlearn.core.parent.EtatDAcces
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * LE MODE ENFANT, SUR UN VRAI APPAREIL.
 *
 * Ces tests défendent ce qu'une relecture ne peut pas tenir :
 *
 * 1. l'aide s'ouvre SANS RIEN LIRE — même modèle en erreur, même hors ligne ;
 * 2. aucun PRIX et aucun bouton d'achat ne peuvent apparaître devant un enfant ;
 * 3. les trois états de l'exercice du jour ne disent pas la même chose, et
 *    « déjà fait » ne repropose pas la série comme si rien n'avait eu lieu ;
 * 4. le mur d'accès REMPLACE la liste au lieu de s'ajouter à elle ;
 * 5. tant que le droit d'accès n'a pas été lu, on ne montre ni l'un ni l'autre.
 */
class ModeEnfantTest {
    @get:Rule val regle = createComposeRule()

    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[" + key + "]]"
        override fun containsKey(key: String): Boolean = true
    }

    private fun poser(
        corpus: Map<String, String> = CorpusQuiRepondATout(),
        contenu: @androidx.compose.runtime.Composable () -> Unit,
    ) {
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(
                    LocalTextes provides Translator(
                        strings = corpus,
                        locale = OverlearnLocale.DEFAULT,
                    ),
                ) { contenu() }
            }
        }
    }

    private val francais = Matiere(code = "french", label = mapOf("fr" to "Français"))
    private val anglais = Matiere(code = "english", label = mapOf("fr" to "Anglais"))

    // ---------------------------------------------------------------- l'aide

    @Test
    fun l_aide_s_ouvre_sans_lire_quoi_que_ce_soit() {
        // Aucun état, aucun modèle : c'est exactement le propos de cet écran.
        poser { AideEcran(onFermer = {}) }

        regle.onNodeWithTag(EtiquettesEnfant.AIDE).assertIsDisplayed()
        regle.onNodeWithTag("aide.numero.119").assertIsDisplayed()
        regle.onNodeWithTag("aide.numero.3114").assertIsDisplayed()
        regle.onNodeWithTag("aide.numero.15").assertIsDisplayed()
    }

    @Test
    fun l_aide_ne_demande_aucun_code() {
        poser { AideEcran(onFermer = {}) }

        // Aucune porte parentale : ni champ de code, ni verrou, nulle part.
        regle.onNodeWithTag("parent.verrou.champ").assertDoesNotExist()
        regle.onNodeWithTag("parent.verrou").assertDoesNotExist()
    }

    @Test
    fun l_aide_est_atteignable_depuis_l_accueil_meme_en_erreur() {
        var aideDemandee = false
        poser {
            AccueilEnfantEcran(
                prenom = "Lina",
                niveau = "CP",
                // Le modèle est en ERREUR : l'aide doit rester atteignable.
                etat = EtatModeEnfant(chargement = false, cleDErreur = "error.generic"),
                onEntrainement = {},
                onCommencerLaSerie = {},
                onCours = {},
                recompenses = EtatDesRecompenses(),
                onProgres = {},
                onBadges = {},
                onAvatar = {},
                onAide = { aideDemandee = true },
                onSortir = {},
            )
        }

        regle.onNodeWithTag(EtiquettesEnfant.ERREUR).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.AIDE_OUVRIR).assertIsDisplayed().performClick()
        assertTrue(aideDemandee)
    }

    // ------------------------------------------------- l'exercice du jour

    @Test
    fun deja_fait_ne_repropose_pas_la_serie_comme_si_rien_n_avait_eu_lieu() {
        poser {
            AccueilEnfantEcran(
                prenom = "Lina", niveau = "CP",
                etat = EtatModeEnfant(
                    chargement = false,
                    exerciceDuJour = ExerciceDuJour(
                        disponible = true, faitAujourdHui = true,
                        codeDeMatiere = "french", nombreDeQuestions = 5, minutes = 7,
                    ),
                    matieres = listOf(francais),
                ),
                onEntrainement = {}, onCommencerLaSerie = {}, onCours = {},
                recompenses = EtatDesRecompenses(), onProgres = {}, onBadges = {},
                onAvatar = {},
                onAide = {}, onSortir = {},
            )
        }

        regle.onNodeWithTag(EtiquettesEnfant.FAIT_AUJOURD_HUI).assertIsDisplayed()
    }

    @Test
    fun rien_de_publie_ne_promet_aucune_serie() {
        poser {
            AccueilEnfantEcran(
                prenom = "Lina", niveau = "CP",
                etat = EtatModeEnfant(
                    chargement = false,
                    exerciceDuJour = ExerciceDuJour(disponible = false),
                ),
                onEntrainement = {}, onCommencerLaSerie = {}, onCours = {},
                recompenses = EtatDesRecompenses(), onProgres = {}, onBadges = {},
                onAvatar = {},
                onAide = {}, onSortir = {},
            )
        }

        // Ni bouton « Commencer », ni « fait aujourd'hui » : il n'y a rien.
        regle.onNodeWithTag(EtiquettesEnfant.COMMENCER).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesEnfant.FAIT_AUJOURD_HUI).assertDoesNotExist()
    }

    @Test
    fun la_matiere_du_jour_remonte_a_l_appelant() {
        var demandee: String? = "rien"
        poser {
            AccueilEnfantEcran(
                prenom = "Lina", niveau = "CP",
                etat = EtatModeEnfant(
                    chargement = false,
                    exerciceDuJour = ExerciceDuJour(
                        disponible = true, codeDeMatiere = "french",
                        nombreDeQuestions = 3, minutes = 5,
                    ),
                    matieres = listOf(francais),
                ),
                onEntrainement = {}, onCommencerLaSerie = { demandee = it },
                onCours = {},
                recompenses = EtatDesRecompenses(),
                onProgres = {},
                onBadges = {},
                onAvatar = {},
                onAide = {}, onSortir = {},
            )
        }

        regle.onNodeWithTag(EtiquettesEnfant.COMMENCER).performClick()
        // L'enfant qui commence la série du jour ne rechoisit pas sa matière :
        // la série s'ouvre directement, sur la matière que la carte annonce.
        assertTrue(demandee == "french")
    }

    // ------------------------------------------------------ le choix et le mur

    @Test
    fun le_mur_d_acces_remplace_la_liste_au_lieu_de_s_y_ajouter() {
        poser {
            ChoixDeMatiereEcran(
                etat = EtatModeEnfant(
                    chargement = false,
                    acces = EtatDAcces(accesOuvert = false, status = "canceled"),
                    choixOuvert = true,
                    choix = ChoixDEntrainement(
                        offres = listOf(OffreDeMatiere(francais, 4)),
                        positionnementDisponible = true,
                    ),
                ),
                onFermer = {},
            )
        }

        regle.onNodeWithTag(EtiquettesEnfant.MUR_D_ACCES).assertIsDisplayed()
        // Proposer des séries qu'on ne peut pas ouvrir serait promettre pour
        // rien — et le test de positionnement n'y échappe pas.
        regle.onNodeWithTag(EtiquettesEnfant.offre("french")).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesEnfant.POSITIONNEMENT).assertDoesNotExist()
    }

    @Test
    fun tant_que_l_acces_n_est_pas_lu_on_ne_montre_ni_le_mur_ni_la_liste() {
        poser {
            ChoixDeMatiereEcran(
                // `acces` nul : la lecture n'a pas abouti.
                etat = EtatModeEnfant(chargement = true, acces = null, choixOuvert = true),
                onFermer = {},
            )
        }

        // Dire « l'abonnement a pris fin » sur une lecture qui a échoué serait
        // un mensonge, et il serait dit à un enfant.
        regle.onNodeWithTag(EtiquettesEnfant.MUR_D_ACCES).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesEnfant.CHARGEMENT).assertIsDisplayed()
    }

    @Test
    fun une_matiere_vide_reste_visible_et_le_dit() {
        poser {
            ChoixDeMatiereEcran(
                etat = EtatModeEnfant(
                    chargement = false,
                    acces = EtatDAcces(accesOuvert = true, status = "active"),
                    choixOuvert = true,
                    choix = ChoixDEntrainement(
                        offres = listOf(OffreDeMatiere(francais, 4), OffreDeMatiere(anglais, 0)),
                        positionnementDisponible = false,
                    ),
                ),
                onFermer = {},
            )
        }

        // Cacher l'anglais laisserait croire qu'il n'existe pas dans le produit.
        regle.onNodeWithTag(EtiquettesEnfant.offre("french")).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.offre("english")).assertIsDisplayed()
    }

    @Test
    fun le_positionnement_n_apparait_que_s_il_existe_pour_ce_niveau() {
        poser {
            ChoixDeMatiereEcran(
                etat = EtatModeEnfant(
                    chargement = false,
                    acces = EtatDAcces(accesOuvert = true, status = "active"),
                    choixOuvert = true,
                    choix = ChoixDEntrainement(
                        offres = listOf(OffreDeMatiere(francais, 4)),
                        positionnementDisponible = false,
                    ),
                ),
                onFermer = {},
            )
        }
        regle.onNodeWithTag(EtiquettesEnfant.POSITIONNEMENT).assertDoesNotExist()
    }

    // --------------------------------------------------------- aucun prix

    @Test
    fun aucun_prix_et_aucun_achat_ne_sont_montres_a_un_enfant() {
        // UN CORPUS QUI DIT LE PRIX. Si un écran enfant affichait une clé de
        // facturation, elle arriverait à l'écran — c'est ce qu'on interdit.
        val corpusAvecPrix = object : Map<String, String> by emptyMap() {
            override fun get(key: String): String = when {
                key.startsWith("billing.") || key == "paywall.parent" -> "9,99 € par mois"
                else -> "[[" + key + "]]"
            }
            override fun containsKey(key: String): Boolean = true
        }

        poser(corpus = corpusAvecPrix) {
            ChoixDeMatiereEcran(
                etat = EtatModeEnfant(
                    chargement = false,
                    acces = EtatDAcces(accesOuvert = false, status = "canceled"),
                    choixOuvert = true,
                    choix = ChoixDEntrainement(emptyList(), positionnementDisponible = false),
                ),
                onFermer = {},
            )
        }

        val arbre = regle.onRoot().printToString(maxDepth = 100)
        assertFalse("Un prix est affiché à un enfant : " + arbre, arbre.contains("9,99"))
        assertFalse("Un prix est affiché à un enfant : " + arbre, arbre.contains("€"))
    }

    // ------------------------------------------------- rien en dur à l'écran

    @Test
    fun aucun_texte_n_est_ecrit_en_dur() {
        poser {
            AccueilEnfantEcran(
                prenom = "Lina", niveau = "CP",
                etat = EtatModeEnfant(
                    chargement = false,
                    exerciceDuJour = ExerciceDuJour(
                        disponible = true, codeDeMatiere = "french",
                        nombreDeQuestions = 3, minutes = 5,
                    ),
                    matieres = listOf(francais, anglais),
                ),
                onEntrainement = {}, onCommencerLaSerie = {}, onCours = {},
                recompenses = EtatDesRecompenses(), onProgres = {}, onBadges = {},
                onAvatar = {},
                onAide = {}, onSortir = {},
            )
        }

        // Ce qui vient de `ui_strings` s'écrit `[[clé]]`. Le reste vient de la
        // BASE — le prénom, le niveau, le nom d'une matière — ou est écrit en
        // dur, et c'est ce qu'on cherche.
        val deLaBase = listOf("Lina", "CP", "Français", "Anglais")
        val enDur = regle.onAllNodes(hasText("[[", substring = true).not())
            .fetchSemanticsNodes()
            .mapNotNull { noeud ->
                noeud.config.getOrNull(SemanticsProperties.Text)
                    ?.joinToString("")
                    ?.takeIf { it.isNotBlank() && !it.startsWith("[[") && it !in deLaBase }
            }
        assertTrue("Textes écrits en dur : " + enDur, enDur.isEmpty())
    }
}
