package fr.overlearn.app.donnees

import io.github.jan.supabase.auth.SessionManager
import io.github.jan.supabase.auth.exception.NoSessionFoundException
import io.github.jan.supabase.auth.user.UserSession
import kotlinx.serialization.json.Json

/**
 * OÙ VIT LA SESSION — et surtout, où elle ne vit PAS.
 *
 * `supabase-kt` sait retenir la session tout seul : son `SessionManager` par
 * défaut écrit dans les préférences de l'application, EN CLAIR. Sur un
 * téléphone déverrouillé, ou sur un appareil rooté, c'est un jeton d'accès
 * lisible par qui sait où regarder — et un jeton d'accès, ici, ouvre le compte
 * d'un parent et les profils de ses enfants.
 *
 * Donc : le même rôle, le même contrat, mais le contenu passe par le coffre
 * (ADR 0071). C'est exactement ce que fait la version iOS avec le Trousseau.
 *
 * DEUX INTERDITS QUI VIVENT AVEC CE FICHIER (ADR 0070) :
 *   — aucun jeton dans un `ViewModel` ni dans un état Compose ;
 *   — aucun jeton dans un `SavedStateHandle` ni dans un `Bundle` : le système
 *     écrit ces deux-là sur le disque, en clair, sans rien demander.
 *
 * `ignoreUnknownKeys` : le serveur peut ajouter un champ à une réponse de
 * session sans nous prévenir. Un champ inconnu ne doit pas déconnecter un
 * parent au milieu d'une soirée (ADR 0069).
 */
public class SessionDansLeCoffre(
    private val coffre: CoffreSecurise,
) : SessionManager {

    private companion object {
        const val CLE = "fr.overlearn.session"
    }

    private val json = Json {
        ignoreUnknownKeys = true
        explicitNulls = false
        coerceInputValues = false
    }

    override suspend fun saveSession(session: UserSession) {
        coffre.ecrire(CLE, json.encodeToString(UserSession.serializer(), session))
    }

    /**
     * ABSENCE = EXCEPTION, et c'est le contrat de la bibliothèque, pas le
     * nôtre.
     *
     * `supabase-kt` 3.9 a changé cette signature : `loadSession()` rend un
     * `UserSession` NON NULL et lève `NoSessionFoundException` quand il n'y a
     * rien. En 3.0 elle rendait `UserSession?`. Un portage écrit d'après la
     * version précédente ne compile pas — ce qui est la bonne façon d'être
     * prévenu, et une raison de plus d'ÉPINGLER la version (ADR 0069).
     *
     * `loadSessionOrNull()`, fournie par défaut par l'interface, enveloppe
     * cette exception : c'est elle que la bibliothèque appelle au démarrage.
     * Lever ici n'est donc pas un plantage, c'est la façon de dire « personne
     * n'est connecté ».
     */
    override suspend fun loadSession(): UserSession {
        val brut = coffre.lire(CLE) ?: throw NoSessionFoundException()
        return try {
            json.decodeFromString(UserSession.serializer(), brut)
        } catch (echec: IllegalArgumentException) {
            // Un chiffré d'une version antérieure du format : on l'oublie.
            // Mieux vaut une reconnexion qu'une session à moitié comprise.
            coffre.effacer(CLE)
            throw NoSessionFoundException()
        }
    }

    override suspend fun deleteSession() {
        coffre.effacer(CLE)
    }
}
