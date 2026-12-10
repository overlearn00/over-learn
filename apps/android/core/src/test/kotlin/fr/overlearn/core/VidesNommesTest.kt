package fr.overlearn.core

import fr.overlearn.core.vides.EtatDuContenu
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.core.vides.etatDuContenu
import java.io.File
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNotEquals
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/**
 * LES VIDES QUI SE NOMMENT — ce qui se prouve SANS APPAREIL.
 *
 * Ces épreuves tiennent quatre propriétés, et chacune a coûté un défaut :
 *
 * 1. **Un vide ne s'annonce jamais pendant un chargement.** La galerie de
 *    badges écrivait « Aucun badge pour l'instant » dès que la liste était
 *    vide — donc aussi avant la réponse de `student_badges`.
 * 2. **Un vide n'est pas une erreur.** Aucune des phrases n'est une clé
 *    `error.*`. La seconde moitié de cette distinction — qu'aucun vide ne
 *    reparte par `Encart`, l'encart qui porte `feedbackErrorFg` — est tenue
 *    par `scripts/check-android-vides.mjs`, qui lit les compositions.
 * 3. **Trois vides, trois phrases.** Deux zones ne partagent jamais le même
 *    texte : c'est le défaut que ce lot corrige, pas qu'il reproduit.
 * 4. **Chaque phrase existe vraiment en base.** Les clés sont lues dans le
 *    repli français, qui est généré depuis `ui_strings` : une clé inventée
 *    afficherait un repli vide à l'écran, et rien ne le dirait.
 *
 * CE QU'ELLES NE PEUVENT PAS TENIR, et il faut le dire : qu'un `Text` de
 * Compose affiche bien ces phrases, et qu'un enfant les lise. Le BRANCHEMENT
 * est tenu par la barrière ; le RENDU demande un appareil, et la liste de ce
 * qu'il faut regarder est dans la PR du lot.
 */
class VidesNommesTest {

    // -----------------------------------------------------------------------
    // 1. LE CHARGEMENT N'EST PAS UN VIDE
    // -----------------------------------------------------------------------

    /**
     * LES QUATRE COMBINAISONS, ÉCRITES. Deux booléens font quatre cas, et les
     * quatre comptent : c'est le genre de fonction qu'on croit évidente et
     * qu'on écrit à l'envers.
     */
    @Test
    fun `les quatre cas de l'etat du contenu`() {
        assertEquals(EtatDuContenu.CHARGEMENT, etatDuContenu(lu = false, garni = false))
        assertEquals(EtatDuContenu.CHARGEMENT, etatDuContenu(lu = false, garni = true))
        assertEquals(EtatDuContenu.VIDE, etatDuContenu(lu = true, garni = false))
        assertEquals(EtatDuContenu.GARNI, etatDuContenu(lu = true, garni = true))
    }

    /**
     * LA PROPRIÉTÉ, ET NON L'EXEMPLE : tant que la lecture n'a pas répondu,
     * AUCUNE entrée ne peut mener à un vide, quoi que contienne la liste.
     *
     * C'est la formulation qui résiste à une réécriture. Un `if` inversé
     * passerait les deux premiers cas ci-dessus un jour où quelqu'un
     * échangerait les paramètres ; celle-ci ne le laisse pas passer.
     */
    @Test
    fun `rien n'est jamais vide avant que la lecture reponde`() {
        for (garni in listOf(false, true)) {
            assertNotEquals(
                EtatDuContenu.VIDE,
                etatDuContenu(lu = false, garni = garni),
                "annoncer un vide avant la réponse, c'est mentir à un enfant",
            )
        }
    }

    // -----------------------------------------------------------------------
    // 2. UN VIDE N'EST PAS UNE ERREUR
    // -----------------------------------------------------------------------

    @Test
    fun `aucune phrase de vide n'est une cle d'erreur`() {
        val emprunts = VideNomme.entries.filter {
            it.cleDuTexte.startsWith(VideNomme.PREFIXE_DERREUR) ||
                it.cleDuTitre?.startsWith(VideNomme.PREFIXE_DERREUR) == true
        }
        assertTrue(
            emprunts.isEmpty(),
            "un vide habillé en erreur transforme une attente en panne : $emprunts",
        )
    }

    // -----------------------------------------------------------------------
    // 3. TROIS VIDES, TROIS PHRASES
    // -----------------------------------------------------------------------

    @Test
    fun `deux zones ne partagent jamais la meme phrase`() {
        val doublons = VideNomme.entries
            .groupBy { it.cleDuTexte }
            .filterValues { it.size > 1 }
        assertTrue(
            doublons.isEmpty(),
            "une phrase unique réutilisée partout est le défaut à corriger : $doublons",
        )
    }

    /**
     * LE TITRE PEUT SE PARTAGER, LA PHRASE NON — et les deux vides du côté
     * parent le montrent. « Aucun profil enfant pour l'instant » nomme la même
     * situation dans l'espace parent et dans « Qui joue ? » ; ce qui suit
     * change, parce que l'un propose d'ajouter un profil et l'autre constate.
     */
    @Test
    fun `les deux vides du parent partagent le titre et pas la phrase`() {
        val espace = VideNomme.ESPACE_PARENT_SANS_ENFANT
        val quiJoue = VideNomme.QUI_JOUE_SANS_ENFANT
        assertEquals(espace.cleDuTitre, quiJoue.cleDuTitre)
        assertNotEquals(espace.cleDuTexte, quiJoue.cleDuTexte)
    }

    /** Un titre qui répète sa propre phrase ne dit rien de plus qu'elle. */
    @Test
    fun `un titre ne repete jamais sa phrase`() {
        for (vide in VideNomme.entries) {
            vide.cleDuTitre?.let { assertNotEquals(it, vide.cleDuTexte, vide.name) }
        }
    }

    // -----------------------------------------------------------------------
    // 4. CHAQUE PHRASE EXISTE VRAIMENT EN BASE
    // -----------------------------------------------------------------------

    @Test
    fun `toutes les cles de vide existent dans le repli francais`() {
        val repli = repliFrancais()
        val cles = VideNomme.entries.flatMap { listOfNotNull(it.cleDuTitre, it.cleDuTexte) }

        val absentes = cles.filterNot { repli.containsKey(it) }
        assertTrue(
            absentes.isEmpty(),
            "clés absentes du repli français (donc de la base) : $absentes",
        )

        val vides = cles.filter { repli[it].isNullOrBlank() }
        assertTrue(vides.isEmpty(), "clés dont le français est vide : $vides")
    }

    /**
     * LE FICHIER DÉCLARÉ EXISTE. La barrière vérifie qu'il MENTIONNE le vide ;
     * ici on vérifie seulement qu'il est là, pour qu'un chemin mal recopié
     * échoue dans l'épreuve rapide et non dans la barrière.
     */
    @Test
    fun `chaque vide declare un fichier qui existe`() {
        val racine = racineDuDepot()
        for (vide in VideNomme.entries) {
            assertTrue(
                File(racine, vide.fichier).isFile,
                "${vide.name} déclare ${vide.fichier}, qui n'existe pas",
            )
        }
    }

    private fun repliFrancais(): Map<String, String> {
        val fichier = File(racineDuDepot(), "packages/i18n/fallback.fr.json")
        assertTrue(fichier.isFile, "repli français introuvable : $fichier")
        return Json.parseToJsonElement(fichier.readText()).jsonObject
            .mapValues { (_, valeur) -> valeur.jsonPrimitive.content }
    }

    /**
     * LA RACINE DU DÉPÔT, REMONTÉE PLUTÔT QUE CODÉE. Gradle lance l'épreuve
     * depuis `apps/android/core` ; un chemin relatif en dur casserait le jour
     * où elle est lancée d'ailleurs.
     */
    private fun racineDuDepot(): File {
        var dossier: File? = File("").absoluteFile
        while (dossier != null && !File(dossier, "pnpm-workspace.yaml").isFile) {
            dossier = dossier.parentFile
        }
        assertTrue(dossier != null, "racine du dépôt introuvable depuis ${File("").absolutePath}")
        return dossier!!
    }
}
