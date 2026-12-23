package fr.overlearn.app.donnees

import fr.overlearn.app.config.Environnement
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.parent.LigneDeReglage
import fr.overlearn.core.visiteur.ReglagesDAuthentification
import fr.overlearn.core.visiteur.ReglagesDuSite
import fr.overlearn.core.visiteur.TexteLegal
import fr.overlearn.core.visiteur.TypeDeTexteLegal
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Order
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import kotlinx.serialization.json.Json
import java.net.HttpURLConnection
import java.net.URL

/**
 * CE QUI SE LIT SANS COMPTE : les réglages publics, les matières de la
 * démonstration, les textes légaux. Rien ne s'écrit ici.
 */
public interface PasserelleVisiteur {
    public suspend fun reglages(): ReglagesDuSite
    public suspend fun matieres(): List<Matiere>

    /** La version publiée la plus récente, ou `null` si aucune ne l'est. */
    public suspend fun texteLegal(type: TypeDeTexteLegal): TexteLegal?
}

public class PasserelleVisiteurSupabase(
    private val client: SupabaseClient,
    private val environnement: Environnement,
) : PasserelleVisiteur {

    override suspend fun reglages(): ReglagesDuSite = coroutineScope {
        val serveur = async { serveurAccepteLesInscriptions() }
        val lignes = executerOuRefuser("app_settings.site") {
            client.from("app_settings").select(Columns.list("key", "value")) {
                filter {
                    isIn(
                        "key",
                        listOf(ReglagesDuSite.CLE_INSCRIPTION, ReglagesDuSite.CLE_DEMO),
                    )
                }
            }.decodeList<LigneDeReglage>()
        }
        ReglagesDuSite.depuis(lignes, serveur.await())
    }

    override suspend fun matieres(): List<Matiere> = executerOuRefuser("subjects") {
        client.from("subjects").select(Columns.list("code", "label", "short_label")) {
            filter { eq("is_active", true) }
            order("sort_order", Order.ASCENDING)
        }.decodeList()
    }

    override suspend fun texteLegal(type: TypeDeTexteLegal): TexteLegal? =
        executerOuRefuser("legal_documents.body") {
            client.from("legal_documents")
                .select(Columns.list("version", "title", "body", "published_at")) {
                    filter { eq("doc_type", type.code) }
                    order("published_at", Order.DESCENDING)
                    limit(1)
                }.decodeList<TexteLegal>().firstOrNull()
        }

    /**
     * L'INTERRUPTEUR DE GOTRUE, lu sur son adresse publique — la même que le
     * site. `null` quand la réponse ne vient pas : on ne sait pas, et ne pas
     * savoir ne ferme rien (voir `ReglagesDuSite.depuis`).
     */
    private suspend fun serveurAccepteLesInscriptions(): Boolean? = withContext(Dispatchers.IO) {
        try {
            val adresse = environnement.urlSupabase.trimEnd('/') + "/auth/v1/settings"
            val connexion = URL(adresse).openConnection() as HttpURLConnection
            try {
                connexion.connectTimeout = DELAI_MS
                connexion.readTimeout = DELAI_MS
                connexion.setRequestProperty("apikey", environnement.clePubliable)
                if (connexion.responseCode != HttpURLConnection.HTTP_OK) return@withContext null
                val corps = connexion.inputStream.bufferedReader().use { it.readText() }
                !FORMAT.decodeFromString<ReglagesDAuthentification>(corps).inscriptionCoupee
            } finally {
                connexion.disconnect()
            }
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (_: Exception) {
            null
        }
    }

    private companion object {
        const val DELAI_MS: Int = 5_000
        val FORMAT: Json = Json { ignoreUnknownKeys = true }
    }
}
