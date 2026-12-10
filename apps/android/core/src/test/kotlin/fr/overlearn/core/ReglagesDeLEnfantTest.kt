package fr.overlearn.core

import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.CranDeConfort
import fr.overlearn.core.enfant.PoliceDeLecture
import fr.overlearn.core.enfant.metriquesDeLecture
import java.io.File
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/**
 * L'ÉCRAN DE RÉGLAGES DE L'ENFANT — ce qui se prouve SANS APPAREIL.
 *
 * Ce que ces épreuves tiennent : l'aperçu suit réellement le réglage (c'est de
 * l'arithmétique, et elle est ici), les crans offerts, les clés qui existent
 * vraiment en base, et l'absence de borne côté client.
 *
 * Ce qu'elles NE PEUVENT PAS tenir, et il faut le dire : qu'un `Text` de
 * Compose emploie bien ces métriques, et qu'un enfant les voie. La première
 * moitié est tenue par `scripts/check-android-apercu.mjs` (lecture de texte,
 * donc branchement et non rendu) ; la seconde par `ReglagesEnfantEcranTest`,
 * qui MESURE la hauteur de la phrase d'exemple — et qui demande un appareil.
 */
class ReglagesDeLEnfantTest {

    // -----------------------------------------------------------------------
    // L'APERÇU SUIT LE RÉGLAGE
    // -----------------------------------------------------------------------

    /** La taille de base du texte courant, en `sp` : le token `text.body`. */
    private val base = 16.0

    @Test
    fun `la taille affichee est la taille de base fois le facteur`() {
        assertEquals(base, metriquesDeLecture(base, ConfortDeLecture(taille = 1.0)).taille)
        assertEquals(base * 1.6, metriquesDeLecture(base, ConfortDeLecture(taille = 1.6)).taille)
    }

    /**
     * L'INTERLIGNE EST UN MULTIPLE DE LA TAILLE AFFICHÉE, pas de la taille de
     * base. Sans cela, grossir le texte RESSERRERAIT les lignes — l'inverse de
     * ce qu'un enfant dys demande en appuyant sur « A+ ».
     */
    @Test
    fun `grossir le texte ecarte aussi les lignes`() {
        val petit = metriquesDeLecture(base, ConfortDeLecture(taille = 1.0, interligne = 1.8))
        val grand = metriquesDeLecture(base, ConfortDeLecture(taille = 1.6, interligne = 1.8))
        assertTrue(grand.taille > petit.taille)
        assertTrue(
            grand.interligne > petit.interligne,
            "un texte plus grand doit avoir des lignes plus écartées, pas resserrées",
        )
        assertEquals(grand.taille * 1.8, grand.interligne)
    }

    /**
     * L'ÉPREUVE QUI DIT QUE L'APERÇU NE MENT PAS SUR L'INTERLIGNE : un cran
     * d'interligne change la hauteur de ligne, et NE TOUCHE PAS à la taille.
     * Un aperçu qui ne bougerait pas ici ferait croire à un réglage obtenu.
     */
    @Test
    fun `un cran d'interligne change l'ecart des lignes et rien d'autre`() {
        val avant = ConfortDeLecture(interligne = 1.8)
        val apres = avant.avecInterligne(1.0)
        val m1 = metriquesDeLecture(base, avant)
        val m2 = metriquesDeLecture(base, apres)
        assertTrue(m2.interligne > m1.interligne, "l'interligne doit avoir bougé")
        assertEquals(m1.taille, m2.taille, "la taille du texte n'est pas concernée")
        assertEquals(m1.lettres, m2.lettres, "l'espacement des lettres non plus")
    }

    @Test
    fun `un cran de lettres change l'espacement et rien d'autre`() {
        val avant = ConfortDeLecture()
        val apres = avant.avecLettres(1.0)
        val m1 = metriquesDeLecture(base, avant)
        val m2 = metriquesDeLecture(base, apres)
        assertTrue(m2.lettres > m1.lettres)
        assertEquals(m1.taille, m2.taille)
        assertEquals(m1.interligne, m2.interligne)
    }

    /**
     * LES QUATRE CRANS DE TAILLE SE VOIENT TOUS. Un cran qui rendrait la même
     * métrique que le précédent donnerait un « A+ » qui ne fait rien : l'enfant
     * appuierait deux fois, puis conclurait que le bouton est cassé.
     */
    @Test
    fun `chaque cran de taille rend un texte strictement plus grand`() {
        val tailles = ConfortDeLecture.TAILLES.map {
            metriquesDeLecture(base, ConfortDeLecture(taille = it)).taille
        }
        assertEquals(tailles.sorted(), tailles, "les crans doivent être croissants")
        assertEquals(tailles.distinct().size, tailles.size, "deux crans ne doivent pas se valoir")
    }

    /**
     * AUCUNE BORNE DANS CE CALCUL, et c'est la règle du projet : les bornes sont
     * dans `set_reading_preferences` (ADR 0059). Une métrique bornée ici
     * afficherait un confort que la base n'a pas retenu — l'enfant croirait
     * avoir réglé quelque chose qui ne le suivra pas.
     */
    @Test
    fun `une valeur hors bornes n'est pas ramenee ici`() {
        val fou = metriquesDeLecture(base, ConfortDeLecture(taille = 9.0, interligne = 9.0))
        assertEquals(base * 9.0, fou.taille)
        assertEquals(base * 9.0 * 9.0, fou.interligne)
    }

    // -----------------------------------------------------------------------
    // LES CRANS OFFERTS
    // -----------------------------------------------------------------------

    @Test
    fun `les quatre crans sont offerts dans l'ordre d'iOS et du web`() {
        assertEquals(
            listOf(
                CranDeConfort.TAILLE,
                CranDeConfort.INTERLIGNE,
                CranDeConfort.LETTRES,
                CranDeConfort.VITESSE,
            ),
            CranDeConfort.offerts(voixDisponible = true),
        )
    }

    /**
     * SANS MOTEUR VOCAL, PAS DE VITESSE À RÉGLER. Un réglage de vitesse sur un
     * appareil muet fait croire à une application cassée : l'enfant règle, puis
     * n'entend rien.
     */
    @Test
    fun `sans voix, la vitesse n'est pas offerte`() {
        val offerts = CranDeConfort.offerts(voixDisponible = false)
        assertFalse(offerts.contains(CranDeConfort.VITESSE))
        assertEquals(3, offerts.size)
        assertEquals(CranDeConfort.TAILLE, offerts.first())
    }

    // -----------------------------------------------------------------------
    // AUCUN TEXTE INVENTÉ
    // -----------------------------------------------------------------------

    /**
     * CHAQUE CLÉ DE L'ÉCRAN EXISTE VRAIMENT, et c'est lu dans le repli français
     * du dépôt — qui est GÉNÉRÉ depuis la base (`pnpm i18n:pull`), donc ce que
     * la base porte réellement.
     *
     * Pourquoi cette épreuve plutôt qu'une relecture : une clé inventée ne
     * casse rien et ne se voit pas. Le traducteur retombe sur le français, le
     * français manque, et l'écran affiche… la clé brute, ou rien. C'est le
     * genre de défaut qui part en production sous les yeux de tout le monde.
     */
    @Test
    fun `toutes les cles de l'ecran existent dans le repli francais`() {
        val cles = buildList {
            add("child.settings.title")
            add("child.settings.intro")
            add("child.settings.theme")
            add("child.settings.sample")
            add("child.settings.menu")
            add("common.back")
            add("reading.font")
            add("theme.auto")
            add("theme.light")
            add("theme.dark")
            add("speech.listen")
            add("speech.stop")
            add("speech.unavailable")
            add(CranDeConfort.CLE_MOINS)
            add(CranDeConfort.CLE_PLUS)
            add(CranDeConfort.CLE_MOINS_ANNONCE)
            add(CranDeConfort.CLE_PLUS_ANNONCE)
            CranDeConfort.entries.forEach { add(it.cleDuTitre) }
            PoliceDeLecture.entries.forEach { add(it.cleDuNom) }
        }
        val repli = repliFrancais()
        val absentes = cles.filterNot { repli.containsKey(it) }
        assertTrue(
            absentes.isEmpty(),
            "clés absentes du repli français (donc de la base) : $absentes",
        )
        val vides = cles.filter { repli[it].isNullOrBlank() }
        assertTrue(vides.isEmpty(), "clés sans texte français : $vides")
    }

    private fun repliFrancais(): Map<String, String> {
        val racine = System.getProperty("overlearn.repoRoot")
            ?: error("`overlearn.repoRoot` manque : elle est posée par core/build.gradle.kts.")
        val fichier = File(racine, "packages/i18n/fallback.fr.json")
        require(fichier.isFile) { "Repli français introuvable : ${fichier.absolutePath}" }
        return Json.parseToJsonElement(fichier.readText()).jsonObject
            .mapValues { (_, valeur) -> valeur.toString().removeSurrounding("\"") }
    }

    // -----------------------------------------------------------------------
    // LA POLICE CHOISIE DANS LA LISTE
    // -----------------------------------------------------------------------

    @Test
    fun `choisir une police ne touche a rien d'autre`() {
        val avant = ConfortDeLecture(taille = 1.35, interligne = 2.0, lettres = 0.04, vitesse = 0.8)
        val apres = avant.avecPolice(PoliceDeLecture.ATKINSON)
        assertEquals(PoliceDeLecture.ATKINSON, apres.police)
        assertEquals(avant.copy(police = PoliceDeLecture.ATKINSON), apres)
    }

    /**
     * CHOISIR LA POLICE DÉJÀ PORTÉE N'EST PAS UNE ERREUR : un enfant touche
     * deux fois, et le second geste ne doit ni basculer ailleurs, ni refuser.
     * C'est la différence avec la BASCULE du lecteur.
     */
    @Test
    fun `rechoisir la meme police la garde`() {
        val confort = ConfortDeLecture(police = PoliceDeLecture.OPENDYSLEXIC)
        assertEquals(confort, confort.avecPolice(PoliceDeLecture.OPENDYSLEXIC))
        // Là où la bascule, elle, repartirait sur la police par défaut.
        assertEquals(ConfortDeLecture.DEFAUT.police, confort.policeBasculee().police)
    }
}
