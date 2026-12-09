package fr.overlearn.app.i18n

import android.content.Context
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.UiStrings
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.query.Count
import java.io.File
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * LES TEXTES D'INTERFACE : REPLI, PUIS CACHE, PUIS BASE — dans cet ordre.
 *
 * Pourquoi les textes ne sont pas dans le code : Aïda corrige une phrase depuis
 * l'administration, sans déploiement. Une application ne se redéploie pas, elle
 * se re-soumet.
 *
 * Pourquoi un repli EMBARQUÉ existe quand même : au premier lancement et
 * hors-ligne, il n'y a pas de réponse réseau. Sans repli, l'application
 * s'ouvrirait muette. `fallback.fr.json` est un lien symbolique vers le fichier
 * généré depuis la base (`pnpm i18n:pull`) : il ne s'édite pas à la main.
 *
 * Et c'est, avec les tokens compilés, LA SEULE chose mise en cache. Aucune
 * donnée métier ne dort sur l'appareil : pas de badge, pas d'état de série
 * (ADR 0049, ADR 0070).
 */
public interface PasserelleDeTextes {
    public suspend fun charger(locale: OverlearnLocale): UiStrings
}

/** Le problème qu'une lecture tronquée pose, et qu'un écran ne verrait pas. */
public class TextesTronques(
    public val lues: Int,
    public val annoncees: Int,
) : Exception("ui_strings tronqué : $lues lignes lues, $annoncees annoncées")

/**
 * La lecture depuis `ui_strings`, PAR TRANCHES.
 *
 * PostgREST borne toute réponse à mille lignes SANS erreur : une lecture d'un
 * seul coup rendrait un corpus incomplet, et un corpus incomplet ne se voit pas
 * en développement — il se voit chez un parent, sur un écran à moitié vide.
 * Le corpus dépasse déjà mille clés. La tranche est à cinq cents, et le compte
 * exact est comparé au nombre de lignes reçues.
 */
public class PasserelleSupabase(
    private val client: SupabaseClient,
) : PasserelleDeTextes {

    private companion object {
        const val TRANCHE = 500L
    }

    @Serializable
    private data class Ligne(val key: String, val value: String)

    override suspend fun charger(locale: OverlearnLocale): UiStrings {
        val lignes = mutableListOf<Ligne>()
        var annoncees: Long? = null
        var depart = 0L

        while (true) {
            val reponse = client.from("ui_strings").select(
                columns = io.github.jan.supabase.postgrest.query.Columns.list("key", "value"),
            ) {
                count(Count.EXACT)
                filter { eq("lang", locale.code) }
                order("key", io.github.jan.supabase.postgrest.query.Order.ASCENDING)
                range(depart, depart + TRANCHE - 1)
            }
            val tranche = reponse.decodeList<Ligne>()
            reponse.countOrNull()?.let { annoncees = it }
            lignes += tranche
            depart += tranche.size
            if (tranche.isEmpty()) break
            val compte = annoncees
            if (compte != null && lignes.size >= compte) break
        }

        val total = annoncees
        if (total != null && lignes.size.toLong() != total) {
            throw TextesTronques(lignes.size, total.toInt())
        }
        return lignes.associate { it.key to it.value }
    }
}

/**
 * Le cache du dernier chargement réussi, dans `cacheDir`.
 *
 * Dans le cache et non dans les données : le système peut le supprimer quand il
 * manque de place, et c'est très bien — le repli embarqué reprend alors la
 * main. Il n'est pas chiffré, et n'a pas à l'être : ce sont les mêmes phrases
 * que tout le monde lit à l'écran.
 */
public class CacheDeTextes(private val contexte: Context) {
    private val json = Json { ignoreUnknownKeys = true }

    private fun fichier(locale: OverlearnLocale) =
        File(contexte.cacheDir, "ui_strings.${locale.code}.json")

    public suspend fun lire(locale: OverlearnLocale): UiStrings? = withContext(Dispatchers.IO) {
        val f = fichier(locale)
        if (!f.isFile) return@withContext null
        runCatching {
            json.decodeFromString<Map<String, String>>(f.readText())
        }.getOrNull()
    }

    public suspend fun ecrire(textes: UiStrings, locale: OverlearnLocale): Unit =
        withContext(Dispatchers.IO) {
            runCatching {
                fichier(locale).writeText(json.encodeToString(textes))
            }
            Unit
        }
}

/**
 * Le repli embarqué, lu une seule fois depuis les ressources de l'APK.
 *
 * C'est le fichier généré par `pnpm i18n:pull`, atteint par lien symbolique :
 * une seule copie dans le dépôt, donc aucune dérive possible entre le web,
 * iOS et Android.
 */
public class ReplisEmbarques(private val contexte: Context) {
    private val json = Json { ignoreUnknownKeys = true }

    public suspend fun lire(): UiStrings = withContext(Dispatchers.IO) {
        runCatching {
            contexte.assets.open("fallback.fr.json").bufferedReader().use { lecteur ->
                json.decodeFromString<Map<String, String>>(lecteur.readText())
            }
        }.getOrElse { emptyMap() }
    }
}
