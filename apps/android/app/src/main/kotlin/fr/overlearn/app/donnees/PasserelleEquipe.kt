package fr.overlearn.app.donnees

import fr.overlearn.core.admin.ActionDuJournal
import fr.overlearn.core.admin.Couverture
import fr.overlearn.core.admin.EcritureDEquipe
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.LigneDeCouverture
import fr.overlearn.core.admin.LigneDeReglageDEquipe
import fr.overlearn.core.admin.MembreDEquipe
import fr.overlearn.core.admin.ReglagesDePublication
import fr.overlearn.core.admin.RequeteDeListe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.api.ErrorKeys
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.annotations.SupabaseExperimental
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Count
import io.github.jan.supabase.postgrest.query.Order
import kotlinx.serialization.SerializationException
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * LA PASSERELLE DE L'ADMINISTRATION : SIX GESTES, ET RIEN DE PLUS (ADR 0092).
 *
 * Elle rend le JSON de PostgREST, et les lectures typées sont des extensions (en
 * bas de ce fichier pour le lot A1). Un lot suivant ajoute donc ses lectures dans
 * SON fichier, sans toucher à cette interface ni à ses doublures. Le jumeau iOS
 * est `StaffGateway.swift`.
 *
 * Aucun rôle n'est vérifié ici. Chaque appel part avec le jeton du membre de
 * l'équipe : la RLS et les fonctions de la base regardent son rôle et son second
 * facteur, et un refus revient avec son code `OLxxx`, traduit par
 * [executerOuRefuser] comme dans l'espace parent.
 */
public interface PasserelleEquipe {
    public suspend fun lignes(requete: RequeteDeListe): String
    public suspend fun appeler(fonction: String, parametres: JsonObject): String

    /**
     * Le nombre de lignes, compté par Postgres. Lève si la réponse ne le porte
     * pas : zéro serait une réponse crédible, donc un mensonge.
     */
    public suspend fun compter(entite: EntiteDeContenu, statut: StatutDeContenu): Int

    /** Lève `error.forbidden` si aucune ligne n'a changé (voir [EcritureDEquipe]). */
    public suspend fun modifier(table: String, valeurs: JsonObject, colonne: String, id: String)

    /**
     * Crée une ligne et rend son identifiant. L'auteur (`created_by`), quand la
     * table en a un, est posé ici à partir de la session : aucun écran n'a à le
     * connaître.
     */
    public suspend fun creer(entite: EntiteDeContenu, valeurs: JsonObject): String

    /**
     * Écrit une ligne, qu'elle existe déjà ou non. [cles] : les colonnes qui la
     * désignent à elles toutes, comme la clé et la langue d'un texte d'interface.
     */
    public suspend fun poser(table: String, valeurs: JsonObject, cles: List<String>)
}

public class PasserelleEquipeSupabase(private val client: SupabaseClient) : PasserelleEquipe {

    // `params` : la condition `or` part telle que `RechercheDeListe` l'écrit, entre
    // guillemets, donc telle que les tests de `:core` la vérifient.
    @OptIn(SupabaseExperimental::class)
    override suspend fun lignes(requete: RequeteDeListe): String =
        executerOuRefuser("liste ${requete.table}") {
            client.from(requete.table).select(Columns.list(requete.colonnes)) {
                filter { requete.filtres.forEach { (colonne, valeur) -> eq(colonne, valeur) } }
                requete.recherche?.let { params["or"] = listOf(it.condition) }
                order(
                    requete.ordre,
                    if (requete.croissant) Order.ASCENDING else Order.DESCENDING,
                )
                requete.puis?.let { order(it, Order.ASCENDING) }
                val premiere = requete.depart.toLong()
                range(premiere, premiere + requete.plafond - 1)
            }.data
        }

    override suspend fun appeler(fonction: String, parametres: JsonObject): String =
        executerOuRefuser(fonction) {
            if (parametres.isEmpty()) {
                client.postgrest.rpc(fonction).data
            } else {
                client.postgrest.rpc(fonction, parametres).data
            }
        }

    override suspend fun compter(entite: EntiteDeContenu, statut: StatutDeContenu): Int {
        val nom = "compte ${entite.table}"
        // Une colonne nommée, jamais `*` : certaines colonnes (la bonne réponse
        // d'un exercice) ne sont lisibles par aucun client.
        val nombre = executerOuRefuser(nom) {
            client.from(entite.table).select(Columns.list(entite.colonneId)) {
                head = true
                count(Count.EXACT)
                filter { eq("status", statut.code) }
            }.countOrNull()
        }
        return nombre?.toInt() ?: throw RefusDuServeur(ErrorKeys.GENERIC, "$nom → sans compte")
    }

    override suspend fun modifier(
        table: String,
        valeurs: JsonObject,
        colonne: String,
        id: String,
    ) {
        val rendues = executerOuRefuser("écriture $table") {
            client.from(table).update(valeurs) {
                filter { eq(colonne, id) }
                select(Columns.list(colonne))
            }.data
        }
        ligneEcrite("écriture $table", rendues, colonne)
    }

    override suspend fun creer(entite: EntiteDeContenu, valeurs: JsonObject): String {
        val nom = "création ${entite.table}"
        val signees = if (entite.porteSonAuteur) {
            val auteur = client.auth.currentUserOrNull()?.id
                ?: throw RefusDuServeur(ErrorKeys.GENERIC, "$nom → aucune session")
            JsonObject(valeurs + ("created_by" to JsonPrimitive(auteur)))
        } else {
            valeurs
        }
        val rendues = executerOuRefuser(nom) {
            client.from(entite.table).insert(signees) {
                select(Columns.list(entite.colonneId))
            }.data
        }
        return ligneEcrite(nom, rendues, entite.colonneId)
    }

    override suspend fun poser(table: String, valeurs: JsonObject, cles: List<String>) {
        val rendues = executerOuRefuser("écriture $table") {
            client.from(table).upsert(valeurs) {
                onConflict = cles.joinToString(",")
                select(Columns.list(cles))
            }.data
        }
        ligneEcrite("écriture $table", rendues, cles.first())
    }

    /** Hors d'[executerOuRefuser], qui prendrait ce refus pour une panne. */
    private fun ligneEcrite(nom: String, rendues: String, colonne: String): String =
        EcritureDEquipe.identifiant(decoder(rendues), colonne)
            ?: throw RefusDuServeur(INTERDIT, "$nom → aucune ligne")

    private companion object {
        const val INTERDIT = "error.forbidden"
    }
}

// --------------------------------------------------------- les lectures typées

@PublishedApi
internal val jsonDEquipe: Json = Json { ignoreUnknownKeys = true }

/** Décode une réponse. Illisible, elle est notre faute : clé générique. */
public inline fun <reified T> decoder(donnees: String): T = try {
    jsonDEquipe.decodeFromString<T>(donnees)
} catch (_: SerializationException) {
    throw RefusDuServeur(ErrorKeys.GENERIC, "réponse illisible")
}

internal fun parametres(vararg paires: Pair<String, String>): JsonObject =
    JsonObject(paires.associate { (cle, valeur) -> cle to JsonPrimitive(valeur) })

// ------------------------------------------------------- tableau de bord (A1)

public suspend fun PasserelleEquipe.couverture(): Couverture =
    Couverture(lignesDeCouverture(niveauxFermes = false))

public suspend fun PasserelleEquipe.lignesDeCouverture(
    niveauxFermes: Boolean,
): List<LigneDeCouverture> = decoder(
    appeler(
        "content_coverage",
        JsonObject(mapOf("p_include_closed" to JsonPrimitive(niveauxFermes))),
    ),
)

public suspend fun PasserelleEquipe.journal(plafond: Int): List<ActionDuJournal> = decoder(
    lignes(
        RequeteDeListe(
            table = "admin_audit_log",
            colonnes = listOf(
                "id", "actor_id", "action", "entity_type", "entity_id", "details", "occurred_at",
            ),
            ordre = "occurred_at",
            plafond = plafond,
        ),
    ),
)

public suspend fun PasserelleEquipe.equipe(): List<MembreDEquipe> =
    decoder(appeler("staff_list", JsonObject(emptyMap())))

// ----------------------------------------- publier, retirer, supprimer (A2-A5)

public suspend fun PasserelleEquipe.reglagesDePublication(): ReglagesDePublication =
    ReglagesDePublication.depuis(
        decoder<List<LigneDeReglageDEquipe>>(
            // Une trentaine de réglages publics : les lire tous évite un
            // cinquième geste (`in`) pour ce seul appel.
            lignes(
                RequeteDeListe(
                    table = "app_settings",
                    colonnes = listOf("key", "value"),
                    ordre = "key",
                    croissant = true,
                ),
            ),
        ),
    )

/**
 * Le motif qui empêche de publier, ou `null`. La même fonction que celle de la
 * garde de statut : l'écran ne peut pas promettre ce qu'elle refusera.
 */
public suspend fun PasserelleEquipe.motifNonPubliable(entite: EntiteDeContenu, id: String): String? =
    decoder(
        appeler("content_publish_check", parametres("p_entity" to entite.code, "p_id" to id)),
    )

/** Le motif qui empêche de supprimer, ou `null`. */
public suspend fun PasserelleEquipe.motifNonSupprimable(
    entite: EntiteDeContenu,
    id: String,
): String? = decoder(
    appeler("content_delete_check", parametres("p_entity" to entite.code, "p_id" to id)),
)

public suspend fun PasserelleEquipe.changerLeStatut(
    entite: EntiteDeContenu,
    id: String,
    statut: StatutDeContenu,
): Unit = modifier(entite.table, parametres("status" to statut.code), entite.colonneId, id)

public suspend fun PasserelleEquipe.supprimer(entite: EntiteDeContenu, id: String) {
    appeler("delete_content", parametres("p_entity" to entite.code, "p_id" to id))
}
