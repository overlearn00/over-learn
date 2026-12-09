package fr.overlearn.app.donnees

import fr.overlearn.core.enfant.ExerciceDuJour
import fr.overlearn.core.enfant.LigneDExercice
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.core.parent.EtatDAcces
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Order
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * CE QUE LE MODE ENFANT DEMANDE À LA BASE — et rien de plus.
 *
 * A3a lit : le droit d'accès, les matières, l'exercice du jour, et de quoi
 * savoir ce qui est réellement jouable au niveau de l'enfant. Il n'ÉCRIT rien :
 * aucune série n'est ouverte ici, aucune réponse n'est enregistrée. C'est A3b,
 * après la fonction SQL de la série — et tant qu'elle n'existe pas, dériver une
 * série en Kotlin serait écrire une deuxième règle du produit, qui divergerait
 * de celle du web au premier changement.
 */
public interface PasserelleEnfant {
    public suspend fun etatDAcces(): EtatDAcces
    public suspend fun matieres(): List<Matiere>
    public suspend fun exerciceDuJour(idDeLEnfant: String): ExerciceDuJour

    /**
     * Combien de questions MONTRABLES pour ce niveau, cette matière et ces
     * types. Voir l'implémentation pour la raison du mot « montrables ».
     */
    public suspend fun compterLesQuestions(
        codeDeNiveau: String,
        codeDeMatiere: String?,
        types: List<TypeDExercice>,
        langue: String,
    ): Int
}

public class PasserelleEnfantSupabase(
    private val client: SupabaseClient,
) : PasserelleEnfant {

    private suspend fun <T> appel(nom: String, bloc: suspend () -> T): T =
        executerOuRefuser(nom, bloc)

    override suspend fun etatDAcces(): EtatDAcces = appel("access_state") {
        client.postgrest.rpc("access_state").decodeAs()
    }

    override suspend fun matieres(): List<Matiere> = appel("subjects") {
        client.from("subjects").select(Columns.list("code", "label", "short_label")) {
            filter { eq("is_active", true) }
            order("sort_order", Order.ASCENDING)
        }.decodeList()
    }

    override suspend fun exerciceDuJour(idDeLEnfant: String): ExerciceDuJour =
        appel("daily_exercise") {
            client.postgrest.rpc(
                "daily_exercise",
                JsonObject(mapOf("p_child_id" to JsonPrimitive(idDeLEnfant))),
            ).decodeAs()
        }

    /**
     * POURQUOI ON LIT LES LIGNES AU LIEU DE DEMANDER UN COMPTE AU SERVEUR.
     *
     * PostgREST sait compter (`count=exact`), et ce serait moins d'octets. Mais
     * il compterait des LIGNES, quand l'écran annonce des QUESTIONS : une
     * question publiée dont le contenu n'a ni consigne ni réponses dans aucune
     * langue existe en base et n'est affichable nulle part. Le web et iOS la
     * écartent à la lecture ; un compte serveur l'inclurait, et l'écran
     * promettrait « 5 questions » pour une série qui en montrerait 4.
     *
     * On ne lit donc que `id` et `content` — ni jointure, ni explication, ni
     * texte rattaché — et on compte ce qui est montrable dans la langue de
     * l'affichage.
     *
     * LES TROIS FILTRES VIENNENT DU SERVEUR ET NE SONT PAS REFAITS ICI : statut
     * publié, fenêtre de publication, niveau. La fenêtre emploie `now()` et non
     * `app_now()`, mot pour mot comme le web : le décalage d'un compte de test
     * sert à simuler des jours pour les séries et les badges, pas à sortir un
     * contenu avant l'heure décidée par Aïda.
     */
    override suspend fun compterLesQuestions(
        codeDeNiveau: String,
        codeDeMatiere: String?,
        types: List<TypeDExercice>,
        langue: String,
    ): Int = appel("exercises") {
        client.from("exercises").select(Columns.list("id", "content")) {
            filter {
                eq("status", "published")
                or {
                    exact("publish_at", null)
                    lte("publish_at", "now")
                }
                eq("level_code", codeDeNiveau)
                if (!codeDeMatiere.isNullOrEmpty()) eq("subject_code", codeDeMatiere)
                if (types.isNotEmpty()) isIn("type", types.map { it.code })
            }
        }.decodeList<LigneDExercice>().count { it.montrable(langue) }
    }
}
