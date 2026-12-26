package fr.overlearn.app.donnees

import fr.overlearn.core.admin.PointDEntree
import fr.overlearn.core.admin.ReponseDuSite
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.auth.auth
import io.ktor.client.HttpClient
import io.ktor.client.engine.okhttp.OkHttp
import io.ktor.client.request.bearerAuth
import io.ktor.client.request.post
import io.ktor.client.request.setBody
import io.ktor.client.statement.bodyAsText
import io.ktor.http.ContentType
import io.ktor.http.content.TextContent
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.serialization.json.JsonObject

/**
 * LES GESTES QUI PASSENT PAR LE SITE (lot A5) : inviter, créer une famille de test,
 * aligner une formule, et lire l'état Stripe des formules. Le contrat est dans
 * `docs/admin-natif-briques.md`.
 *
 * Elle ne lève pas : un appel sans réponse rend [ReponseDuSite.PERDUE]. Le geste a pu
 * avoir lieu, et l'écran doit relire avant de proposer un nouvel essai.
 */
public interface PasserelleDuSite {
    public suspend fun appeler(
        point: PointDEntree,
        corps: JsonObject = JsonObject(emptyMap()),
    ): ReponseDuSite
}

/**
 * LE JETON NE PART QUE LÀ : à cette adresse, en HTTPS (`AdresseDuSite`), dans l'en-tête
 * `Authorization`. Les redirections ne sont pas suivies, elles l'emporteraient ailleurs.
 *
 * Rien n'est journalisé. Un corps peut porter une adresse, un mot de passe ou un code
 * parental, et aucun n'est gardé ici.
 */
public class PasserelleDuSiteHttp(
    private val client: SupabaseClient,
    private val adresse: String,
) : PasserelleDuSite {

    private val http = HttpClient(OkHttp) {
        followRedirects = false
        expectSuccess = false
        engine {
            config {
                followRedirects(false)
                followSslRedirects(false)
                // Une invitation renvoyée toute seule partirait deux fois.
                retryOnConnectionFailure(false)
                connectTimeout(CONNEXION, TimeUnit.SECONDS)
                readTimeout(REPONSE, TimeUnit.SECONDS)
            }
        }
    }

    /** Deux appels ensemble ne rafraîchissent la session qu'une fois. */
    private val rafraichissement = Mutex()

    override suspend fun appeler(point: PointDEntree, corps: JsonObject): ReponseDuSite {
        if (expireBientot()) rafraichir(jetonCourant())
        val jeton = jetonCourant() ?: return ReponseDuSite.Refusee(SESSION)
        val premiere = envoyer(point, corps, jeton) ?: return ReponseDuSite.PERDUE
        if (premiere.first != ReponseDuSite.SESSION_REFUSEE) return lire(premiere)

        // Refusé avant tout geste : un second essai, avec un jeton neuf, ne double rien.
        rafraichir(jeton)
        val neuf = jetonCourant()
        if (neuf == null || neuf == jeton) return lire(premiere)
        return envoyer(point, corps, neuf)?.let(::lire) ?: ReponseDuSite.PERDUE
    }

    private fun lire(reponse: Pair<Int, String>): ReponseDuSite =
        ReponseDuSite.lire(reponse.first, reponse.second)

    private suspend fun envoyer(
        point: PointDEntree,
        corps: JsonObject,
        jeton: String,
    ): Pair<Int, String>? = try {
        val reponse = http.post(adresse + point.chemin) {
            bearerAuth(jeton)
            setBody(TextContent(corps.toString(), ContentType.Application.Json))
        }
        reponse.status.value to reponse.bodyAsText()
    } catch (annulation: CancellationException) {
        throw annulation
    } catch (_: Exception) {
        null
    }

    private fun jetonCourant(): String? = client.auth.currentSessionOrNull()?.accessToken

    private fun expireBientot(): Boolean {
        val echeance = client.auth.currentSessionOrNull()?.expiresAt ?: return false
        return echeance.toEpochMilliseconds() < System.currentTimeMillis() + MARGE
    }

    private suspend fun rafraichir(perime: String?) {
        rafraichissement.withLock {
            if (jetonCourant() != perime) return
            try {
                client.auth.refreshCurrentSession()
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (_: Exception) {
                // La session reste là : le site dira s'il faut se reconnecter.
            }
        }
    }

    private companion object {
        /** « Par sécurité, reconnectez-vous pour faire cette action. » */
        const val SESSION = "error.OL004"
        const val MARGE = 60_000L
        const val CONNEXION = 15L

        /** Créer une famille enchaîne plusieurs écritures : elle prend quelques secondes. */
        const val REPONSE = 45L
    }
}
