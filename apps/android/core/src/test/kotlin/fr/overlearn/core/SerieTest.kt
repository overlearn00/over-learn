package fr.overlearn.core

import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.LigneDeQuestion
import fr.overlearn.core.enfant.ResultatDeTentative
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.core.enfant.VueDeSerie
import fr.overlearn.core.i18n.OverlearnLocale
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNotNull
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertThrows
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/**
 * LE LECTEUR DE SÉRIE, VÉRIFIÉ SANS APPAREIL.
 *
 * Ces tests défendent ce qui ne se voit PAS à l'écran : qu'aucune conclusion de
 * la base n'est recalculée ici, qu'une réponse qu'on ne sait pas lire est
 * refusée plutôt que devinée, et que le compte « 3 sur 5 » tombe juste.
 */
class SerieTest {
    private val json = Json { ignoreUnknownKeys = true }

    private fun question(
        id: String,
        settled: Boolean,
        choix: String = """[{"id":"a","label":"A"},{"id":"b","label":"B"}]""",
        consigne: String = "Que fait Lina ?",
        langue: String = "fr",
    ): String = """
        {
          "id": "$id", "type": "comprehension", "subject_code": "francais",
          "content": {"$langue": {"prompt": "$consigne", "explanation": "Parce que.",
                      "choices": $choix}},
          "tries": 0, "correct": false, "skipped": false, "settled": $settled
        }
    """.trimIndent()

    private fun vue(
        items: String,
        enCours: String? = "q1",
        reglees: Int = 0,
        total: Int = 2,
        finLe: String? = null,
    ): String = """
        {
          "session": {"id": "s1", "child_id": "c1", "kind": "practice",
                      "level_code": "cp", "ended_at": ${finLe?.let { "\"$it\"" } ?: "null"}},
          "ended": ${finLe != null}, "max_tries": 2, "show_timer": false,
          "items": $items, "settled_count": $reglees, "total": $total,
          "current_exercise_id": ${enCours?.let { "\"$it\"" } ?: "null"}
        }
    """.trimIndent()

    // ------------------------------------------- ce qui n'a pas de repli

    @Test
    fun une_question_sans_settled_est_refusee_au_lieu_d_etre_devinee() {
        // C'est LA conclusion que la migration a déplacée en SQL. Un repli
        // « faux si le champ manque » reposerait une question déjà réglée, et
        // recréerait ici la règle qu'on vient d'enlever.
        val sansSettled = """
            {"id":"q1","type":"comprehension","subject_code":"francais",
             "content":{"fr":{"prompt":"P","choices":[{"id":"a","label":"A"}]}}}
        """.trimIndent()
        assertThrows(SerializationException::class.java) {
            json.decodeFromString<LigneDeQuestion>(sansSettled)
        }
    }

    @Test
    fun une_vue_sans_plafond_d_essais_est_refusee_au_lieu_d_en_inventer_un() {
        // `app_setting_int` porte son propre défaut : un repli ici serait un
        // SECOND réglage, qui divergerait le jour où Aïda change le premier.
        val sansPlafond = """
            {"session":{"id":"s1"},"items":[],"settled_count":0,"total":0}
        """.trimIndent()
        assertThrows(SerializationException::class.java) {
            json.decodeFromString<VueDeSerie>(sansPlafond)
        }
    }

    // --------------------------------------------- ce que la base désigne

    @Test
    fun la_question_en_cours_est_celle_que_la_base_designe_et_non_la_premiere_non_reglee() {
        // La base désigne q2 alors que q1 n'est PAS réglée : si ce code
        // recalculait « la première non réglée », il poserait q1. C'est tout
        // l'objet du lot.
        val serie = json.decodeFromString<VueDeSerie>(
            vue(
                items = "[${question("q1", settled = false)}, ${question("q2", settled = false)}]",
                enCours = "q2",
            ),
        ).dansLaLangue(OverlearnLocale.FR)

        assertEquals("q2", serie.enCours?.question?.id)
    }

    @Test
    fun une_serie_close_n_a_plus_de_question_en_cours() {
        val serie = json.decodeFromString<VueDeSerie>(
            vue(items = "[${question("q1", settled = true)}]", enCours = null, finLe = "2026-12-09T10:00:00Z"),
        ).dansLaLangue(OverlearnLocale.FR)

        assertTrue(serie.session.close)
        assertNull(serie.enCours)
        assertTrue(serie.finie)
    }

    @Test
    fun une_question_en_cours_inconnue_de_la_liste_ne_fait_pas_apparaitre_une_question() {
        // La question désignée a été dépubliée entre deux lectures : la série
        // est finie, et surtout l'écran ne pose pas une autre question à sa
        // place.
        val serie = json.decodeFromString<VueDeSerie>(
            vue(items = "[${question("q1", settled = true)}]", enCours = "disparue"),
        ).dansLaLangue(OverlearnLocale.FR)

        assertNull(serie.enCours)
        assertTrue(serie.finie)
    }

    // ------------------------------------------------ le compte « 3 sur 5 »

    @Test
    fun le_denominateur_compte_les_questions_montrables_et_non_le_total_de_la_base() {
        // La base dit « 2 ». L'une des deux n'a aucune réponse : elle est
        // écartée au décodage, donc l'écran annoncerait « sur 2 » en n'ayant
        // qu'une question à poser.
        val serie = json.decodeFromString<VueDeSerie>(
            vue(
                items = "[${question("q1", settled = false)}, " +
                    "${question("q2", settled = false, choix = "[]")}]",
                total = 2,
            ),
        ).dansLaLangue(OverlearnLocale.FR)

        assertEquals(1, serie.total)
        assertEquals(1, serie.questions.size)
    }

    @Test
    fun une_serie_vide_ne_divise_pas_par_zero() {
        val serie = json.decodeFromString<VueDeSerie>(vue(items = "[]", enCours = null, total = 0))
            .dansLaLangue(OverlearnLocale.FR)

        assertEquals(0f, serie.avancement)
        assertTrue(serie.finie)
    }

    @Test
    fun l_avancement_est_celui_de_la_base_rapporte_aux_questions_montrables() {
        val serie = json.decodeFromString<VueDeSerie>(
            vue(
                items = "[${question("q1", settled = true)}, ${question("q2", settled = false)}]",
                enCours = "q2",
                reglees = 1,
            ),
        ).dansLaLangue(OverlearnLocale.FR)

        assertEquals(0.5f, serie.avancement)
    }

    // ------------------------------------------------------- la langue

    @Test
    fun la_langue_manquante_retombe_sur_le_francais_en_entier() {
        // TOUT OU RIEN : une consigne anglaise avec des réponses françaises
        // serait pire que du français en entier.
        val serie = json.decodeFromString<VueDeSerie>(
            vue(items = "[${question("q1", settled = false)}]"),
        ).dansLaLangue(OverlearnLocale.EN)

        val posee = serie.enCours?.question
        assertNotNull(posee)
        assertTrue(posee!!.consigne.contains("Lina"))
        assertEquals(listOf("A", "B"), posee.choix.map { it.libelle })
    }

    @Test
    fun une_question_sans_consigne_n_est_pas_une_question() {
        val serie = json.decodeFromString<VueDeSerie>(
            vue(items = "[${question("q1", settled = false, consigne = "")}]"),
        ).dansLaLangue(OverlearnLocale.FR)

        assertTrue(serie.questions.isEmpty())
    }

    @Test
    fun un_type_inconnu_ecarte_la_question_au_lieu_d_en_inventer_un() {
        val typeInconnu = """
            {"id":"q1","type":"devinette","subject_code":"francais",
             "content":{"fr":{"prompt":"P","choices":[{"id":"a","label":"A"}]}},
             "settled":false}
        """.trimIndent()
        val ligne = json.decodeFromString<LigneDeQuestion>(typeInconnu)
        assertNull(ligne.localisee(OverlearnLocale.FR))
    }

    @Test
    fun le_type_connu_est_rendu_tel_quel() {
        val ligne = json.decodeFromString<LigneDeQuestion>(question("q1", settled = false))
        assertEquals(TypeDExercice.COMPREHENSION, ligne.localisee(OverlearnLocale.FR)?.type)
    }

    // --------------------------------------------- la jointure du texte

    @Test
    fun la_jointure_du_texte_se_lit_en_objet_comme_en_tableau() {
        val enObjet = """
            {"id":"q1","type":"comprehension","subject_code":"francais","text_id":"t1",
             "texts":{"slug":"les-courses"},
             "content":{"fr":{"prompt":"P","choices":[{"id":"a","label":"A"}]}},
             "settled":false}
        """.trimIndent()
        val enTableau = enObjet.replace(
            """"texts":{"slug":"les-courses"}""",
            """"texts":[{"slug":"les-courses"}]""",
        )
        val sansTexte = enObjet.replace(""""texts":{"slug":"les-courses"},""", """"texts":null,""")

        assertEquals(
            "les-courses",
            json.decodeFromString<LigneDeQuestion>(enObjet).localisee(OverlearnLocale.FR)?.slugDuTexte,
        )
        assertEquals(
            "les-courses",
            json.decodeFromString<LigneDeQuestion>(enTableau).localisee(OverlearnLocale.FR)?.slugDuTexte,
        )
        // Un texte absent ne fait pas disparaître la question : il retire
        // seulement le bouton « relire le texte ».
        val sans = json.decodeFromString<LigneDeQuestion>(sansTexte).localisee(OverlearnLocale.FR)
        assertNotNull(sans)
        assertNull(sans!!.slugDuTexte)
    }

    // ------------------------------------------------ ce que la base répond

    @Test
    fun un_saut_se_lit_dans_outcome_et_non_dans_l_absence_d_erreur() {
        val saut = json.decodeFromString<ResultatDeTentative>(
            """{"is_correct":false,"tries_left":1,"outcome":"skipped","auto_skipped":true}""",
        )
        assertTrue(saut.sautee)
        assertTrue(saut.sautAutomatique)

        val repondu = json.decodeFromString<ResultatDeTentative>(
            """{"is_correct":true,"tries_left":1,"outcome":"answered"}""",
        )
        assertFalse(repondu.sautee)
        assertTrue(repondu.correcte)
    }

    @Test
    fun zero_sur_zero_n_est_pas_un_sans_faute() {
        // Une série dont rien n'a été commencé ne mérite pas « Tout juste, du
        // début à la fin ».
        assertFalse(ChiffresDeLEnfant(questionsCommencees = 0, solved = 0).sansFaute)
        assertTrue(ChiffresDeLEnfant(questionsCommencees = 2, solved = 2).sansFaute)
        assertFalse(ChiffresDeLEnfant(questionsCommencees = 2, solved = 1).sansFaute)
    }

    @Test
    fun les_chiffres_tronques_valent_zero_et_non_une_erreur() {
        // L'enfant a travaillé : son écran de fin s'affiche, même si la lecture
        // des chiffres est partielle.
        val chiffres = json.decodeFromString<ChiffresDeLEnfant>("{}")
        assertEquals(0, chiffres.questionsCommencees)
        assertEquals(0, chiffres.trouvees)
    }
}
