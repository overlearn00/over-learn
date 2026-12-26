package fr.overlearn.core

import fr.overlearn.core.admin.ActionDeTransition
import fr.overlearn.core.admin.ActionDuJournal
import fr.overlearn.core.admin.CleDeSecurite
import fr.overlearn.core.admin.CodeDeSecondFacteur
import fr.overlearn.core.admin.ComptesParStatut
import fr.overlearn.core.admin.Couverture
import fr.overlearn.core.admin.EcranDuSecondFacteur
import fr.overlearn.core.admin.EcritureDEquipe
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FiltresDeContenu
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.GroupeDuMenu
import fr.overlearn.core.admin.InscriptionEnCours
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.LigneDeCouverture
import fr.overlearn.core.admin.LigneDeReglageDEquipe
import fr.overlearn.core.admin.ParcoursDuSecondFacteur
import fr.overlearn.core.admin.PorteDuSecondFacteur
import fr.overlearn.core.admin.RefusDuSecondFacteur
import fr.overlearn.core.admin.ReglagesDePublication
import fr.overlearn.core.admin.RequeteDeListe
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.admin.TableauDeBord
import kotlin.coroutines.Continuation
import kotlin.coroutines.EmptyCoroutineContext
import kotlin.coroutines.startCoroutine
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/**
 * Joue une fonction suspendue qui ne s'interrompt jamais. Nos doublures
 * répondent tout de suite : `:core` n'a donc pas besoin de la bibliothèque de
 * coroutines pour ses tests.
 */
private fun <T> jouer(travail: suspend () -> T): T {
    var resultat: Result<T>? = null
    travail.startCoroutine(Continuation(EmptyCoroutineContext) { resultat = it })
    return checkNotNull(resultat) { "la doublure s'est interrompue" }.getOrThrow()
}

private class FaussePorte : PorteDuSecondFacteur {
    var cles = listOf<CleDeSecurite>()
    var verifiee = false
    var refus: RefusDuSecondFacteur? = null
    val codesEnvoyes = mutableListOf<String>()
    val retirees = mutableListOf<String>()
    val noms = mutableListOf<String>()

    private fun refuserSiBesoin() {
        refus?.let { throw it }
    }

    override suspend fun cles(): List<CleDeSecurite> {
        refuserSiBesoin()
        return cles
    }

    override suspend fun sessionVerifiee(): Boolean = verifiee

    override suspend fun inscrire(nom: String): InscriptionEnCours {
        refuserSiBesoin()
        noms += nom
        cles = cles + CleDeSecurite("neuve", confirmee = false)
        return InscriptionEnCours("neuve", "SECRET-DE-TEST")
    }

    override suspend fun verifier(id: String, code: String) {
        codesEnvoyes += code
        refuserSiBesoin()
        cles = cles.map { if (it.id == id) it.copy(confirmee = true) else it }
        verifiee = true
    }

    override suspend fun retirer(id: String) {
        refuserSiBesoin()
        retirees += id
        cles = cles.filterNot { it.id == id }
    }
}

/**
 * L'ADMINISTRATION NATIVE, SANS APPAREIL NI RÉSEAU (ADR 0092). Les mêmes cas que
 * `StaffTests.swift` : deux applications, un seul comportement.
 */
class AdminTest {
    private val json = Json { ignoreUnknownKeys = true }
    private val uneCle = CleDeSecurite("a", confirmee = true)

    // -------------------------------------------------------- second facteur

    @Test
    fun `la forme du code`() {
        assertEquals("123456", CodeDeSecondFacteur.normaliser("123456"))
        assertEquals("123456", CodeDeSecondFacteur.normaliser(" 123\u202F456 "))
        for (faux in listOf("", "12345", "1234567", "12345a", "١٢٣٤٥٦")) {
            assertNull(CodeDeSecondFacteur.normaliser(faux), faux)
        }
    }

    @Test
    fun `l'ecran suit les cles confirmees et le niveau de la session`() {
        val porte = FaussePorte()
        val parcours = ParcoursDuSecondFacteur(porte)
        // Une inscription abandonnée ne compte pas comme une clé.
        porte.cles = listOf(CleDeSecurite("x", confirmee = false))
        jouer { parcours.charger() }
        assertEquals(EcranDuSecondFacteur.AucuneCle, parcours.etat.ecran)
        porte.cles = listOf(uneCle)
        jouer { parcours.charger() }
        assertEquals(EcranDuSecondFacteur.Presenter(listOf(uneCle)), parcours.etat.ecran)
        porte.verifiee = true
        jouer { parcours.charger() }
        assertEquals(EcranDuSecondFacteur.Actif(listOf(uneCle)), parcours.etat.ecran)
    }

    @Test
    fun `une lecture en panne ne propose pas d'inscrire une cle`() {
        val porte = FaussePorte().apply { refus = RefusDuSecondFacteur(horsLigne = true) }
        val parcours = ParcoursDuSecondFacteur(porte)
        jouer { parcours.charger() }
        assertEquals(EcranDuSecondFacteur.Illisible, parcours.etat.ecran)
        assertEquals("error.offline", parcours.etat.cleDErreur)
        assertFalse(parcours.etat.enCours)
    }

    @Test
    fun `un code mal forme ne part pas`() {
        val porte = FaussePorte()
        val parcours = ParcoursDuSecondFacteur(porte)
        assertFalse(jouer { parcours.presenter("a", "12 34") })
        assertTrue(porte.codesEnvoyes.isEmpty())
        assertEquals("admin.mfa.badCode", parcours.etat.cleDErreur)
    }

    @Test
    fun `tout refus du code se dit de la meme facon, sauf la panne de reseau`() {
        val porte = FaussePorte().apply { cles = listOf(uneCle) }
        val parcours = ParcoursDuSecondFacteur(porte)
        porte.refus = RefusDuSecondFacteur("mfa_challenge_expired")
        assertFalse(jouer { parcours.presenter("a", "123456") })
        assertEquals("admin.mfa.badCode", parcours.etat.cleDErreur)
        porte.refus = RefusDuSecondFacteur(horsLigne = true)
        assertFalse(jouer { parcours.presenter("a", "123456") })
        assertEquals("error.offline", parcours.etat.cleDErreur)
    }

    @Test
    fun `inscrire retire d'abord les inscriptions abandonnees, puis confirme`() {
        val porte = FaussePorte().apply { cles = listOf(CleDeSecurite("abandon", false)) }
        val parcours = ParcoursDuSecondFacteur(porte, horloge = { 1000 })
        jouer { parcours.commencerUneInscription() }
        assertEquals(listOf("abandon"), porte.retirees)
        assertEquals(listOf("overlearn-1000"), porte.noms)
        // Un code refusé garde la clé à l'écran : elle ne se remontre pas.
        assertFalse(jouer { parcours.confirmerLInscription("12") })
        val ecran = parcours.etat.ecran as EcranDuSecondFacteur.Inscrire
        assertEquals("SECRET-DE-TEST", ecran.inscription.secret)
        assertTrue(jouer { parcours.confirmerLInscription("123 456") })
        assertEquals(listOf("123456"), porte.codesEnvoyes)
        assertTrue(porte.verifiee)
    }

    @Test
    fun `le secret s'oublie en quittant l'ecran, et ne s'imprime nulle part`() {
        val parcours = ParcoursDuSecondFacteur(FaussePorte())
        jouer { parcours.commencerUneInscription() }
        assertFalse(parcours.etat.toString().contains("SECRET-DE-TEST"))
        val ecran = parcours.etat.ecran as EcranDuSecondFacteur.Inscrire
        assertFalse(ecran.inscription.toString().contains("SECRET-DE-TEST"))
        parcours.oublierLeSecret()
        assertEquals(EcranDuSecondFacteur.Chargement, parcours.etat.ecran)
    }

    @Test
    fun `retirer une cle exige d'en avoir presente une`() {
        val porte = FaussePorte().apply { cles = listOf(uneCle) }
        val parcours = ParcoursDuSecondFacteur(porte)
        assertFalse(jouer { parcours.retirer("a") })
        assertTrue(porte.retirees.isEmpty())
        assertEquals("admin.mfa.needsVerification", parcours.etat.cleDErreur)

        porte.verifiee = true
        assertTrue(jouer { parcours.retirer("a") })
        assertEquals(listOf("a"), porte.retirees)
        assertEquals(EcranDuSecondFacteur.AucuneCle, parcours.etat.ecran)

        // Et si le serveur le dit lui-même, la phrase est la même.
        porte.refus = RefusDuSecondFacteur("insufficient_aal")
        assertFalse(jouer { parcours.retirer("a") })
        assertEquals("admin.mfa.needsVerification", parcours.etat.cleDErreur)
    }

    // ------------------------------------------------------------------ menu

    @Test
    fun `six groupes, vingt-deux entrees, chacune une fois`() {
        assertEquals(6, GroupeDuMenu.TOUS.size)
        assertEquals(22, EntreeDAdministration.entries.size)
        assertEquals(
            EntreeDAdministration.entries.toList(),
            GroupeDuMenu.TOUS.flatMap { it.entrees },
        )
    }

    @Test
    fun `le filtre de role du site`() {
        fun entrees(role: RoleDEquipe) = GroupeDuMenu.pour(role).flatMap { it.entrees }
        assertEquals(22, entrees(RoleDEquipe.ADMIN).size)
        assertEquals(15, entrees(RoleDEquipe.EDITEUR).size)
        assertFalse(EntreeDAdministration.FAMILLES in entrees(RoleDEquipe.EDITEUR))
        assertEquals(
            listOf(EntreeDAdministration.FAMILLES, EntreeDAdministration.SECURITE),
            entrees(RoleDEquipe.ASSISTANCE),
        )
        assertEquals(listOf(EntreeDAdministration.SECURITE), entrees(RoleDEquipe.TUTEUR))
    }

    @Test
    fun `l'ecran d'arrivee est visible pour chaque role`() {
        for (role in RoleDEquipe.entries) {
            val arrivee = EntreeDAdministration.arrivee(role)
            assertTrue(arrivee.estVisiblePour(role))
        }
        assertEquals(
            EntreeDAdministration.ACCUEIL,
            EntreeDAdministration.arrivee(RoleDEquipe.EDITEUR),
        )
        assertEquals(
            EntreeDAdministration.FAMILLES,
            EntreeDAdministration.arrivee(RoleDEquipe.ASSISTANCE),
        )
    }

    // ------------------------------------------------------- tableau de bord

    @Test
    fun `la couverture garde l'ordre de la base et compte les trous`() {
        val lignes = json.decodeFromString<List<LigneDeCouverture>>(
            """
            [{"subject_code":"fr","subject_label":{"fr":"Français"},"level_code":"cm2",
              "level_label":{"fr":"CM2"},"sort_order":2,"published_exercises":0,
              "published_resources":0,"draft_exercises":1,"draft_resources":2},
             {"subject_code":"fr","subject_label":{"fr":"Français"},"level_code":"cm1",
              "level_label":{"fr":"CM1"},"sort_order":1,"published_exercises":4,
              "published_resources":1,"draft_exercises":0,"draft_resources":0}]
            """,
        )
        val couverture = Couverture(lignes)
        assertEquals(1, couverture.trous)
        assertEquals(listOf("fr"), couverture.matieres.map { it.code })
        assertEquals(listOf("cm2", "cm1"), couverture.niveaux.map { it.code })
        assertEquals(3, couverture.case("fr", "cm2")?.enAttente)
        assertNull(couverture.case("fr", "ce1"))
    }

    @Test
    fun `le journal nomme le contenu, quelle que soit la forme des details`() {
        val journal = json.decodeFromString<List<ActionDuJournal>>(
            """
            [{"id":"1","actor_id":"u-1","action":"status_changed","entity_type":"exercise",
              "entity_id":"ex-1","details":{"title":"  Les homophones ","from":1},
              "occurred_at":"2026-12-05T09:30:00+00:00"},
             {"id":"2","actor_id":null,"action":"setting_changed","entity_id":"max",
              "details":[1,2],"occurred_at":"2026-12-05T09:30:00+00:00"},
             {"id":"3","actor_id":"u-9","action":"status_changed","entity_id":"t-1",
              "details":{"title":"  "},"occurred_at":"2026-12-05T09:30:00+00:00"}]
            """,
        )
        assertEquals(listOf("Les homophones", "max", "t-1"), journal.map { it.sujet })
        assertEquals("admin.journal.action.status_changed", journal.first().cle)
        val tableau = TableauDeBord(equipe = mapOf("u-1" to "a@b.test"))
        assertEquals(listOf("a@b.test", null, "u-9"), journal.map { tableau.auteurDe(it) })
    }

    @Test
    fun `un refus n'est pas un zero`() {
        val complet = ComptesParStatut(StatutDeContenu.entries.associateWith { 2 })
        val partiel = ComptesParStatut(complet.valeurs - StatutDeContenu.BROUILLON)
        val tableau = TableauDeBord(
            comptes = mapOf(
                EntiteDeContenu.EXERCICE to complet,
                EntiteDeContenu.TEXTE to partiel,
                EntiteDeContenu.LECON to complet,
            ),
        )
        assertNull(tableau.totaux[StatutDeContenu.BROUILLON])
        assertEquals(6, tableau.totaux[StatutDeContenu.PUBLIE])
        // Une table entière sans réponse : aucun total.
        assertTrue(TableauDeBord().totaux.valeurs.isEmpty())
    }

    // --------------------------------------------------------------- briques

    @Test
    fun `les transitions du site`() {
        val libre = ReglagesDePublication()
        val relu = ReglagesDePublication(relectureExigee = true, rolesQuiPublient = listOf("admin"))
        val editeur = RoleDEquipe.EDITEUR
        val admin = RoleDEquipe.ADMIN
        val (brouillon, relecture, publie, archive) = StatutDeContenu.entries
        assertEquals(listOf(relecture, publie), libre.transitions(brouillon, editeur))
        assertEquals(listOf(relecture), relu.transitions(brouillon, admin))
        assertEquals(listOf(brouillon), relu.transitions(relecture, editeur))
        assertEquals(listOf(publie, brouillon), libre.transitions(relecture, editeur))
        assertEquals(listOf(brouillon), libre.transitions(publie, editeur))
        assertEquals(listOf(brouillon, archive), libre.transitions(publie, admin))
        assertEquals(listOf(brouillon), libre.transitions(archive, admin))
        assertEquals("admin.action.unpublish", ActionDeTransition(publie, brouillon).cle)
        assertEquals("admin.action.draft", ActionDeTransition(relecture, brouillon).cle)
        assertTrue(ActionDeTransition(publie, archive).destructive)
    }

    @Test
    fun `les reglages du circuit, et leur repli`() {
        val lignes = json.decodeFromString<List<LigneDeReglageDEquipe>>(
            """
            [{"key":"content_review_required","value":true},
             {"key":"content_publish_roles","value":["admin"]},
             {"key":"max_children_per_account","value":2}]
            """,
        )
        assertEquals(
            ReglagesDePublication(relectureExigee = true, rolesQuiPublient = listOf("admin")),
            ReglagesDePublication.depuis(lignes),
        )
        assertEquals(ReglagesDePublication(), ReglagesDePublication.depuis(emptyList()))
    }

    @Test
    fun `un refus garde la saisie et designe le champ`() {
        var formulaire = FormulaireDEquipe(mapOf("title" to "Ancien"))
        assertFalse(formulaire.estModifie)
        formulaire = formulaire.avec("title", "Nouveau").avec("body", "Long texte")
            .refuser("error.generic", mapOf("title" to "error.OL031", "body" to "error.OL031"))
        assertEquals("Nouveau", formulaire["title"])
        assertEquals("Long texte", formulaire["body"])
        formulaire = formulaire.avec("title", "Corrigé")
        assertEquals(mapOf("body" to "error.OL031"), formulaire.reproches)
        formulaire = formulaire.refuser("error.generic")
        assertEquals(2, formulaire.revision)
        formulaire = formulaire.accepter()
        assertFalse(formulaire.estModifie)
        assertNull(formulaire.cleDuMessage)
    }

    @Test
    fun `une langue videe est retiree, les autres restent`() {
        val texte = mapOf("fr" to "Bonjour", "en" to "Hello")
        assertEquals(mapOf("fr" to "Bonjour"), LangueDEdition.ANGLAIS.ecrire(texte, "  "))
        assertEquals(mapOf("fr" to "Salut"), LangueDEdition.FRANCAIS.ecrire(null, " Salut "))
        assertEquals("", LangueDEdition.ANGLAIS.lire(mapOf("fr" to "Bonjour")))
    }

    @Test
    fun `les filtres absents ne partent pas, et le plafond se dit`() {
        assertTrue(FiltresDeContenu().colonnes.isEmpty())
        assertEquals(
            mapOf("status" to "draft", "level_code" to "cm1"),
            FiltresDeContenu(statut = StatutDeContenu.BROUILLON, niveau = "cm1").colonnes,
        )
        val requete = RequeteDeListe("exercises", listOf("id"))
        assertTrue(requete.estTronquee(200))
        assertFalse(requete.estTronquee(199))
    }

    // -------------------------------------------------------------- écritures

    @Test
    fun `une ecriture qui ne touche aucune ligne est un refus`() {
        fun rendues(reponse: String) = json.decodeFromString<List<JsonObject>>(reponse)
        // Ce que PostgREST répond quand la RLS cache la ligne : aucune erreur.
        assertNull(EcritureDEquipe.identifiant(rendues("[]"), "code"))
        assertEquals(
            "maths",
            EcritureDEquipe.identifiant(rendues("""[{"code":"maths"}]"""), "code"),
        )
        // Un auteur n'est posé que là où la table en porte un.
        assertEquals(
            setOf(
                EntiteDeContenu.EXERCICE,
                EntiteDeContenu.TEXTE,
                EntiteDeContenu.LECON,
                EntiteDeContenu.MEDIA,
            ),
            EntiteDeContenu.entries.filter { it.porteSonAuteur }.toSet(),
        )
    }
}
