package fr.overlearn.core

import fr.overlearn.core.enfant.ChoixDEntrainement
import fr.overlearn.core.enfant.EffetDuRetour
import fr.overlearn.core.enfant.ExerciceDuJour
import fr.overlearn.core.enfant.LIGNES_DAIDE
import fr.overlearn.core.enfant.LigneDExercice
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.enfant.OffreDeMatiere
import fr.overlearn.core.enfant.SuiteDeLaReprise
import fr.overlearn.core.enfant.SurfaceEnfant
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.core.enfant.numeroComposable
import kotlinx.serialization.json.Json
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/**
 * CE QUE LE MODE ENFANT PROMET, VÉRIFIÉ SANS APPAREIL.
 *
 * Les règles dangereuses sont ici parce qu'elles ne se voient pas à l'écran :
 * l'ordre des numéros d'aide, le fait que le retour arrière ne sorte jamais du
 * mode enfant, et le fait qu'une question sans réponse ne soit pas comptée.
 */
class EnfantTest {
    private val json = Json { ignoreUnknownKeys = true }

    // ------------------------------------------------------- l'exercice du jour

    @Test
    fun une_reponse_tronquee_vaut_rien_aujourd_hui_et_non_une_serie_vide() {
        val vide = json.decodeFromString<ExerciceDuJour>("{}")
        assertFalse(vide.disponible)
        assertFalse(vide.faitAujourdHui)
        assertNull(vide.nombreDeQuestions)
    }

    @Test
    fun l_exercice_du_jour_se_lit_avec_les_noms_de_la_base() {
        val lu = json.decodeFromString<ExerciceDuJour>(
            """{"available":true,"done_today":true,"subject_code":"french",
               "item_count":5,"minutes":7}""",
        )
        assertTrue(lu.disponible)
        assertTrue(lu.faitAujourdHui)
        assertEquals("french", lu.codeDeMatiere)
        assertEquals(5, lu.nombreDeQuestions)
        assertEquals(7, lu.minutes)
    }

    @Test
    fun aucun_zero_n_est_invente_quand_rien_n_est_publie() {
        val rien = json.decodeFromString<ExerciceDuJour>("""{"available":false,"done_today":false}""")
        // Un zéro ici ferait écrire « 0 question · environ 0 min » à l'écran.
        assertNull(rien.nombreDeQuestions)
        assertNull(rien.minutes)
    }

    // ------------------------------------------------------------ les matières

    @Test
    fun une_matiere_se_nomme_dans_la_langue_et_retombe_sur_le_francais() {
        val matiere = json.decodeFromString<Matiere>(
            """{"code":"french","label":{"fr":"Français"},"short_label":{"fr":"Fr"}}""",
        )
        assertEquals("Français", matiere.nom("fr"))
        assertEquals("Français", matiere.nom("en"))
        assertEquals("Fr", matiere.nomCourt("fr"))
    }

    @Test
    fun un_nom_court_absent_retombe_sur_le_nom_long_et_jamais_sur_le_code() {
        val matiere = Matiere(code = "maths", label = null, etiquetteCourte = null)
        assertEquals("maths", matiere.nomCourt("fr"))
    }

    @Test
    fun une_matiere_sans_question_est_montree_mais_n_est_pas_jouable() {
        val offre = OffreDeMatiere(Matiere(code = "english"), nombre = 0)
        assertFalse(offre.jouable)
        // Elle reste dans la liste : la cacher laisserait croire que l'anglais
        // n'existe pas dans le produit.
        val choix = ChoixDEntrainement(offres = listOf(offre), positionnementDisponible = false)
        assertEquals(1, choix.offres.size)
    }

    // --------------------------------------------------- ce qui est montrable

    @Test
    fun une_question_sans_reponse_n_est_pas_comptee() {
        val sansChoix = json.decodeFromString<LigneDExercice>(
            """{"id":"x","content":{"fr":{"prompt":"Pourquoi ?","choices":[]}}}""",
        )
        assertFalse(sansChoix.montrable("fr"))

        val sansConsigne = json.decodeFromString<LigneDExercice>(
            """{"id":"y","content":{"fr":{"prompt":"","choices":[{"id":"a","label":"A"}]}}}""",
        )
        assertFalse(sansConsigne.montrable("fr"))
    }

    @Test
    fun la_langue_manquante_retombe_sur_le_francais_en_entier() {
        val ligne = json.decodeFromString<LigneDExercice>(
            """{"id":"z","content":{"fr":{"prompt":"Pourquoi ?",
               "choices":[{"id":"a","label":"Parce que"}]}}}""",
        )
        // Tout ou rien : la consigne ET les réponses viennent du français.
        assertTrue(ligne.montrable("en"))
    }

    @Test
    fun une_ligne_sans_contenu_n_est_jamais_montrable() {
        assertFalse(LigneDExercice(id = "vide", content = null).montrable("fr"))
    }

    @Test
    fun l_entrainement_ne_demande_pas_le_positionnement() {
        // Le test de positionnement ne dépend d'aucune matière : il est lu à
        // part, et il ne doit pas gonfler le compte d'une matière.
        assertEquals(
            listOf(TypeDExercice.REFORMULATION, TypeDExercice.COMPREHENSION),
            TypeDExercice.ENTRAINEMENT,
        )
        assertFalse(TypeDExercice.POSITIONNEMENT in TypeDExercice.ENTRAINEMENT)
    }

    // ---------------------------------------------------------------- l'aide

    @Test
    fun l_enfance_en_danger_est_en_premier() {
        assertEquals("help.line.119.number", LIGNES_DAIDE.first().cleDuNumero)
        assertEquals(
            listOf("help.line.119.number", "help.line.3114.number", "help.line.15.number"),
            LIGNES_DAIDE.map { it.cleDuNumero },
        )
    }

    @Test
    fun un_numero_qui_n_est_pas_fait_que_de_chiffres_n_est_pas_compose() {
        assertEquals("119", numeroComposable("119"))
        // Une traduction fantaisiste ne doit pas faire composer n'importe quoi.
        assertNull(numeroComposable("1 19"))
        assertNull(numeroComposable("01 19 ou 15"))
        assertNull(numeroComposable(""))
    }

    // ------------------------------------------------- les surfaces et le retour

    @Test
    fun l_aide_passe_devant_tout() {
        assertEquals(
            SurfaceEnfant.AIDE,
            SurfaceEnfant.depuis(aideOuverte = true, choixOuvert = true),
        )
        assertEquals(
            SurfaceEnfant.CHOIX_DE_MATIERE,
            SurfaceEnfant.depuis(aideOuverte = false, choixOuvert = true),
        )
        assertEquals(
            SurfaceEnfant.ACCUEIL,
            SurfaceEnfant.depuis(aideOuverte = false, choixOuvert = false),
        )
    }

    @Test
    fun le_retour_ne_fait_jamais_sortir_du_mode_enfant() {
        // C'est LA règle du mode enfant sur Android, et elle n'a pas
        // d'équivalent iOS : aucune surface ne rend « sortir ».
        assertEquals(
            EffetDuRetour.METTRE_EN_ARRIERE_PLAN,
            EffetDuRetour.depuis(SurfaceEnfant.ACCUEIL),
        )
        for (surface in listOf(SurfaceEnfant.CHOIX_DE_MATIERE, SurfaceEnfant.AIDE)) {
            assertEquals(EffetDuRetour.REVENIR_A_L_ACCUEIL, EffetDuRetour.depuis(surface))
        }

        // LA LECTURE EST LA SEULE SURFACE QUI A UN PARENT AUTRE QUE L'ACCUEIL :
        // depuis une ressource ouverte, le retour ramène à la BIBLIOTHÈQUE. Un
        // enfant qui ferme un texte en ouvre souvent un autre ; le renvoyer à
        // l'accueil lui ferait refaire deux gestes.
        assertEquals(EffetDuRetour.REVENIR_AUX_COURS, EffetDuRetour.depuis(SurfaceEnfant.LECTURE))
        assertEquals(EffetDuRetour.REVENIR_A_L_ACCUEIL, EffetDuRetour.depuis(SurfaceEnfant.COURS))

        // ET L'ARRIÈRE-PLAN RESTE LE PRIVILÈGE DE L'ACCUEIL. C'est la forme
        // utile de la règle : partout ailleurs, le retour mène à un écran du
        // mode enfant, donc aucune surface ne fait sortir.
        for (surface in SurfaceEnfant.entries) {
            val effet = EffetDuRetour.depuis(surface)
            if (surface == SurfaceEnfant.ACCUEIL) {
                assertEquals(EffetDuRetour.METTRE_EN_ARRIERE_PLAN, effet)
            } else {
                // La règle ne nomme PAS les destinations une par une : A5 en a
                // ajouté une (la galerie des badges revient aux progrès), et
                // une liste écrite en dur aurait fait échouer ce test pour une
                // raison qui n'est pas la sienne. Ce qui compte est qu'aucune
                // surface autre que l'accueil ne mette l'application en
                // arrière-plan — donc qu'aucune ne fasse sortir.
                assertTrue(
                    effet != EffetDuRetour.METTRE_EN_ARRIERE_PLAN,
                    "La surface $surface sort du mode enfant au retour arrière.",
                )
            }
        }
    }

    @Test
    fun la_lecture_passe_devant_la_bibliotheque_et_l_aide_devant_tout() {
        // La liste reste ouverte DERRIÈRE la ressource : le retour y ramène.
        assertEquals(
            SurfaceEnfant.LECTURE,
            SurfaceEnfant.depuis(
                aideOuverte = false,
                choixOuvert = false,
                coursOuverts = true,
                lectureOuverte = true,
            ),
        )
        assertEquals(
            SurfaceEnfant.COURS,
            SurfaceEnfant.depuis(aideOuverte = false, choixOuvert = false, coursOuverts = true),
        )
        // Un enfant qui a besoin du 119 ne doit pas avoir à finir sa page.
        assertEquals(
            SurfaceEnfant.AIDE,
            SurfaceEnfant.depuis(
                aideOuverte = true,
                choixOuvert = false,
                coursOuverts = true,
                lectureOuverte = true,
            ),
        )
    }

    // ------------------------------------------- la reprise du mode enfant

    /**
     * UNE PANNE N'EST PAS UNE DISPARITION (ADR 0083). C'est la fuite de la
     * première version : un réseau coupé pendant la relecture ramenait à
     * « Qui joue ? » sans code.
     */
    @Test
    fun une_reprise_qui_n_aboutit_pas_reste_en_mode_enfant() {
        assertEquals(SuiteDeLaReprise.NOUVEL_ESSAI, SuiteDeLaReprise.depuis(null, "lina"))
    }

    @Test
    fun un_profil_relu_reprend_et_un_profil_disparu_passe_par_le_code() {
        assertEquals(
            SuiteDeLaReprise.MODE_ENFANT,
            SuiteDeLaReprise.depuis(listOf("noe", "lina"), "lina"),
        )
        assertEquals(
            SuiteDeLaReprise.PORTE_DU_CODE,
            SuiteDeLaReprise.depuis(listOf("noe"), "lina"),
        )
        // Une liste VIDE est une réponse, pas une panne : la famille n'a plus
        // d'enfant, et réessayer ne ferait revenir personne.
        assertEquals(
            SuiteDeLaReprise.PORTE_DU_CODE,
            SuiteDeLaReprise.depuis(emptyList(), "lina"),
        )
    }
}
