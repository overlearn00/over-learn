package fr.overlearn.core

import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.OngletEnfant
import fr.overlearn.core.enfant.SurfaceEnfant
import fr.overlearn.core.enfant.TailleNommee
import fr.overlearn.core.parent.EtatDAcces
import fr.overlearn.core.parent.LigneDeReglage
import fr.overlearn.core.visiteur.MotDePasse
import fr.overlearn.core.visiteur.QuestionDeDemo
import fr.overlearn.core.visiteur.ReglagesDuSite
import fr.overlearn.core.visiteur.RetourVersLeSite
import fr.overlearn.core.visiteur.TexteLegal
import fr.overlearn.core.visiteur.TypeDeTexteLegal
import kotlinx.serialization.json.JsonPrimitive
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/** Ce que voit un visiteur sans compte, et la navigation du mode enfant. */
class VisiteurTest {

    private fun ligne(cle: String, valeur: Boolean) = LigneDeReglage(cle, JsonPrimitive(valeur))

    @Test
    fun `l'inscription demande les deux portes`() {
        val ouverte = listOf(ligne(ReglagesDuSite.CLE_INSCRIPTION, true))
        assertTrue(ReglagesDuSite.depuis(ouverte, true).inscriptionOuverte)
        assertFalse(ReglagesDuSite.depuis(ouverte, false).inscriptionOuverte)
        assertFalse(
            ReglagesDuSite.depuis(listOf(ligne(ReglagesDuSite.CLE_INSCRIPTION, false)), true)
                .inscriptionOuverte,
        )
    }

    @Test
    fun `une coupure ne ferme pas l'inscription, un reglage absent si`() {
        val ouverte = listOf(ligne(ReglagesDuSite.CLE_INSCRIPTION, true))
        assertTrue(ReglagesDuSite.depuis(ouverte, null).inscriptionOuverte)
        val vide = ReglagesDuSite.depuis(emptyList(), true)
        assertFalse(vide.inscriptionOuverte)
        assertTrue(vide.demoOuverte)
    }

    @Test
    fun `le mot de passe se refuse a cote du champ`() {
        assertEquals("auth.error.weakPassword", MotDePasse.cleDeRefus("neuf-cara"))
        assertNull(MotDePasse.cleDeRefus("dix-caract"))
        assertEquals(
            "onboarding.pin.mismatch",
            MotDePasse.cleDeRefus("dix-caract", "dix-autres"),
        )
        assertNull(MotDePasse.cleDeRefus("dix-caract", "dix-caract"))
    }

    @Test
    fun `les courriels ramenent au site, ou nulle part`() {
        assertEquals(
            "https://exemple.test/auth/callback?next=/nouveau-mot-de-passe",
            RetourVersLeSite.nouveauMotDePasse("https://exemple.test/"),
        )
        assertEquals(
            "https://exemple.test/auth/callback?next=/apres-connexion",
            RetourVersLeSite.inscription("https://exemple.test"),
        )
        assertNull(RetourVersLeSite.nouveauMotDePasse(" "))
    }

    @Test
    fun `une seule reponse de la demonstration est juste`() {
        assertEquals(1, QuestionDeDemo.CHOIX.count { QuestionDeDemo.estJuste(it) })
        assertFalse(QuestionDeDemo.estJuste(null))
    }

    @Test
    fun `le texte legal se decoupe en intertitres et paragraphes`() {
        val texte = TexteLegal(
            version = "1",
            body = mapOf("fr" to "## Qui\n\nNous **deux**.\n# Quoi\n"),
        )
        val blocs = texte.blocs("en")
        assertEquals(listOf("Qui", "Nous deux.", "Quoi"), blocs.map { it.texte })
        assertEquals(listOf(true, false, true), blocs.map { it.titre })
        assertEquals(TypeDeTexteLegal.CGU, TypeDeTexteLegal.depuis("terms"))
        assertNull(TypeDeTexteLegal.depuis("autre"))
    }

    @Test
    fun `un abonnement resilie ne promet pas de renouvellement`() {
        val fin = "2026-12-31T00:00:00+00:00"
        assertEquals(
            listOf("billing.period.end.canceled" to fin),
            EtatDAcces(status = "canceled", finDeLaPeriode = fin).datesAAfficher,
        )
        assertEquals(
            listOf("billing.period.end" to fin),
            EtatDAcces(status = "active", finDeLaPeriode = fin).datesAAfficher,
        )
        assertTrue(EtatDAcces().datesAAfficher.isEmpty())
    }

    @Test
    fun `on lit sans barre d'onglets, et la serie est dans Exercices`() {
        val sansBarre = SurfaceEnfant.entries.filter { OngletEnfant.depuis(it) == null }
        assertEquals(listOf(SurfaceEnfant.LECTURE, SurfaceEnfant.RELECTURE).toSet(), sansBarre.toSet())
        assertEquals(OngletEnfant.EXERCICES, OngletEnfant.depuis(SurfaceEnfant.SERIE))
        assertEquals(OngletEnfant.ACCUEIL, OngletEnfant.depuis(SurfaceEnfant.BADGES))
        assertEquals(OngletEnfant.PROGRES, OngletEnfant.depuis(SurfaceEnfant.PROGRES))
    }

    @Test
    fun `chaque taille a un nom, et un seul`() {
        assertEquals(ConfortDeLecture.TAILLES, TailleNommee.entries.map { it.valeur })
        ConfortDeLecture.TAILLES.forEach { assertEquals(it, TailleNommee.depuis(it).valeur) }
        assertEquals(TailleNommee.MOYENNE, TailleNommee.depuis(1.2))
    }
}
