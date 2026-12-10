package fr.overlearn.core

import fr.overlearn.core.enfant.CeQueLaVoixLit
import fr.overlearn.core.enfant.EtatDeLaVoix
import fr.overlearn.core.enfant.VITESSE_MOTEUR_MAXIMALE
import fr.overlearn.core.enfant.VITESSE_MOTEUR_MINIMALE
import fr.overlearn.core.enfant.VITESSE_MOTEUR_NORMALE
import fr.overlearn.core.enfant.arret
import fr.overlearn.core.enfant.demarrage
import fr.overlearn.core.enfant.fin
import fr.overlearn.core.enfant.motsDeLecture
import fr.overlearn.core.enfant.rangPrononce
import fr.overlearn.core.enfant.progression
import fr.overlearn.core.enfant.vitesseDuMoteur
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/**
 * CE QUE CES ÉPREUVES VÉRIFIENT — ET CE QU'ELLES NE PEUVENT PAS VÉRIFIER.
 *
 * Elles ne font sortir aucun son : `TextToSpeech` est une classe d'Android, et
 * ce module est du Kotlin pur, sans appareil (ADR 0073). C'est précisément
 * pourquoi la part de la voix qui RAISONNE vit ici et non dans `:app` — la
 * conversion de vitesse, l'état du bouton, le mot à surligner, le repli quand
 * aucun moteur n'est installé. Ce qui reste dans `:app` est du câblage :
 * demander un énoncé au moteur, et retransmettre ses annonces à ces
 * fonctions-ci.
 *
 * Ce qui demande une oreille — que la voix soit française, qu'elle soit
 * audible, que le surlignage tombe au bon moment — est nommé dans la PR du lot
 * A8 pour une session avec appareil. Aucune épreuve ici ne le prétend.
 */
class VoixTest {

    // -----------------------------------------------------------------------
    // 1. LA VITESSE : un facteur de la base, ramené dans l'échelle du moteur
    // -----------------------------------------------------------------------

    /**
     * LE CŒUR DU SUJET, ET LE DÉFAUT QU'IL ÉVITE.
     *
     * Le réglage enregistré est un FACTEUR autour de 1 (le web écrit
     * `utterance.rate = preferences.rate`). Android veut, lui, une valeur où
     * 1.0 est la vitesse normale : le facteur s'y traduit en multipliant la
     * vitesse normale du moteur, exactement comme iOS multiplie
     * `AVSpeechUtteranceDefaultSpeechRate`.
     */
    @Test
    fun `le facteur neutre donne la vitesse normale du moteur`() {
        assertEquals(VITESSE_MOTEUR_NORMALE, vitesseDuMoteur(1.0))
    }

    @Test
    fun `un facteur bas donne une voix plus lente, un facteur haut une voix plus rapide`() {
        assertTrue(
            vitesseDuMoteur(0.6) < VITESSE_MOTEUR_NORMALE,
            "un facteur sous 1 doit ralentir la voix",
        )
        assertTrue(
            vitesseDuMoteur(1.4) > VITESSE_MOTEUR_NORMALE,
            "un facteur au-dessus de 1 doit accélérer la voix",
        )
        // Et l'ordre est tenu sur toute la plage utile : deux réglages voisins
        // ne doivent pas rendre la même voix.
        assertTrue(vitesseDuMoteur(0.6) < vitesseDuMoteur(0.9))
        assertTrue(vitesseDuMoteur(0.9) < vitesseDuMoteur(1.4))
    }

    /**
     * LES BORNES DU MOTEUR NE SONT PAS LES BORNES DU RÉGLAGE, et les deux
     * doivent exister.
     *
     * `set_reading_preferences` ramène la préférence entre 0,5 et 1,4 pour les
     * trois clients (ADR 0059) : c'est LA règle, et elle n'est pas réécrite
     * ici. Ces bornes-ci disent autre chose — ce que le moteur du téléphone
     * sait faire. Une valeur écrite en base avant un élargissement de borne,
     * ou une préférence lue hors ligne depuis un défaut ancien, ne doit pas
     * donner une voix inaudible.
     */
    @Test
    fun `un facteur absurde est ramene dans ce que le moteur sait faire`() {
        assertEquals(VITESSE_MOTEUR_MINIMALE, vitesseDuMoteur(0.01))
        assertEquals(VITESSE_MOTEUR_MINIMALE, vitesseDuMoteur(-3.0))
        assertEquals(VITESSE_MOTEUR_MAXIMALE, vitesseDuMoteur(4.0))
        assertEquals(VITESSE_MOTEUR_MAXIMALE, vitesseDuMoteur(100.0))
    }

    /**
     * ZÉRO, NaN ET L'INFINI NE SONT PAS DES VITESSES.
     *
     * Un JSON malformé, une division faite ailleurs, un défaut mal lu : la
     * valeur arrive. `coerceIn` ne rattrape PAS `NaN` — toute comparaison avec
     * `NaN` est fausse, donc la borne le laisse passer tel quel, et
     * `setSpeechRate(NaN)` rend une voix muette sans message.
     */
    @Test
    fun `une vitesse qui n'est pas un nombre retombe sur la vitesse normale`() {
        assertEquals(VITESSE_MOTEUR_NORMALE, vitesseDuMoteur(Double.NaN))
        assertEquals(VITESSE_MOTEUR_NORMALE, vitesseDuMoteur(Double.POSITIVE_INFINITY))
        assertEquals(VITESSE_MOTEUR_NORMALE, vitesseDuMoteur(Double.NEGATIVE_INFINITY))
        assertEquals(VITESSE_MOTEUR_MINIMALE, vitesseDuMoteur(0.0))
    }

    /**
     * LA PLAGE QUE LA BASE AUTORISE TIENT ENTIÈREMENT DANS CELLE DU MOTEUR.
     *
     * Si ce n'était pas le cas, un enfant pousserait son réglage au maximum
     * permis par la base et n'entendrait aucune différence après un certain
     * cran : le bouton bougerait, la voix non.
     */
    @Test
    fun `aucune valeur permise par la base n'est ecretee par le moteur`() {
        for (cran in 5..14) {
            val facteur = cran / 10.0
            val vitesse = vitesseDuMoteur(facteur)
            assertTrue(
                vitesse > VITESSE_MOTEUR_MINIMALE || facteur == 0.5,
                "le facteur $facteur ne doit pas être écrêté par le bas",
            )
            assertTrue(
                vitesse < VITESSE_MOTEUR_MAXIMALE,
                "le facteur $facteur ne doit pas être écrêté par le haut",
            )
        }
    }

    // -----------------------------------------------------------------------
    // 2. LE MOT À SURLIGNER
    // -----------------------------------------------------------------------

    /**
     * LE MOT VIENT DU MOTEUR, PAS D'UNE MINUTERIE.
     *
     * `UtteranceProgressListener.onRangeStart` annonce une position en UTF-16
     * dans le texte envoyé. Le mot surligné est le DERNIER dont le début ne
     * dépasse pas cette position.
     */
    @Test
    fun `la position annoncee par le moteur designe le mot en cours`() {
        val corps = "Lina choisit des pâtes."
        val mots = motsDeLecture(corps)
        assertEquals(0, rangPrononce(mots, 0))
        assertEquals(0, rangPrononce(mots, corps.indexOf("Lina")))
        assertEquals(1, rangPrononce(mots, corps.indexOf("choisit")))
        assertEquals(2, rangPrononce(mots, corps.indexOf("des")))
        assertEquals(3, rangPrononce(mots, corps.indexOf("pâtes")))
    }

    /**
     * UNE POSITION TOMBÉE DANS UN BLANC GARDE LE MOT PRÉCÉDENT.
     *
     * Les blancs sont des morceaux comme les autres dans `motsDeLecture`, mais
     * leur rang est `-1` : prendre le dernier morceau sans regarder
     * `estUnMot` ferait disparaître le surlignage à chaque espace, en
     * clignotant. Le mot reste donc allumé jusqu'au suivant.
     */
    @Test
    fun `une position dans un blanc garde le mot precedent allume`() {
        val corps = "Lina choisit"
        val mots = motsDeLecture(corps)
        assertEquals(0, rangPrononce(mots, corps.indexOf(' ')))
    }

    /**
     * UNE POSITION HORS DU TEXTE N'ALLUME RIEN PLUTÔT QUE N'IMPORTE QUOI.
     *
     * Un moteur qui annonce une position négative — ils le font — ne doit pas
     * désigner le premier mot d'une phrase qui n'a pas commencé.
     */
    @Test
    fun `une position negative n'allume aucun mot`() {
        assertNull(rangPrononce(motsDeLecture("Lina choisit"), -1))
        assertNull(rangPrononce(emptyList(), 0))
    }

    /**
     * LA POSITION EST COMPTÉE EN UTF-16, comme `MotDeLecture.debut` le dit.
     *
     * Un emoji dans un texte d'Aïda occupe deux unités UTF-16 pour un seul
     * caractère Kotlin de surrogate : compter en caractères décalerait tout ce
     * qui suit.
     */
    @Test
    fun `le decalage suit l'UTF-16 et non le nombre de caracteres`() {
        val corps = "🙂 bonjour toi"
        val mots = motsDeLecture(corps)
        // « bonjour » commence après l'emoji (2 unités) et son espace.
        assertEquals(1, rangPrononce(mots, 3))
        assertEquals(2, rangPrononce(mots, 11))
    }

    // -----------------------------------------------------------------------
    // 3. L'ÉTAT DU BOUTON — et le défaut D2 relevé sur iOS
    // -----------------------------------------------------------------------

    private val muette = EtatDeLaVoix(disponible = true)

    @Test
    fun `sans moteur installe, rien ne demarre`() {
        val absente = EtatDeLaVoix(disponible = false)
        val apres = absente.demarrage("e1", CeQueLaVoixLit.LaPage)
        assertNull(apres.lu, "un appareil sans voix ne doit pas se croire en train de lire")
        assertNull(apres.enonce)
        assertFalse(apres.litLaPage)
    }

    @Test
    fun `lire la page allume le bouton Arreter`() {
        val apres = muette.demarrage("e1", CeQueLaVoixLit.LaPage)
        assertTrue(apres.litLaPage)
        assertEquals("e1", apres.enonce)
    }

    /**
     * TOUCHER UN MOT N'EST PAS LANCER LA LECTURE DE LA PAGE.
     *
     * Le web l'a tranché à la revue de la phase D : changer « Écouter » en
     * « Arrêter la lecture » parce qu'un mot a été touché trompe sur ce que le
     * bouton arrêterait. Le mot touché est quand même surligné : c'est lui
     * qu'on entend.
     */
    @Test
    fun `toucher un mot ne transforme pas Ecouter en Arreter`() {
        val apres = muette.demarrage("e1", CeQueLaVoixLit.UnMot(4))
        assertFalse(apres.litLaPage, "le bouton de page ne doit pas changer pour un mot")
        assertEquals(4, apres.motPrononce)
    }

    /**
     * LE DÉFAUT D2 D'IOS, ÉCRIT EN ÉPREUVE.
     *
     * Deux lectures enchaînées : la première est coupée par la seconde, et sa
     * fin arrive APRÈS que la seconde a commencé. Si la fin du premier énoncé
     * éteignait l'état sans regarder À QUI elle appartient, le bouton
     * afficherait « Écouter » pendant que la voix parle encore.
     */
    @Test
    fun `la fin d'une lecture deja remplacee n'eteint pas la suivante`() {
        val premiere = muette.demarrage("e1", CeQueLaVoixLit.LaPage)
        val seconde = premiere.demarrage("e2", CeQueLaVoixLit.LaPage)
        val apres = seconde.fin("e1")
        assertTrue(apres.litLaPage, "la fin de l'énoncé remplacé ne doit rien éteindre")
        assertEquals("e2", apres.enonce)
    }

    @Test
    fun `la fin de la lecture en cours eteint le bouton`() {
        val apres = muette.demarrage("e1", CeQueLaVoixLit.LaPage).fin("e1")
        assertFalse(apres.litLaPage)
        assertNull(apres.lu)
        assertNull(apres.motPrononce)
        assertNull(apres.enonce)
    }

    /** Une progression annoncée par un énoncé périmé ne déplace pas le surlignage. */
    @Test
    fun `une progression d'un enonce perime ne deplace pas le surlignage`() {
        val etat = muette
            .demarrage("e1", CeQueLaVoixLit.LaPage)
            .progression("e1", 3)
            .demarrage("e2", CeQueLaVoixLit.LaPage)
            .progression("e2", 0)
        val apres = etat.progression("e1", 12)
        assertEquals(0, apres.motPrononce)
    }

    @Test
    fun `arreter eteint tout, quel que soit l'enonce en cours`() {
        val apres = muette
            .demarrage("e1", CeQueLaVoixLit.LaPage)
            .progression("e1", 7)
            .arret()
        assertNull(apres.lu)
        assertNull(apres.enonce)
        assertNull(apres.motPrononce)
        assertTrue(apres.disponible, "arrêter la voix ne la désinstalle pas")
    }

    /**
     * LA CLÉ DU BOUTON EST UNE CLÉ, JAMAIS UNE PHRASE. Aucune n'est inventée :
     * `speech.listen` et `speech.stop` existent en base et servent déjà au web
     * et à iOS.
     */
    @Test
    fun `le bouton annonce ce qu'il fera, pas ce qui se passe`() {
        assertEquals("speech.listen", muette.cleDuBouton)
        assertEquals("speech.stop", muette.demarrage("e1", CeQueLaVoixLit.LaPage).cleDuBouton)
        assertEquals(
            "speech.listen",
            muette.demarrage("e1", CeQueLaVoixLit.UnMot(2)).cleDuBouton,
            "un mot touché ne change pas la commande de la page",
        )
    }
}
