package fr.overlearn.app.ui.parent

import fr.overlearn.app.donnees.PasserelleParentSupabase
import fr.overlearn.core.parent.RouteParent
import io.github.jan.supabase.createSupabaseClient
import io.github.jan.supabase.postgrest.Postgrest
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.toByteArray
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.setMain
import kotlinx.coroutines.withTimeout
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Before
import org.junit.Test

/**
 * LE FUSEAU DE L'APPAREIL SE DIT À L'OUVERTURE DU COMPTE (ADR 0100).
 *
 * Le vrai modèle et la vraie passerelle ; seul le serveur est remplacé.
 */
@OptIn(ExperimentalCoroutinesApi::class)
class FuseauDeLaFamilleTest {
    /** Ce que le serveur a reçu sur `remember_device_timezone`. */
    private val dits = CopyOnWriteArrayList<String>()

    @Before
    fun poserLeFil() = Dispatchers.setMain(Dispatchers.Unconfined)

    @After
    fun rendreLeFil() = Dispatchers.resetMain()

    private fun modele(appareil: String, garde: String?): ParentViewModel {
        val client = createSupabaseClient("https://exemple.test", "cle-publiable") {
            install(Postgrest)
            httpEngine = MockEngine { demande ->
                val (statut, corps) = when (demande.url.encodedPath.substringAfterLast('/')) {
                    "account_state" ->
                        HttpStatusCode.OK to """{"timezone":"Europe/Paris","children_count":1}"""

                    "remember_device_timezone" -> {
                        dits += String(demande.body.toByteArray())
                        if (garde == null) {
                            HttpStatusCode.InternalServerError to """{"message":"panne"}"""
                        } else {
                            HttpStatusCode.OK to "\"$garde\""
                        }
                    }

                    else -> HttpStatusCode.OK to "[]"
                }
                respond(
                    corps,
                    statut,
                    headersOf(HttpHeaders.ContentType, ContentType.Application.Json.toString()),
                )
            }
        }
        return ParentViewModel(PasserelleParentSupabase(client), fuseauDeLAppareil = { appareil })
    }

    private fun attendre(bloc: suspend () -> Unit) = runBlocking { withTimeout(10_000) { bloc() } }

    @Test
    fun `un autre fuseau est dit, et le compte prend celui que la base garde`() = attendre {
        val modele = modele("America/Guadeloupe", garde = "America/Guadeloupe")
        val etat = modele.etat.first { it.compte?.timezone == "America/Guadeloupe" }
        assertEquals(listOf("""{"p_timezone":"America/Guadeloupe"}"""), dits.toList())
        assertEquals(RouteParent.QUI_JOUE, etat.route)
    }

    @Test
    fun `le meme fuseau ne part pas`() = attendre {
        modele("Europe/Paris", garde = "Europe/Paris").etat.first { it.compte != null }
        delay(300)
        assertEquals(emptyList<String>(), dits.toList())
    }

    @Test
    fun `une panne n'empeche pas d'entrer`() = attendre {
        val modele = modele("America/Guadeloupe", garde = null)
        modele.etat.first { !it.chargement }
        while (dits.isEmpty()) delay(20)
        delay(300)
        val etat = modele.etat.value
        assertEquals(RouteParent.QUI_JOUE, etat.route)
        assertNull(etat.cleDErreurGlobale)
        assertEquals("Europe/Paris", etat.compte?.timezone)
    }
}
