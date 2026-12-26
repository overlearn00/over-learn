package fr.overlearn.core

import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.api.ErrorKeys
import fr.overlearn.core.enfant.AccessoireDAvatar
import fr.overlearn.core.enfant.FormeDAvatar
import fr.overlearn.core.enfant.FormeDeCheveux
import fr.overlearn.core.enfant.StyleDeTenue
import fr.overlearn.core.parent.CodeParental
import fr.overlearn.core.parent.EtatDAcces
import fr.overlearn.core.parent.EtatDuCodeParental
import fr.overlearn.core.parent.EtatDuCompte
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.core.parent.RouteParent
import fr.overlearn.core.parent.SuppressionDuCompte
import fr.overlearn.core.parent.SurfaceDeFamille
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
        // Même en retard de consentement : sa famille attendra qu'il ouvre son
        // espace parent.
        val etat = EtatDuCompte(
            equipeSansSecondFacteur = true,
            consentementRequis = true,
            codeParentalRequis = true,
        )
        assertEquals(RouteParent.EQUIPE_SANS_SECOND_FACTEUR, RouteParent.depuis(etat))
    }

    @Test
    fun `un membre d'equipe verifie arrive dans l'administration`() {
        for (role in RoleDEquipe.entries) {
            val etat = EtatDuCompte(roleDEquipe = role.code, consentementRequis = true)
            assertEquals(RouteParent.ADMINISTRATION, RouteParent.depuis(etat))
            assertEquals(role, etat.role)
        }
    }

    @Test
    fun `l'espace parent demande suit l'ordre ordinaire, verifie ou non`() {
        for (sansFacteur in listOf(true, false)) {
            val etat = EtatDuCompte(
                roleDEquipe = "editor",
                equipeSansSecondFacteur = sansFacteur,
                codeParentalRequis = true,
            )
            assertEquals(
                RouteParent.CHOISIR_LE_CODE,
                RouteParent.depuis(etat, prefereLaFamille = true),
            )
        }
    }

    @Test
    fun `un parent ou un role inconnu ne voit jamais l'administration`() {
        for (role in listOf(null, "owner", "")) {
            val etat = EtatDuCompte(roleDEquipe = role, nombreDEnfants = 1)
            assertEquals(RouteParent.QUI_JOUE, RouteParent.depuis(etat))
        }
    }

    @Test
    fun `tant qu'un enfant a la main il n'y a pas de surface adulte`() {
        assertEquals(SurfaceDeFamille.ENFANT, SurfaceDeFamille.depuis("e1", "e1"))
        // Après une relance, le profil n'est plus connu : on le relit, sans
        // passer par l'espace parent ni par l'administration.
        assertEquals(SurfaceDeFamille.REPRISE, SurfaceDeFamille.depuis("e1", null))
        assertEquals(SurfaceDeFamille.REPRISE, SurfaceDeFamille.depuis("e1", "e2"))
        assertEquals(SurfaceDeFamille.ADULTE, SurfaceDeFamille.depuis(null, "e1"))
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

    // ------------------------------------------------ l'avatar sur une carte

    /**
     * LES VECTEURS VIENNENT DU pgTAP DU LOT J, PAS D'UNE SUPPOSITION.
     *
     * `supabase/tests/J1_children_avatar.sql` sème Lina avec ses cinq pièces
     * par `set_child_avatar`, puis fait retirer `fond-cercles` par l'éditrice.
     * Chaque valeur ci-dessous est celle que ce fichier affirme, caractère pour
     * caractère : `teint-4 -> skin-4`, `cheveux-longs-brun -> hair-long-t2`,
     * `tenue-simple -> outfit-classique`, `lunettes -> acc-lunettes`.
     *
     * LA RAISON D'ÊTRE DE CE BLOC. Un écran Android a déjà été livré cassé avec
     * des tests verts, parce que ses tests encodaient la forme SUPPOSÉE au lieu
     * de celle que SQL rend. Le piège est ici que `avatar_shapes` est indexée
     * par CLÉ DE PIÈCE et non par catégorie : un décodeur qui lirait
     * `{"skin": "skin-4"}` compilerait, et ne dessinerait rien.
     *
     * `reading_preferences` est laissé dans le vecteur bien qu'il ne soit pas
     * décodé : c'est ce que la fonction rend, et un vecteur qui l'omettrait ne
     * vérifierait pas que l'inconnu reste inoffensif.
     */
    private val linaDeLaBase = """
        {
          "id": "00000000-0000-4000-8000-00000000bc01",
          "first_name": "Lina",
          "level_code": "ce2",
          "level_label": {"fr": "CE2"},
          "reading_preferences": {"font": "lexend", "size": "m"},
          "avatar": {
            "skin": "teint-4",
            "hair": "cheveux-longs-brun",
            "outfit": "tenue-simple",
            "accessory": "lunettes",
            "background": "fond-cercles"
          },
          "avatar_shapes": {
            "teint-4": "skin-4",
            "cheveux-longs-brun": "hair-long-t2",
            "tenue-simple": "outfit-classique",
            "lunettes": "acc-lunettes"
          }
        }
    """.trimIndent()

    @Test
    fun `le couple avatar et formes se decode tel que la base le rend`() {
        val enfant = json.decodeFromString(ProfilEnfant.serializer(), linaDeLaBase)

        // 1. LE CHOIX, par catégorie.
        assertEquals("teint-4", enfant.avatar?.skin)
        assertEquals("cheveux-longs-brun", enfant.avatar?.hair)
        assertEquals("tenue-simple", enfant.avatar?.outfit)
        assertEquals("lunettes", enfant.avatar?.accessory)
        assertEquals("fond-cercles", enfant.avatar?.background)

        // 2. LA TABLE DES FORMES, par CLÉ DE PIÈCE. C'est le piège : les deux
        // noms d'une même pièce diffèrent, et la catégorie n'y apparaît pas.
        assertEquals("skin-4", enfant.formesADessiner["teint-4"])
        assertEquals("hair-long-t2", enfant.formesADessiner["cheveux-longs-brun"])
        assertEquals("outfit-classique", enfant.formesADessiner["tenue-simple"])
        assertEquals("acc-lunettes", enfant.formesADessiner["lunettes"])
        // Et la catégorie n'est PAS une clé de cette table.
        assertNull(enfant.formesADessiner["skin"])
        assertNull(enfant.formesADessiner["hair"])

        // 3. LE CHEMIN COMPLET, celui que le dessinateur suit : catégorie ->
        // clé de pièce -> clé de forme, puis la forme lue par `FormeDAvatar`.
        assertEquals(4, FormeDAvatar.teint(enfant.formesADessiner[enfant.avatar?.skin]))
        val coiffure = FormeDAvatar.cheveux(enfant.formesADessiner[enfant.avatar?.hair])
        assertEquals(FormeDeCheveux.LONG, coiffure?.forme)
        assertEquals(2, coiffure?.nuance)
        assertEquals(
            StyleDeTenue.CLASSIQUE,
            FormeDAvatar.tenue(enfant.formesADessiner[enfant.avatar?.outfit]),
        )
        assertEquals(
            AccessoireDAvatar.LUNETTES,
            FormeDAvatar.accessoire(enfant.formesADessiner[enfant.avatar?.accessory]),
        )

        // 4. LE REPLI D'UNE PIÈCE RETIRÉE. `fond-cercles` est repassé en
        // brouillon : la base le garde dans le CHOIX et le retire des FORMES.
        // Le fond ne se dessine donc pas, et le reste de l'avatar s'affiche.
        assertNull(enfant.formesADessiner["fond-cercles"])
        assertNull(FormeDAvatar.fond(enfant.formesADessiner[enfant.avatar?.background]))
    }

    @Test
    fun `un enfant sans avatar rend deux null, et ce n'est pas une erreur`() {
        // Ce que J affirme de Noé : `jsonb_typeof` vaut `null` pour les DEUX
        // clés. Un null JSON n'est pas une clé absente, et c'est bien le null
        // explicite qu'on décode ici.
        val noe = json.decodeFromString(
            ProfilEnfant.serializer(),
            """
            {
              "id": "00000000-0000-4000-8000-00000000bc02",
              "first_name": "Noé",
              "level_code": "cm1",
              "level_label": {"fr": "CM1"},
              "reading_preferences": {},
              "avatar": null,
              "avatar_shapes": null
            }
            """.trimIndent(),
        )

        assertNull(noe.avatar)
        assertNull(noe.formesDeLAvatar)
        // Le reste du profil arrive normalement : l'absence d'avatar n'abîme
        // rien. La carte dessinera le visage par défaut.
        assertEquals("Noé", noe.prenom)
        assertEquals("CM1", noe.niveau("fr"))
        assertTrue(noe.formesADessiner.isEmpty())
    }

    @Test
    fun `un avatar dont aucune piece n'est plus publiee reste un avatar`() {
        // L'ÉTAT QUE J DÉCRIT ET QU'IL FAUT DISTINGUER DU PRÉCÉDENT : l'enfant
        // A composé quelque chose, mais plus rien de ce qu'il porte n'est
        // publié. `jsonb_object_agg` ne rend alors aucune ligne, donc `null` —
        // jamais `{}`.
        //
        // Le choix reste donc lisible, même sans forme à dessiner. Le dessinateur reçoit une
        // table vide et retombe sur ses défauts, comme sur le web et sur iOS.
        val sacha = json.decodeFromString(
            ProfilEnfant.serializer(),
            """
            {
              "id": "00000000-0000-4000-8000-00000000bc04",
              "first_name": "Sacha",
              "level_code": "ce2",
              "level_label": {"fr": "CE2"},
              "avatar": {"skin": "teint-4", "background": "fond-cercles"},
              "avatar_shapes": null
            }
            """.trimIndent(),
        )

        assertEquals("teint-4", sacha.avatar?.skin)
        assertNull(sacha.formesDeLAvatar)
        assertTrue(sacha.formesADessiner.isEmpty())
        // Aucune forme à dessiner pour sa pièce : le dessinateur n'inventera
        // rien, et c'est son défaut (teint 1) qui s'appliquera.
        assertNull(FormeDAvatar.teint(sacha.formesADessiner[sacha.avatar?.skin]))
    }

    @Test
    fun `une piece inconnue du client laisse un trou et ne casse rien`() {
        // Aïda publie une pièce sans migration (ADR 0020) : sa clé de forme
        // peut être une que cette version de l'application ne sait pas
        // dessiner. La barrière `avatar-vocabulaire` le signale en CI, mais
        // l'application installée, elle, doit tenir.
        val enfant = json.decodeFromString(
            ProfilEnfant.serializer(),
            """
            {
              "id": "c9", "first_name": "Tao", "level_code": "6e",
              "avatar": {"skin": "teint-neuf", "hair": "coupe-inedite"},
              "avatar_shapes": {"teint-neuf": "skin-42", "coupe-inedite": "hair-mohawk"}
            }
            """.trimIndent(),
        )

        // La forme arrive bien, elle est juste hors du vocabulaire dessiné.
        assertEquals("skin-42", enfant.formesADessiner["teint-neuf"])
        assertFalse(FormeDAvatar.estDessinee("skin-42"))
        assertFalse(FormeDAvatar.estDessinee("hair-mohawk"))
        // Hors bornes et forme inconnue rendent `null` : un trou, pas une
        // exception, et pas une tête transparente.
        assertNull(FormeDAvatar.teint("skin-42"))
        assertNull(FormeDAvatar.cheveux("hair-mohawk"))
    }

    @Test
    fun `une reponse d'avant le lot J se decode encore`() {
        // Les deux clés sont ABSENTES, et non nulles : c'est ce que rendaient
        // `children_for_device()` et `child_for_device()` avant J, et c'est ce
        // qu'une application installée reçoit si elle parle à un projet dont la
        // migration n'est pas encore appliquée. Elle doit montrer le visage par défaut, pas
        // refuser de décoder la liste des profils.
        val avant = json.decodeFromString(
            ProfilEnfant.serializer(),
            """{"id": "c1", "first_name": "Lina", "level_code": "ce2"}""",
        )
        assertNull(avant.avatar)
        assertNull(avant.formesDeLAvatar)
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
