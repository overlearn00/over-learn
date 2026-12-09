package fr.overlearn.core

import fr.overlearn.core.enfant.AccessoireDAvatar
import fr.overlearn.core.enfant.CategorieDAvatar
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.enfant.FondDAvatar
import fr.overlearn.core.enfant.FormeDAvatar
import fr.overlearn.core.enfant.FormeDeCheveux
import fr.overlearn.core.enfant.LigneARevoir
import fr.overlearn.core.enfant.LigneDeBadge
import fr.overlearn.core.enfant.LigneDeBadgeGagne
import fr.overlearn.core.enfant.LigneDePieceDAvatar
import fr.overlearn.core.enfant.MessageDAvatar
import fr.overlearn.core.enfant.StyleDeTenue
import fr.overlearn.core.enfant.badgesDeLEnfant
import fr.overlearn.core.enfant.horodatageDeBadge
import fr.overlearn.core.enfant.piecesDAvatar
import fr.overlearn.core.i18n.OverlearnLocale
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import kotlinx.serialization.json.Json
import org.junit.jupiter.api.DisplayName
import org.junit.jupiter.api.Nested
import org.junit.jupiter.api.Test

/**
 * CE QUE LA BASE REND VRAIMENT — et non ce que le Kotlin croit recevoir.
 *
 * Chaque test de décodage part du JSON BRUT d'une fonction SQL, recopié d'après
 * sa migration, et jamais d'un objet Kotlin encodé puis relu. La raison est un
 * défaut réel du lot A4 : `resource_pages` rendait des chaînes là où le modèle
 * attendait des objets par langue, le lecteur était cassé sur TOUTES les
 * ressources, et les tests passaient — ils encodaient la forme fausse avant de
 * la décoder, donc ils ne vérifiaient que l'aller-retour du client.
 *
 * Les migrations lues pour écrire ce fichier :
 *
 *   - `20261110180000_child_metrics.sql` — les huit clés et `by_subject` ;
 *   - `20261111141000_child_to_review.sql` — `prompt` en FRANÇAIS, pas par langue ;
 *   - `20261107090100_badges_rules.sql` + `20261106090300_content.sql` — badges ;
 *   - `20261107090200_avatar_items.sql` — catalogue, catégories, déblocage ;
 *   - `20261111090000_avatar_message_today.sql` — `{key, params}`.
 */
@DisplayName("Progression, badges et avatar")
class RecompenseTest {

    private val json = Json { ignoreUnknownKeys = true }
    private val fr = OverlearnLocale.DEFAULT

    @Nested
    @DisplayName("child_metrics")
    inner class Chiffres {

        /** Le `jsonb_build_object` de la fonction, clé pour clé. */
        private val reponseDeLaFonction = """
            {
              "exercises_attempted": 7,
              "solved": 5,
              "solved_first_try": 3,
              "solved_without_hints": 4,
              "hints_used": 2,
              "abandoned": 1,
              "minutes_spent": 12.5,
              "by_subject": {
                "math": {"attempted": 4, "solved": 3},
                "fr": {"attempted": 3, "solved": 2}
              }
            }
        """

        @Test
        fun `les huit chiffres sont lus tels que la fonction les rend`() {
            val chiffres = json.decodeFromString<ChiffresDeLEnfant>(reponseDeLaFonction)

            assertEquals(7, chiffres.questionsCommencees)
            assertEquals(5, chiffres.trouvees)
            assertEquals(3, chiffres.trouveesDuPremierCoup)
            assertEquals(4, chiffres.trouveesSansAide)
            assertEquals(2, chiffres.aidesUtilisees)
            assertEquals(1, chiffres.abandoned)
            // Une décimale : `round(sum/60000.0, 1)` en SQL. Lue en entier,
            // « 12,5 minutes » deviendrait 12 sans que rien ne le signale.
            assertEquals(12.5, chiffres.minutes)
            assertEquals(4, chiffres.parMatiere["math"]?.attempted)
            assertEquals(2, chiffres.parMatiere["fr"]?.solved)
        }

        @Test
        fun `un enfant qui n'a rien fait rend des zéros et une carte vide`() {
            // `coalesce(v_result, '{}'::jsonb)` : la fonction peut rendre un
            // objet vide, et l'écran doit l'afficher comme « rien encore ».
            val chiffres = json.decodeFromString<ChiffresDeLEnfant>("{}")

            assertEquals(0, chiffres.questionsCommencees)
            assertEquals(0.0, chiffres.minutes)
            assertTrue(chiffres.parMatiere.isEmpty())
            assertFalse(chiffres.sansFaute, "« 0 sur 0 » n'est pas un sans-faute")
        }

        @Test
        fun `by_subject absent ne fait pas échouer la lecture`() {
            // La série de fin de série appelle la même fonction avec une série :
            // les clés sont les mêmes, mais un défaut manquant casserait l'écran
            // d'A3b, déjà en production dans l'application.
            val chiffres = json.decodeFromString<ChiffresDeLEnfant>(
                """{"exercises_attempted": 2, "solved": 2}""",
            )

            assertTrue(chiffres.sansFaute)
            assertTrue(chiffres.parMatiere.isEmpty())
        }
    }

    @Nested
    @DisplayName("child_to_review")
    inner class ARevoir {

        /** `jsonb_agg` de `jsonb_build_object(...)`, avec `prompt` déjà en français. */
        private val reponseDeLaFonction = """
            [
              {
                "exercise_id": "11111111-1111-4111-8111-111111111111",
                "subject_code": "math",
                "type": "comprehension",
                "prompt": "Combien de parts reste-t-il ?",
                "last_seen_at": "2026-12-08T09:30:00+00:00"
              }
            ]
        """

        @Test
        fun `la consigne arrive en chaîne, pas en objet par langue`() {
            val lignes = json.decodeFromString<List<LigneARevoir>>(reponseDeLaFonction)
            val question = lignes.single().question()

            assertEquals("Combien de parts reste-t-il ?", question?.consigne)
            assertEquals("math", question?.codeDeMatiere)
        }

        @Test
        fun `une ligne sans consigne est écartée, pas affichée vide`() {
            // `e.content #>> '{fr,prompt}'` peut rendre `null` si un exercice
            // n'a pas de consigne française : une carte vide ressemblerait à
            // une panne de l'application.
            val lignes = json.decodeFromString<List<LigneARevoir>>(
                """[{"exercise_id": "a", "subject_code": "fr", "prompt": null}]""",
            )

            assertNull(lignes.single().question())
        }
    }

    @Nested
    @DisplayName("Les badges")
    inner class Badges {

        private val catalogue = json.decodeFromString<List<LigneDeBadge>>(
            """
            [
              {"code": "first-step", "label": {"fr": "Premier pas"},
               "description": {"fr": "Ta première bonne réponse."}, "icon_name": "sprout"},
              {"code": "streak-7", "label": {"fr": "Sept jours"},
               "description": {"fr": "Sept jours d'affilée."}, "icon_name": "flame"},
              {"code": "explorer", "label": {"fr": "Exploratrice"},
               "description": {"fr": "Trois matières."}, "icon_name": "compass"}
            ]
            """,
        )

        @Test
        fun `les gagnés passent devant, le plus récent en tête`() {
            val gagnes = json.decodeFromString<List<LigneDeBadgeGagne>>(
                """
                [
                  {"badge_code": "explorer", "awarded_at": "2026-12-01T10:00:00+00:00"},
                  {"badge_code": "streak-7", "awarded_at": "2026-12-07T18:42:11.512345+00:00"}
                ]
                """,
            )

            val badges = badgesDeLEnfant(catalogue, gagnes, fr)

            assertEquals(listOf("streak-7", "explorer", "first-step"), badges.map { it.code })
            assertTrue(badges[0].gagne)
            assertFalse(badges[2].gagne)
            // L'état est un TEXTE, jamais une couleur seule.
            assertEquals("badges.earned", badges[0].cleDeLEtat)
            assertEquals("badges.to.earn", badges[2].cleDeLEtat)
        }

        @Test
        fun `une date avec ou sans fraction de seconde se lit pareil`() {
            // Postgres rend les deux formes selon la ligne. N'en accepter
            // qu'une perdrait la date d'un badge sur deux, et le rangement
            // serait faux sans que rien ne tombe.
            val avec = horodatageDeBadge("2026-12-07T18:42:11.512345+00:00")
            val sans = horodatageDeBadge("2026-12-07T18:42:11+00:00")
            val espace = horodatageDeBadge("2026-12-07 18:42:11+00")

            assertTrue(avec!!.isAfter(sans!!))
            assertEquals(sans.toInstant(), espace!!.toInstant())
            assertNull(horodatageDeBadge(null))
            assertNull(horodatageDeBadge("pas une date"))
        }

        @Test
        fun `un badge gagné sans date reste gagné et passe derrière les autres`() {
            val gagnes = json.decodeFromString<List<LigneDeBadgeGagne>>(
                """
                [
                  {"badge_code": "first-step", "awarded_at": null},
                  {"badge_code": "explorer", "awarded_at": "2026-12-01T10:00:00+00:00"}
                ]
                """,
            )

            val badges = badgesDeLEnfant(catalogue, gagnes, fr)

            assertEquals(listOf("explorer", "first-step", "streak-7"), badges.map { it.code })
            assertTrue(badges[1].gagne, "la ligne existe : le badge est gagné")
            assertNull(badges[1].gagneLe)
        }

        @Test
        fun `le nom manquant dans la langue retombe sur le français, jamais sur la clé`() {
            val badges = badgesDeLEnfant(catalogue, emptyList(), OverlearnLocale.EN)

            assertEquals("Premier pas", badges.first { it.code == "first-step" }.nom)
        }
    }

    @Nested
    @DisplayName("L'avatar")
    inner class Avatar {

        private val catalogue = json.decodeFromString<List<LigneDePieceDAvatar>>(
            """
            [
              {"key": "teint-clair", "category": "skin", "label": {"fr": "Teint clair"},
               "shape_key": "skin-1", "unlock_badge_code": null},
              {"key": "cheveux-tresses", "category": "hair", "label": {"fr": "Tresses"},
               "shape_key": "hair-tresses-t2", "unlock_badge_code": null},
              {"key": "medaille", "category": "accessory", "label": {"fr": "Médaille"},
               "shape_key": "acc-medaille", "unlock_badge_code": "streak-7"},
              {"key": "chapeau-de-paille", "category": "headgear",
               "label": {"fr": "Chapeau"}, "shape_key": "hat-paille",
               "unlock_badge_code": null}
            ]
            """,
        )

        @Test
        fun `une pièce verrouillée reste visible et nomme son badge`() {
            val badges = badgesDeLEnfant(
                listOf(LigneDeBadge("streak-7", mapOf("fr" to "Sept jours"), null, "flame")),
                emptyList(),
                fr,
            )

            val pieces = piecesDAvatar(catalogue, badges, fr)
            val medaille = pieces.first { it.cleDeLaPiece == "medaille" }

            assertFalse(medaille.ouverte)
            assertEquals("Sept jours", medaille.nomDuBadge)
        }

        @Test
        fun `le badge gagné ouvre la pièce`() {
            val badges = badgesDeLEnfant(
                listOf(LigneDeBadge("streak-7", mapOf("fr" to "Sept jours"), null, "flame")),
                listOf(LigneDeBadgeGagne("streak-7", "2026-12-07T18:42:11+00:00")),
                fr,
            )

            val medaille = piecesDAvatar(catalogue, badges, fr)
                .first { it.cleDeLaPiece == "medaille" }

            assertTrue(medaille.ouverte)
        }

        @Test
        fun `une catégorie inconnue de cette version est ignorée, pas montrée vide`() {
            val pieces = piecesDAvatar(catalogue, emptyList(), fr)

            assertEquals(3, pieces.size)
            assertTrue(pieces.none { it.cleDeLaPiece == "chapeau-de-paille" })
        }

        @Test
        fun `le choix n'envoie que les pièces portées`() {
            // `set_child_avatar` parcourt `jsonb_each_text` : une valeur nulle
            // y entre comme une pièce inconnue et fait refuser TOUT
            // l'enregistrement (OL016). Les catégories vides doivent donc
            // sortir de l'objet, pas y figurer à `null`.
            val choix = ChoixDAvatar(skin = "teint-clair", background = "fond-uni")
                .avec(CategorieDAvatar.CHEVEUX, "cheveux-tresses")
                .avec(CategorieDAvatar.ACCESSOIRE, null)

            assertEquals(
                mapOf(
                    "skin" to "teint-clair",
                    "hair" to "cheveux-tresses",
                    "background" to "fond-uni",
                ),
                choix.entrees(),
            )
        }

        @Test
        fun `le choix se lit depuis children avatar, clés absentes comprises`() {
            val choix = json.decodeFromString<ChoixDAvatar>(
                """{"skin": "teint-clair", "background": "fond-cercles"}""",
            )

            assertEquals("teint-clair", choix[CategorieDAvatar.TEINT])
            assertNull(choix[CategorieDAvatar.ACCESSOIRE])
        }

        @Test
        fun `teint et fond sont les deux catégories toujours remplies`() {
            val toujours = CategorieDAvatar.entries.filter { it.toujoursRemplie }

            assertEquals(listOf(CategorieDAvatar.TEINT, CategorieDAvatar.FOND), toujours)
        }
    }

    @Nested
    @DisplayName("Le vocabulaire des formes")
    inner class Formes {

        @Test
        fun `une clé de coiffure dit sa forme et sa nuance`() {
            assertEquals(FormeDeCheveux.TRESSES, FormeDAvatar.cheveux("hair-tresses-t2")?.forme)
            assertEquals(2, FormeDAvatar.cheveux("hair-tresses-t2")?.nuance)
            // Sans nuance : la première, comme sur le web.
            assertEquals(1, FormeDAvatar.cheveux("hair-long")?.nuance)
        }

        @Test
        fun `une clé hors bornes ne dessine rien`() {
            assertNull(FormeDAvatar.teint("skin-12"), "une tête transparente serait pire")
            assertNull(FormeDAvatar.teint("skin-0"))
            assertNull(FormeDAvatar.cheveux("hair-long-t9"))
            assertNull(FormeDAvatar.cheveux("hair-mulet"))
            assertNull(FormeDAvatar.tenue("outfit-smoking"))
            assertFalse(FormeDAvatar.estDessinee("hat-paille"))
        }

        @Test
        fun `les quatre familles se lisent chacune par son préfixe`() {
            assertEquals(5, FormeDAvatar.teint("skin-5"))
            assertEquals(StyleDeTenue.BOHEME, FormeDAvatar.tenue("outfit-boheme"))
            assertEquals(AccessoireDAvatar.MEDAILLE, FormeDAvatar.accessoire("acc-medaille"))
            assertEquals(FondDAvatar.CERCLES, FormeDAvatar.fond("bg-cercles"))
            // Un préfixe qui n'est pas le sien ne traverse pas.
            assertNull(FormeDAvatar.accessoire("bg-cercles"))
        }

        @Test
        fun `les clés connues couvrent les quatre familles et se dessinent toutes`() {
            val connues = FormeDAvatar.clesConnues

            assertEquals(8 + 5 * 5 + 5 + 4 + 2, connues.size)
            assertTrue(connues.all { FormeDAvatar.estDessinee(it) })
            assertTrue(connues.contains("acc-medaille"))
        }
    }

    @Nested
    @DisplayName("avatar_message_today")
    inner class Bulle {

        @Test
        fun `la bulle lit la clé et ses paramètres`() {
            val message = json.decodeFromString<MessageDAvatar>(
                """{"key": "avatar.message.badge", "params": {"badge": "Sept jours"}}""",
            )

            assertEquals("avatar.message.badge", message.cle)
            assertEquals("Sept jours", message.params["badge"])
        }

        @Test
        fun `le message neutre est celui de la fonction, params vides compris`() {
            val message = json.decodeFromString<MessageDAvatar>(
                """{"key": "avatar.message.neutral", "params": {}}""",
            )

            assertEquals(MessageDAvatar.NEUTRE, message.cle)
            assertTrue(message.params.isEmpty())
        }

        @Test
        fun `une bulle vide n'apparaît jamais, même si la fonction se tait`() {
            assertEquals(MessageDAvatar.NEUTRE, json.decodeFromString<MessageDAvatar>("{}").cle)
            assertEquals(
                MessageDAvatar.NEUTRE,
                json.decodeFromString<MessageDAvatar>("""{"key": ""}""").cle,
            )
        }
    }
}
