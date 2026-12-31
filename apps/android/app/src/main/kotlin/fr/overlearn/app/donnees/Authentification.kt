package fr.overlearn.app.donnees

import fr.overlearn.core.api.ErrorKeys
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.auth.providers.builtin.Email
import io.github.jan.supabase.auth.status.SessionStatus
import io.github.jan.supabase.exceptions.RestException
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.withContext

/**
 * LA CONNEXION ET LA DÉCONNEXION — et la traduction des refus en CLÉS.
 *
 * Aucun écran ne voit jamais un message du serveur : il reçoit une clé de
 * `ui_strings`, qu'Aïda peut corriger sans déploiement. « Adresse ou mot de
 * passe incorrect » est une phrase de produit, pas une phrase de GoTrue.
 *
 * `CancellationException` EST RELANCÉE (ADR 0069, divergence 5). Un
 * `catch (e: Exception)` qui l'avale casse l'annulation de coroutine :
 * l'utilisateur quitte l'écran, le `ViewModel` est détruit, et le travail
 * continue en silence en écrivant dans un état que plus personne ne lit.
 *
 * AUCUN JETON NE TRAVERSE CE FICHIER. Les identifiants entrent, la session
 * sort — mais elle sort vers le coffre, par le `SessionManager` du client, et
 * jamais vers un état d'écran (ADR 0070, ADR 0071).
 */
public class Authentification(private val client: SupabaseClient) {

    public val statut: StateFlow<SessionStatus>
        get() = client.auth.sessionStatus

    /**
     * Attend que la relecture du coffre ait eu lieu.
     *
     * Sans cette attente, le premier dessin décide « déconnecté » avant que la
     * session ait été relue, et l'écran de connexion clignote devant un parent
     * qui ÉTAIT connecté. C'est la divergence 4 de l'ADR 0069 : iOS n'a pas ce
     * problème parce qu'une application iOS n'est pas tuée et recréée aussi
     * souvent qu'un processus Android.
     */
    public suspend fun attendreInitialisation() {
        client.auth.awaitInitialization()
    }

    /** Rend `null` si la connexion a réussi, sinon une clé de `ui_strings`. */
    public suspend fun connecter(adresse: String, motDePasse: String): String? = try {
        client.auth.signInWith(Email) {
            email = adresse.trim()
            password = motDePasse
        }
        null
    } catch (annulation: CancellationException) {
        throw annulation
    } catch (refus: RestException) {
        // Le code GoTrue arrive dans le corps de la réponse, pas sur
        // l'exception (ADR 0069, divergence 1 et 6).
        ErrorKeys.authErrorKey(codeDansLeCorps(refus.message))
    } catch (echec: Exception) {
        ErrorKeys.AUTH_GENERIC
    }

    /**
     * CRÉER UN COMPTE PARENT. Rend `null` si GoTrue a accepté, sinon une clé.
     *
     * Une adresse DÉJÀ inscrite reçoit volontairement la même réponse qu'une
     * adresse neuve : on n'a donc rien à cacher ici. Et si l'inscription est
     * fermée, la réponse est `auth.error.signUpClosed` — cet appel ne change
     * aucun réglage, il lit le refus.
     */
    public suspend fun inscrire(
        adresse: String,
        motDePasse: String,
        retour: String?,
    ): String? = refusEnCle {
        client.auth.signUpWith(Email, redirectUrl = retour) {
            email = adresse.trim()
            password = motDePasse
        }
    }

    /**
     * DEMANDER LE LIEN DE RÉINITIALISATION.
     *
     * Un REFUS du serveur rend `null` comme un succès : la réponse à l'écran est
     * la même que le compte existe ou non, sans quoi ce formulaire dirait qui
     * est inscrit. Une PANNE, elle, se dit — « le lien vient de partir » hors
     * ligne ferait attendre un message qui n'arrivera pas.
     */
    public suspend fun demanderUnNouveauMotDePasse(adresse: String, retour: String?): String? =
        try {
            client.auth.resetPasswordForEmail(adresse.trim(), redirectUrl = retour)
            null
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (_: RestException) {
            null
        } catch (_: Exception) {
            ErrorKeys.AUTH_GENERIC
        }

    /** Changer le mot de passe du compte connecté. GoTrue exige une connexion récente. */
    public suspend fun changerLeMotDePasse(nouveau: String): String? = refusEnCle {
        client.auth.updateUser { password = nouveau }
    }

    private suspend fun refusEnCle(appel: suspend () -> Unit): String? = try {
        appel()
        null
    } catch (annulation: CancellationException) {
        throw annulation
    } catch (refus: RestException) {
        ErrorKeys.authErrorKey(codeDansLeCorps(refus.message))
    } catch (_: Exception) {
        ErrorKeys.AUTH_GENERIC
    }

    /**
     * SE DÉCONNECTER : L'APPAREIL OUBLIE LA SESSION, QUOI QUE RÉPONDE LE SERVEUR.
     *
     * `signOut` de `supabase-kt` 3.9 prévient d'abord le serveur, et n'efface la
     * session locale que s'il a RÉPONDU : sans réseau, l'exception sort avant.
     * L'effacement est donc fait ici, dans un `finally`, une seconde fois sans
     * effet quand la bibliothèque l'a déjà fait.
     *
     * L'ANNULATION COMPTE AUSSI. Le parent touche « Se déconnecter » puis quitte
     * l'application pendant que l'appel attend : le `ViewModel` est détruit et
     * la coroutine annulée, mais la demande, elle, reste valable. L'annulation
     * est toujours relancée (ADR 0069) ; `NonCancellable` laisse seulement finir
     * l'effacement, qui est local et bref.
     *
     * Ce que le serveur n'a pas appris : le jeton de rafraîchissement qu'il
     * connaît encore n'existe plus nulle part sur cet appareil.
     */
    public suspend fun deconnecter() {
        try {
            client.auth.signOut()
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (_: Exception) {
            // Réseau coupé, ou refus du serveur : rien à dire au parent. Il a
            // demandé à sortir, et le `finally` le fait sortir.
        } finally {
            withContext(NonCancellable) { client.auth.clearSession() }
        }
    }

    /**
     * Le `error_code` d'une réponse GoTrue, extrait du corps.
     *
     * `supabase-kt` porte le corps dans le message de l'exception. Lire un
     * champ par expression régulière n'est pas élégant, et c'est pourtant le
     * moyen que la bibliothèque laisse : la forme typée des erreurs n'existe
     * pas pour toutes les routes. La clé rendue est au pire `AUTH_GENERIC`,
     * donc une phrase correcte à l'écran.
     */
    private fun codeDansLeCorps(message: String?): String? {
        if (message.isNullOrEmpty()) return null
        val motif = Regex("\"(?:error_code|code)\"\\s*:\\s*\"([^\"]+)\"")
        return motif.find(message)?.groupValues?.getOrNull(1)
    }
}
