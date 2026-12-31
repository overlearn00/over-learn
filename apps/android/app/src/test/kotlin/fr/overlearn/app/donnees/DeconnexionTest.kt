package fr.overlearn.app.donnees

import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.annotations.SupabaseInternal
import io.github.jan.supabase.auth.Auth
import io.github.jan.supabase.auth.MemoryCodeVerifierCache
import io.github.jan.supabase.auth.MemorySessionManager
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.auth.status.SessionStatus
import io.github.jan.supabase.auth.user.UserSession
import io.github.jan.supabase.createSupabaseClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.MockRequestHandler
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpStatusCode
import java.io.IOException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * SE DÉCONNECTER EFFACE LA SESSION DE L'APPAREIL, QUOI QUE FASSE LE RÉSEAU.
 *
 * La vraie bibliothèque, avec un moteur HTTP qui échoue : c'est son
 * comportement dans la version épinglée qui est mesuré, pas une imitation.
 */
class DeconnexionTest {

    private val rangement = MemorySessionManager()

    // `autoSetupPlatform` branche le cycle de vie d'Android, qui n'existe pas ici.
    @OptIn(SupabaseInternal::class)
    private suspend fun clientConnecte(reseau: MockRequestHandler): SupabaseClient {
        val client = createSupabaseClient("https://exemple.test", "cle-publiable") {
            install(Auth) {
                sessionManager = rangement
                codeVerifierCache = MemoryCodeVerifierCache()
                autoLoadFromStorage = false
                autoSetupPlatform = false
                alwaysAutoRefresh = false
            }
            httpEngine = MockEngine(reseau)
        }
        client.auth.importSession(
            UserSession(
                accessToken = "jeton-de-test",
                refreshToken = "rafraichissement-de-test",
                expiresIn = 3600,
                tokenType = "bearer",
                user = null,
            ),
            autoRefresh = false,
        )
        assertNotNull(client.auth.currentSessionOrNull())
        assertNotNull(rangement.loadSessionOrNull())
        return client
    }

    private suspend fun verifierDeconnecte(client: SupabaseClient) {
        assertNull(client.auth.currentSessionOrNull())
        assertNull("la session est encore rangée sur l'appareil", rangement.loadSessionOrNull())
        assertTrue(client.auth.sessionStatus.value is SessionStatus.NotAuthenticated)
    }

    @Test
    fun `le serveur repond`() = runBlocking {
        val client = clientConnecte { respond("", HttpStatusCode.NoContent) }
        Authentification(client).deconnecter()
        verifierDeconnecte(client)
    }

    @Test
    fun `le reseau est coupe`() = runBlocking {
        var appels = 0
        val client = clientConnecte {
            appels += 1
            throw IOException("réseau coupé")
        }
        Authentification(client).deconnecter()
        assertEquals("le serveur doit quand même avoir été prévenu", 1, appels)
        verifierDeconnecte(client)
    }

    @Test
    fun `le serveur refuse`() = runBlocking {
        val client = clientConnecte { respond("{}", HttpStatusCode.InternalServerError) }
        Authentification(client).deconnecter()
        verifierDeconnecte(client)
    }

    @Test
    fun `l'ecran est quitte pendant l'appel`() = runBlocking {
        val enVol = CompletableDeferred<Unit>()
        val client = clientConnecte {
            enVol.complete(Unit)
            awaitCancellation()
        }
        val geste = launch { Authentification(client).deconnecter() }
        enVol.await()
        geste.cancel()
        geste.join()
        assertTrue("l'annulation doit rester une annulation", geste.isCancelled)
        verifierDeconnecte(client)
    }
}
