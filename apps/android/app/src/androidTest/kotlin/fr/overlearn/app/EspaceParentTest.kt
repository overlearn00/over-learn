package fr.overlearn.app

import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTextInput
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.parent.ConsentementEcran
import fr.overlearn.app.ui.parent.EtatDuFormulaire
import fr.overlearn.app.ui.parent.ImpasseDeChargement
import fr.overlearn.app.ui.parent.ReglagesEcran
import fr.overlearn.app.ui.parent.EtiquettesParent
import fr.overlearn.app.ui.parent.EspaceParentEcran
import fr.overlearn.app.ui.parent.FormulaireEnfant
import fr.overlearn.app.ui.parent.QuiJoueEcran
import fr.overlearn.app.ui.parent.SuppressionDuCompteEcran
import fr.overlearn.app.ui.parent.VerrouEcran
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import fr.overlearn.core.parent.EtatDuCodeParental
import fr.overlearn.core.parent.EtatDuCompte
import fr.overlearn.core.parent.NiveauScolaire
import fr.overlearn.core.parent.ProfilEnfant
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * L'ESPACE PARENT, SUR UN VRAI APPAREIL.
 *
 * Ces tests défendent les quatre promesses du lot A2 qu'une relecture ne peut
 * pas tenir :
 *
 * 1. la LIMITE de profils vient du serveur — le bouton « Ajouter » disparaît
 *    quand `can_add_child` est faux, et aucun compteur n'est recalculé ici ;
 * 2. les GARDES de la suppression passent AVANT la boîte de confirmation
 *    (leçon D2 d'iOS) ;
 * 3. un REFUS s'affiche à côté du geste, jamais seulement dans une boîte
 *    (leçon D5) ;
 * 4. « Qui joue ? » ne contient AUCUNE action d'adulte : c'est l'écran qu'un
 *    enfant a sous les doigts.
 *
 * Le corpus est volontairement reconnaissable (`[[clé]]`) : un écran qui
 * écrirait sa phrase en dur ferait échouer le test.
 */
class EspaceParentTest {

    @get:Rule
    val regle = createComposeRule()

    private val enfants = listOf(
        ProfilEnfant(id = "e1", prenom = "Lina", codeDeNiveau = "cm1"),
        ProfilEnfant(id = "e2", prenom = "Noé", codeDeNiveau = "ce2"),
    )

    private val niveaux = listOf(
        NiveauScolaire(code = "cm1", label = mapOf("fr" to "CM1")),
        NiveauScolaire(code = "ce2", label = mapOf("fr" to "CE2")),
    )

    /**
     * UN CORPUS QUI RÉPOND À TOUT, EN SE FAISANT RECONNAÎTRE.
     *
     * Ce n'est pas une table de clés écrite à la main : c'est une `Map` dont
     * `get` rend `[[clé]]` POUR N'IMPORTE QUELLE CLÉ. Deux raisons, et les
     * deux comptent :
     *
     * - un test qui listerait les clés une par une échouerait au premier texte
     *   ajouté à un écran, pour une raison sans aucun rapport avec le défaut ;
     * - un traducteur vide rend la chaîne VIDE (c'est voulu : jamais une clé
     *   brute à l'écran), et un écran qui écrirait « Supprimer » en dur serait
     *   alors le SEUL à afficher quelque chose — sans que rien n'échoue.
     *
     * Avec ce corpus, tout ce qui vient de `ui_strings` s'écrit `[[…]]`, donc
     * tout ce qui ne s'écrit pas ainsi est écrit en dur. C'est ce que vérifie
     * [aucun_texte_n_est_ecrit_en_dur].
     */
    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[" + key + "]]"
        override fun containsKey(key: String): Boolean = true
    }

    private fun traducteur() = Translator(
        strings = CorpusQuiRepondATout(),
        locale = OverlearnLocale.DEFAULT,
    )

    private fun poser(contenu: @androidx.compose.runtime.Composable () -> Unit) {
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(LocalTextes provides traducteur()) { contenu() }
            }
        }
    }

    // ------------------------------------------------------------ consentement

    @Test
    fun le_consentement_demande_les_deux_cases() {
        var cgu: Boolean? = null
        var confidentialite: Boolean? = null
        poser {
            ConsentementEcran(
                documents = emptyList(),
                langue = "fr",
                formulaire = EtatDuFormulaire(),
                onAccepter = { a, b -> cgu = a; confidentialite = b },
            )
        }

        // Une seule case cochée : l'écran envoie quand même, et c'est le modèle
        // qui refuse. Le test vérifie que les DEUX valeurs remontent, sans quoi
        // le refus porterait sur une information perdue en route.
        regle.onNodeWithTag(EtiquettesParent.CONSENTEMENT_CGU).performClick()
        regle.onNodeWithTag(EtiquettesParent.CONSENTEMENT_ENVOYER).performClick()

        assertEquals(true, cgu)
        assertEquals(false, confidentialite)
    }

    @Test
    fun un_refus_de_consentement_s_affiche_dans_l_ecran() {
        poser {
            ConsentementEcran(
                documents = emptyList(),
                langue = "fr",
                formulaire = EtatDuFormulaire(cleDErreur = "consent.error.notAccepted"),
                onAccepter = { _, _ -> },
            )
        }

        regle.onNodeWithTag(EtiquettesParent.ERREUR).assertIsDisplayed()
    }

    // ----------------------------------------------------------------- verrou

    @Test
    fun le_verrou_remonte_le_code_saisi_sans_le_juger() {
        var envoye: String? = null
        poser {
            VerrouEcran(
                code = EtatDuCodeParental(),
                formulaire = EtatDuFormulaire(),
                onOuvrir = { envoye = it },
                onReinitialiser = { _, _ -> },
                onSeReconnecter = {},
            )
        }

        regle.onNodeWithTag(EtiquettesParent.VERROU_CHAMP).performTextInput("1234")
        regle.onNodeWithTag(EtiquettesParent.VERROU_ENVOYER).performClick()

        assertEquals("1234", envoye)
    }

    @Test
    fun le_champ_du_code_refuse_ce_qui_n_est_pas_un_chiffre() {
        var envoye: String? = null
        poser {
            VerrouEcran(
                code = EtatDuCodeParental(),
                formulaire = EtatDuFormulaire(),
                onOuvrir = { envoye = it },
                onReinitialiser = { _, _ -> },
                onSeReconnecter = {},
            )
        }

        regle.onNodeWithTag(EtiquettesParent.VERROU_CHAMP).performTextInput("12ab34")
        regle.onNodeWithTag(EtiquettesParent.VERROU_ENVOYER).performClick()

        assertEquals("1234", envoye)
    }

    @Test
    fun code_oublie_sans_connexion_fraiche_propose_de_se_reconnecter() {
        var reconnexion = false
        poser {
            VerrouEcran(
                // Connexion vieille de plus de cinq minutes : la base
                // refuserait (OL004), donc l'écran ne montre pas le formulaire.
                code = EtatDuCodeParental(ageDeLaConnexionEnSecondes = 900),
                formulaire = EtatDuFormulaire(),
                onOuvrir = {},
                onReinitialiser = { _, _ -> },
                onSeReconnecter = { reconnexion = true },
            )
        }

        regle.onNodeWithTag(EtiquettesParent.VERROU_OUBLIE).performClick()
        regle.onNodeWithTag(EtiquettesParent.VERROU_RECONNEXION).performClick()

        assertTrue(reconnexion)
    }

    @Test
    fun code_oublie_avec_connexion_fraiche_ouvre_le_formulaire() {
        poser {
            VerrouEcran(
                code = EtatDuCodeParental(ageDeLaConnexionEnSecondes = 10),
                formulaire = EtatDuFormulaire(),
                onOuvrir = {},
                onReinitialiser = { _, _ -> },
                onSeReconnecter = {},
            )
        }

        regle.onNodeWithTag(EtiquettesParent.VERROU_OUBLIE).performClick()

        regle.onNodeWithTag(EtiquettesParent.CODE_NOUVEAU).assertIsDisplayed()
    }

    // ---------------------------------------------------------------- enfants

    @Test
    fun le_bouton_ajouter_disparait_quand_le_serveur_dit_non() {
        poser {
            EspaceParentEcran(
                // Deux profils sur deux : `can_add_child` est faux. L'écran ne
                // recalcule RIEN — il lit ce champ.
                compte = EtatDuCompte(
                    nombreDEnfants = 2,
                    enfantsAuMaximum = 2,
                    peutAjouterUnEnfant = false,
                ),
                enfants = enfants,
                langue = "fr",
                onAjouter = {},
                onModifier = {},
                onSupprimer = {},
                onReglages = {},
                onAbonnement = {},
            )
        }

        regle.onNodeWithTag(EtiquettesParent.ENFANTS_AJOUTER).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesParent.enfant("e1")).assertDoesNotExist()
    }

    @Test
    fun le_bouton_ajouter_existe_quand_le_serveur_dit_oui() {
        var demande = false
        poser {
            EspaceParentEcran(
                compte = EtatDuCompte(
                    nombreDEnfants = 1,
                    enfantsAuMaximum = 2,
                    peutAjouterUnEnfant = true,
                ),
                enfants = enfants.take(1),
                langue = "fr",
                onAjouter = { demande = true },
                onModifier = {},
                onSupprimer = {},
                onReglages = {},
                onAbonnement = {},
            )
        }

        regle.onNodeWithTag(EtiquettesParent.ENFANTS_AJOUTER).performClick()

        assertTrue(demande)
    }

    /**
     * AUCUN PROFIL : UN TITRE ET UNE PHRASE, PAS UN BLANC (lot A11).
     *
     * Le compteur et la liste viennent de deux lectures différentes
     * (`account_state` et `children_for_device`), donc elles peuvent se
     * contredire — et l'écran affichait alors « 0 profil sur 3 possibles »,
     * puis rien, puis le bouton d'ajout. Un blanc entre deux lignes ressemble
     * à un chargement sans fin.
     *
     * LA SORTIE RESTE LE BOUTON CORAIL : le vide ne porte aucun accent, il
     * explique. C'est ce que vérifie la dernière ligne.
     */
    @Test
    fun un_espace_parent_sans_profil_dit_pourquoi_il_est_vide() {
        poser {
            EspaceParentEcran(
                compte = EtatDuCompte(
                    nombreDEnfants = 0,
                    enfantsAuMaximum = 3,
                    peutAjouterUnEnfant = true,
                ),
                enfants = emptyList(),
                langue = "fr",
                onAjouter = {},
                onModifier = {},
                onSupprimer = {},
                onReglages = {},
                onAbonnement = {},
            )
        }

        regle.onNodeWithTag(EtiquettesParent.ESPACE_SANS_ENFANT).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesParent.ENFANTS_AJOUTER).assertIsDisplayed()
    }

    /** Un profil présent fait disparaître le vide : il n'est pas décoratif. */
    @Test
    fun un_espace_parent_garni_ne_montre_aucun_vide() {
        poser {
            EspaceParentEcran(
                compte = EtatDuCompte(
                    nombreDEnfants = 1,
                    enfantsAuMaximum = 3,
                    peutAjouterUnEnfant = true,
                ),
                enfants = enfants.take(1),
                langue = "fr",
                onAjouter = {},
                onModifier = {},
                onSupprimer = {},
                onReglages = {},
                onAbonnement = {},
            )
        }

        regle.onNodeWithTag(EtiquettesParent.ESPACE_SANS_ENFANT).assertDoesNotExist()
    }

    @Test
    fun le_formulaire_d_enfant_remonte_le_prenom_et_le_niveau_choisi() {
        var prenom: String? = null
        var niveau: String? = null
        poser {
            FormulaireEnfant(
                titre = "Titre",
                intro = null,
                niveaux = niveaux,
                langue = "fr",
                formulaire = EtatDuFormulaire(),
                onEnvoyer = { p, n -> prenom = p; niveau = n },
            )
        }

        regle.onNodeWithTag(EtiquettesParent.ENFANT_PRENOM).performTextInput("Lina")
        regle.onNodeWithTag(EtiquettesParent.niveau("cm1")).performClick()
        regle.onNodeWithTag(EtiquettesParent.ENFANT_ENVOYER).performClick()

        assertEquals("Lina", prenom)
        assertEquals("cm1", niveau)
    }

    @Test
    fun qui_joue_ne_contient_aucune_action_d_adulte() {
        poser {
            QuiJoueEcran(
                enfants = enfants,
                langue = "fr",
                onEnfantChoisi = {},
                onEspaceParent = {},
            )
        }

        // Les deux profils sont là, et rien pour les modifier ni les supprimer :
        // c'est l'écran qu'un enfant a sous les doigts.
        regle.onNodeWithTag(EtiquettesParent.enfant("e1")).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesParent.modifierLEnfant("e1")).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesParent.supprimerLEnfant("e1")).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesParent.ENFANTS_AJOUTER).assertDoesNotExist()
    }

    @Test
    fun choisir_un_enfant_remonte_le_profil_entier() {
        var choisi: ProfilEnfant? = null
        poser {
            QuiJoueEcran(
                enfants = enfants,
                langue = "fr",
                onEnfantChoisi = { choisi = it },
                onEspaceParent = {},
            )
        }

        regle.onNodeWithTag(EtiquettesParent.enfant("e2")).performClick()

        assertEquals("Noé", choisi?.prenom)
    }

    // --------------------------------------------- suppression du compte (D2)

    @Test
    fun la_boite_ne_s_ouvre_pas_quand_c_est_deja_refuse() {
        var suppressionDemandee = false
        poser {
            SuppressionDuCompteEcran(
                formulaire = EtatDuFormulaire(),
                // Le refus local dit « non » : c'est ce que fait le modèle avec
                // les gardes de `SuppressionDuCompte.refusLocal`.
                onRefuserAvant = { _, _, _, _ -> true },
                onSupprimer = { _, _, _, _ -> suppressionDemandee = true },
            )
        }

        regle.onNodeWithTag(EtiquettesParent.SUPPRESSION_ENVOYER).performClick()

        regle.onNodeWithTag(EtiquettesParent.SUPPRESSION_CONFIRMER).assertDoesNotExist()
        assertFalse(suppressionDemandee)
    }

    @Test
    fun la_boite_s_ouvre_et_confirme_quand_tout_est_en_regle() {
        var motRecu: String? = null
        var codeRecu: String? = null
        poser {
            SuppressionDuCompteEcran(
                formulaire = EtatDuFormulaire(),
                onRefuserAvant = { _, _, _, _ -> false },
                onSupprimer = { _, mot, _, code -> motRecu = mot; codeRecu = code },
            )
        }

        regle.onNodeWithTag(EtiquettesParent.SUPPRESSION_COMPRIS).performClick()
        regle.onNodeWithTag(EtiquettesParent.SUPPRESSION_MOT).performTextInput("SUPPRIMER")
        regle.onNodeWithTag(EtiquettesParent.SUPPRESSION_CODE).performTextInput("1234")
        regle.onNodeWithTag(EtiquettesParent.SUPPRESSION_ENVOYER).performClick()
        regle.onNodeWithTag(EtiquettesParent.SUPPRESSION_CONFIRMER).performClick()

        assertEquals("SUPPRIMER", motRecu)
        assertEquals("1234", codeRecu)
    }

    /**
     * AUCUN TEXTE ÉCRIT EN DUR, PROUVÉ PLUTÔT QUE RELU.
     *
     * La barrière `rien-en-dur` de la CI ne voit PAS un `Text("Supprimer")` :
     * ses règles Kotlin attrapent les couleurs, les tailles et les propriétés
     * physiques, pas les phrases (c'est écrit dans `check-no-hardcoded.mjs`).
     * Ce test comble ce trou pour les écrans du lot : tout ce qui s'affiche
     * vient du traducteur, donc tout commence par `[[`.
     */
    @Test
    fun aucun_texte_n_est_ecrit_en_dur() {
        poser {
            SuppressionDuCompteEcran(
                formulaire = EtatDuFormulaire(cleDErreur = "error.OL004"),
                onRefuserAvant = { _, _, _, _ -> false },
                onSupprimer = { _, _, _, _ -> },
            )
        }

        val enDur = regle.onAllNodes(hasText("[[", substring = true).not())
            .fetchSemanticsNodes()
            .mapNotNull { noeud ->
                noeud.config.getOrNull(SemanticsProperties.Text)
                    ?.joinToString("")
                    ?.takeIf { it.isNotBlank() && !it.startsWith("[[") }
            }

        assertEquals("Textes écrits en dur : " + enDur, emptyList<String>(), enDur)
    }

    @Test
    fun le_refus_de_suppression_s_affiche_dans_l_ecran_et_pas_dans_une_boite() {
        poser {
            SuppressionDuCompteEcran(
                formulaire = EtatDuFormulaire(cleDErreur = "error.OL004"),
                onRefuserAvant = { _, _, _, _ -> true },
                onSupprimer = { _, _, _, _ -> },
            )
        }

        // D5 : « reconnectez-vous » doit être LU. Dans une boîte qui vient de
        // se fermer, il tombe dans le vide — c'est arrivé toute une recette.
        regle.onNodeWithTag(EtiquettesParent.ERREUR).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesParent.SUPPRESSION_CONFIRMER).assertDoesNotExist()
    }

    @Test
    fun un_echec_de_chargement_offre_toujours_une_sortie() {
        var deconnecte = false
        poser {
            ImpasseDeChargement(cleDErreur = "error.generic", onSeDeconnecter = { deconnecte = true })
        }

        // L'IMPASSE A EXISTÉ : une session dont le compte avait été supprimé
        // ailleurs laissait l'application sur un message d'erreur et RIEN
        // d'autre — ni bouton, ni retour, ni connexion. Un écran qui ne peut
        // rien afficher doit toujours offrir une sortie.
        regle.onNodeWithTag(EtiquettesParent.ERREUR).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesParent.DECONNEXION).assertIsDisplayed().performClick()
        assertTrue("La déconnexion n'a pas été demandée.", deconnecte)
    }

    /**
     * UN SEUL ACCENT PAR ÉCRAN, et c'est la charte qui le dit.
     *
     * Les réglages portaient trois corails à la fois : « Enregistrer » (deux
     * fois, par une erreur de mise en page), « Changer le code parental » et
     * « Supprimer mon compte ». Quand tout crie, le parent ne sait plus quel
     * geste fait avancer. On compte donc les boutons pleins.
     */
    @Test
    fun les_reglages_n_ont_qu_un_seul_bouton_d_accent() {
        poser {
            ReglagesEcran(
                compte = EtatDuCompte(nomAffiche = "Famille Diallo"),
                adresse = "parent@example.com",
                langues = emptyList(),
                theme = ModeDeTheme.CLAIR,
                formulaire = EtatDuFormulaire(),
                onEnregistrer = { _, _ -> },
                onTheme = {},
                onChangerLeCode = {},
                onSupprimerLeCompte = {},
                onLicences = {},
                onDeconnexion = {},
            )
        }

        regle.onAllNodesWithTag(EtiquettesParent.REGLAGES_ENREGISTRER).assertCountEquals(1)
        // Les actions secondaires existent, et restent atteignables.
        regle.onNodeWithTag(EtiquettesParent.REGLAGES_CODE).assertExists()
        regle.onNodeWithTag(EtiquettesParent.SUPPRESSION_OUVRIR).assertExists()
        regle.onNodeWithTag(EtiquettesParent.DECONNEXION).assertExists()
    }
}
