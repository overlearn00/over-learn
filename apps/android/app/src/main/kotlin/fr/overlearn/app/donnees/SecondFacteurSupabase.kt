package fr.overlearn.app.donnees

import fr.overlearn.core.admin.CleDeSecurite
import fr.overlearn.core.admin.InscriptionEnCours
import fr.overlearn.core.admin.PorteDuSecondFacteur
import fr.overlearn.core.admin.RefusDuSecondFacteur
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.auth.exception.AuthRestException
import io.github.jan.supabase.auth.mfa.AuthenticatorAssuranceLevel
import io.github.jan.supabase.auth.mfa.FactorType
import io.github.jan.supabase.exceptions.HttpRequestException
import io.github.jan.supabase.exceptions.RestException
import java.io.IOException
import kotlinx.coroutines.CancellationException

/**
 * LE SECOND FACTEUR, PAR LA BIBLIOTHÈQUE DÉJÀ PRÉSENTE (ADR 0069, ADR 0092).
 *
 * `verifier` rend une session `aal2` que `supabase-kt` importe elle-même : elle
 * passe par le même `SessionManager` que la connexion, donc par le coffre chiffré
 * du Keystore, et survit au rafraîchissement comme à une relance. Rien n'est
 * recopié ici, et rien n'est journalisé : ni code, ni secret, ni jeton.
 */
public class SecondFacteurSupabase(private val client: SupabaseClient) : PorteDuSecondFacteur {

    override suspend fun cles(): List<CleDeSecurite> = geste {
        client.auth.mfa.retrieveFactorsForCurrentUser()
            .filter { it.factorType == "totp" }
            .map { CleDeSecurite(id = it.id, confirmee = it.isVerified) }
    }

    /**
     * Lu dans le jeton en cours. Illisible, il ferme : l'écran redemande un code.
     */
    override suspend fun sessionVerifiee(): Boolean = try {
        client.auth.mfa.getAuthenticatorAssuranceLevel().current ==
            AuthenticatorAssuranceLevel.AAL2
    } catch (annulation: CancellationException) {
        throw annulation
    } catch (_: Exception) {
        false
    }

    override suspend fun inscrire(nom: String): InscriptionEnCours = geste {
        val facteur = client.auth.mfa.enroll(FactorType.TOTP, friendlyName = nom)
        InscriptionEnCours(id = facteur.id, secret = facteur.data.secret)
    }

    override suspend fun verifier(id: String, code: String) {
        geste { client.auth.mfa.createChallengeAndVerify(factorId = id, code = code) }
    }

    override suspend fun retirer(id: String) {
        geste { client.auth.mfa.unenroll(id) }
        // GoTrue ramène à `aal1` les sessions ouvertes par cette clé, mais le
        // jeton déjà émis ne l'apprend qu'au rafraîchissement suivant. On le
        // demande tout de suite. S'il échoue (réseau coupé), le jeton expire de
        // lui-même dans l'heure : le retrait, lui, a eu lieu.
        try {
            client.auth.refreshCurrentSession()
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (_: Exception) {
            // Rien à dire : voir ci-dessus.
        }
    }

    private suspend fun <T> geste(appel: suspend () -> T): T = try {
        appel()
    } catch (annulation: CancellationException) {
        throw annulation
    } catch (refus: AuthRestException) {
        throw RefusDuSecondFacteur(code = refus.errorCode?.value)
    } catch (_: RestException) {
        throw RefusDuSecondFacteur()
    } catch (_: HttpRequestException) {
        throw RefusDuSecondFacteur(horsLigne = true)
    } catch (_: IOException) {
        throw RefusDuSecondFacteur(horsLigne = true)
    } catch (_: Exception) {
        throw RefusDuSecondFacteur()
    }
}
