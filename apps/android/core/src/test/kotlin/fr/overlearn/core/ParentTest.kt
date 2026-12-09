package fr.overlearn.core

import fr.overlearn.core.api.ErrorKeys
import fr.overlearn.core.parent.CodeParental
import fr.overlearn.core.parent.EtatDAcces
import fr.overlearn.core.parent.EtatDuCodeParental
import fr.overlearn.core.parent.EtatDuCompte
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.core.parent.RouteParent
import fr.overlearn.core.parent.SuppressionDuCompte
import fr.overlearn.core.parent.VerdictDuCode
import fr.overlearn.core.parent.traduire
import kotlinx.serialization.json.Json
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/**
 * CE QUE CES TESTS DÉFENDENT.
 *
 * Rien ici ne vérifie une règle métier : les règles sont en SQL. Ce fichier
 * défend les quatre endroits où un client peut trahir le serveur sans que rien
 * ne plante — et ce sont exactement les quatre que le portage iOS a payés :
 *
 * 1. l'ORDRE de l'aiguillage (un compte sans consentement ne doit jamais
 *    atteindre la création d'un profil) ;
 * 2. la lecture d'un STATUT de code parental, où « ce n'est pas `ok` » doit
 *    vouloir dire « refusé », y compris pour un statut inconnu ;
 * 3. les gardes locales de la suppression, dans leur ordre, parce qu'elles
 *    décident de ce que le parent LIT ;
 * 4. le décodage des `jsonb` de la base, champ par champ : un `@SerialName`
 *    mal orthographié ne se voit pas à la compilation et rend une valeur par
 *    défaut parfaitement crédible.
 */
class ParentTest {

    private val json = Json { ignoreUnknownKeys = true }

    // ------------------------------------------------------------ aiguillage

    @Test
    fun `l'equipe sans second facteur passe avant tout le reste`() {
        // Un compte d'équipe qui serait AUSSI en retard de consentement doit
        // lire le message d'équipe : l'administration est web, l'application
        // n'a rien à lui ouvrir.
        val etat = EtatDuCompte(
            equipeSansSecondFacteur = true,
            consentementRequis = true,
            codeParentalRequis = true,
        )
        assertEquals(RouteParent.EQUIPE_SANS_SECOND_FACTEUR, RouteParent.depuis(etat))
    }

    @Test
    fun `le consentement passe avant le code parental et avant les enfants`() {
        val etat = EtatDuCompte(consentementRequis = true, codeParentalRequis = true)
        assertEquals(RouteParent.CONSENTEMENT, RouteParent.depuis(etat))
    }

    @Test
    fun `le code parental passe avant le premier enfant`() {
        val etat = EtatDuCompte(codeParentalRequis = true, nombreDEnfants = 0)
        assertEquals(RouteParent.CHOISIR_LE_CODE, RouteParent.depuis(etat))
    }

    @Test
    fun `un compte en regle sans enfant demande un premier enfant`() {
        assertEquals(RouteParent.PREMIER_ENFANT, RouteParent.depuis(EtatDuCompte()))
    }

    @Test
    fun `un compte en regle avec un enfant ouvre Qui joue`() {
        assertEquals(
            RouteParent.QUI_JOUE,
            RouteParent.depuis(EtatDuCompte(nombreDEnfants = 1)),
        )
    }

    // -------------------------------------------------- statut du code parental

    @Test
    fun `tout statut inconnu est un refus, jamais un succes`() {
        assertEquals(VerdictDuCode.OK, VerdictDuCode.depuisLeStatut("ok"))
        assertEquals(VerdictDuCode.BLOQUE, VerdictDuCode.depuisLeStatut("locked"))
        // Les trois orthographes réelles de la base, plus l'absence de statut
        // et une valeur que personne n'a prévue.
        for (statut in listOf("wrong", "wrong_pin", "wrong_current_pin", "", "ok ", null)) {
            assertEquals(
                VerdictDuCode.FAUX,
                VerdictDuCode.depuisLeStatut(statut),
                "le statut « $statut » doit être lu comme un refus",
            )
        }
    }

    @Test
    fun `le verrou parle avec la phrase deja ecrite`() {
        assertNull(VerdictDuCode.OK.cleDErreur)
        assertEquals("pin.gate.wrong", VerdictDuCode.FAUX.cleDErreur)
        assertEquals("error.OL001", VerdictDuCode.BLOQUE.cleDErreur)
    }

    // ------------------------------------------------------------ saisie du code

    @Test
    fun `le format du code accepte quatre a six chiffres et rien d'autre`() {
        for (bon in listOf("1234", "12345", "123456", "0000")) {
            assertTrue(CodeParental.bienForme(bon), "« $bon » est un code valide")
        }
        for (mauvais in listOf("", "123", "1234567", "12a4", "12 4", "१२३४", "١٢٣٤")) {
            assertFalse(CodeParental.bienForme(mauvais), "« $mauvais » n'est pas un code")
        }
    }

    @Test
    fun `les chiffres non latins sont refuses, parce que la base les refuse`() {
        // `isDigit()` de Kotlin dit vrai pour les chiffres arabes-indiens ; la
        // contrainte SQL, elle, est `^[0-9]{4,6}$`. Un code accepté ici et
        // refusé là-bas ferait compter un essai pour rien.
        assertFalse(CodeParental.bienForme("١٢٣٤"))
        assertEquals("onboarding.pin.format", CodeParental.cleDeFormat("١٢٣٤"))
    }

    @Test
    fun `deux codes differents se disent avant l'envoi`() {
        assertNull(CodeParental.cleDeDesaccord("1234", "1234"))
        assertEquals("onboarding.pin.mismatch", CodeParental.cleDeDesaccord("1234", "4321"))
    }

    // ------------------------------------------------- suppression du compte

    @Test
    fun `les gardes de la suppression gardent leur ordre`() {
        // Sans la case cochée, c'est la case qu'on signale — même si le mot est
        // faux et le code vide. L'ordre EST le message.
        assertEquals(
            "settings.delete.step1",
            SuppressionDuCompte.refusLocal(false, "n'importe quoi", "SUPPRIMER", ""),
        )
        assertEquals(
            "settings.delete.keywordMismatch",
            SuppressionDuCompte.refusLocal(true, "supprimer", "SUPPRIMER", "1234"),
        )
        assertEquals(
            "onboarding.pin.format",
            SuppressionDuCompte.refusLocal(true, "SUPPRIMER", "SUPPRIMER", "12"),
        )
        assertNull(SuppressionDuCompte.refusLocal(true, "SUPPRIMER", "SUPPRIMER", "1234"))
    }

    @Test
    fun `le mot de confirmation tolere les espaces mais pas la casse`() {
        // La base compare le mot tel quel : « supprimer » n'est pas
        // « SUPPRIMER ». Une espace de copier-coller, en revanche, n'apprend
        // rien à personne.
        assertNull(SuppressionDuCompte.refusLocal(true, "  SUPPRIMER  ", "SUPPRIMER", "1234"))
        assertEquals(
            "settings.delete.keywordMismatch",
            SuppressionDuCompte.refusLocal(true, "Supprimer", "SUPPRIMER", "1234"),
        )
    }

    // ------------------------------------------------------------- fraîcheur

    @Test
    fun `la connexion est fraiche jusqu'a trois cents secondes`() {
        assertTrue(EtatDuCodeParental(ageDeLaConnexionEnSecondes = 0).connexionFraiche)
        assertTrue(EtatDuCodeParental(ageDeLaConnexionEnSecondes = 300).connexionFraiche)
        assertFalse(EtatDuCodeParental(ageDeLaConnexionEnSecondes = 301).connexionFraiche)
        // Âge absent : on ne propose PAS le formulaire. Supposer frais ferait
        // écrire un code pour s'entendre refuser par OL004.
        assertFalse(EtatDuCodeParental(ageDeLaConnexionEnSecondes = null).connexionFraiche)
    }

    // --------------------------------------------------------------- décodage

    @Test
    fun `l'etat du compte se decode champ par champ`() {
        val brut = """
            {"display_name":"Famille Diallo","locale":"fr","timezone":"Europe/Paris",
             "is_test_account":true,"needs_consent":false,"terms_version":"2026-01",
             "privacy_version":"2026-02","needs_pin":false,"children_count":2,
             "max_children":2,"can_add_child":false,"staff_role":"editor",
             "staff_needs_mfa":false,"un_champ_que_personne_n_affiche":42}
        """.trimIndent()
        val etat = json.decodeFromString(EtatDuCompte.serializer(), brut)
        assertEquals("Famille Diallo", etat.nomAffiche)
        assertTrue(etat.estUnCompteDeTest)
        assertEquals(2, etat.nombreDEnfants)
        assertEquals(2, etat.enfantsAuMaximum)
        // LA LIMITE VIENT DU SERVEUR. Deux enfants sur deux : `can_add_child`
        // est faux, et l'application n'a rien à recalculer.
        assertFalse(etat.peutAjouterUnEnfant)
        assertEquals("editor", etat.roleDEquipe)
        assertEquals("2026-01", etat.versionDesCgu)
    }

    @Test
    fun `un profil enfant rend son niveau dans la langue du compte`() {
        val brut = """
            {"id":"c1","first_name":"Lina","level_code":"cm1",
             "level_label":{"fr":"CM1","en":"Year 5"}}
        """.trimIndent()
        val enfant = json.decodeFromString(ProfilEnfant.serializer(), brut)
        assertEquals("Lina", enfant.prenom)
        assertEquals("CM1", enfant.niveau("fr"))
        assertEquals("Year 5", enfant.niveau("en"))
        // Langue absente : repli français, jamais le code brut.
        assertEquals("CM1", enfant.niveau("ar"))
    }

    @Test
    fun `sans etiquette, c'est le code qui s'affiche plutot qu'un vide`() {
        val enfant = ProfilEnfant(id = "c1", prenom = "Lina", codeDeNiveau = "cm1")
        assertEquals("cm1", enfant.niveau("fr"))
        assertEquals("", traduire(null, "fr"))
        assertEquals("repli", traduire(mapOf("en" to ""), "en", defaut = "repli"))
    }

    @Test
    fun `l'abonnement ne montre jamais une cle crue`() {
        assertEquals("billing.status.active", EtatDAcces(status = "active").cleDuStatut)
        assertEquals("billing.status.trialing", EtatDAcces(status = "trialing").cleDuStatut)
        // Un statut que Stripe inventerait demain : on dit « aucun abonnement »
        // plutôt que d'écrire « billing.status.paused » à l'écran.
        assertEquals("billing.status.none", EtatDAcces(status = "paused").cleDuStatut)
    }

    @Test
    fun `une ligne cachee par la RLS se dit comme un refus, pas comme une panne`() {
        // PGRST116 : l'écriture a demandé à relire sa ligne et ne l'a pas
        // retrouvée. C'est le refus de la politique, pas une panne.
        assertEquals("error.forbidden", ErrorKeys.dbErrorKey("PGRST116"))
        assertEquals("error.forbidden", ErrorKeys.dbErrorKey("42501"))
        assertEquals("error.OL002", ErrorKeys.dbErrorKey("OL002"))
        assertEquals("error.generic", ErrorKeys.dbErrorKey(null))
    }
}
