package fr.overlearn.app.donnees

import fr.overlearn.core.parent.LigneDePositionnement
import io.github.jan.supabase.createSupabaseClient
import io.github.jan.supabase.postgrest.Postgrest
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.headersOf
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

/**
 * LA RÉPONSE DE `last_placement`, LUE PAR LA VRAIE PASSERELLE.
 *
 * Un enfant qui n'a passé aucun test reçoit le corps `null`, pas une liste vide.
 * La vraie bibliothèque le décode ici, avec un moteur HTTP de remplacement.
 */
class DernierPositionnementTest {

    private fun lire(corps: String): LigneDePositionnement? = runBlocking {
        var chemin = ""
        val client = createSupabaseClient("https://exemple.test", "cle-publiable") {
            install(Postgrest)
            httpEngine = MockEngine { demande ->
                chemin = demande.url.encodedPath
                respond(
                    corps,
                    headers = headersOf(
                        HttpHeaders.ContentType,
                        ContentType.Application.Json.toString(),
                    ),
                )
            }
        }
        PasserelleParentSupabase(client).dernierPositionnement("enfant-1").also {
            assertEquals("/rest/v1/rpc/last_placement", chemin)
        }
    }

    @Test
    fun `aucun test passe se lit null, sans panne`() {
        assertNull(lire("null"))
    }

    @Test
    fun `un test passe garde sa date`() {
        val ligne = lire("""{"result":{},"ended_at":"2027-01-15T08:00:00+00:00"}""")
        assertEquals("2027-01-15T08:00:00+00:00", ligne?.termineLe)
    }
}
