import Testing

@testable import OverlearnKit

/// La table de correspondance des erreurs — copie fidèle de `lib/errors.ts`.
@Suite("Clés d'erreur")
struct ErrorKeysTests {
    @Test("un code de la base devient sa clé error.OLxxx")
    func ownCodes() {
        #expect(OverlearnErrorKeys.database(code: "OL012") == "error.OL012")
        #expect(OverlearnErrorKeys.rpc(code: "OL004") == "error.OL004")
    }

    @Test("un refus de la RLS dit « cet élément n'est pas à vous »")
    func forbidden() {
        #expect(OverlearnErrorKeys.database(code: "42501") == "error.forbidden")
    }

    /**
     UNE ÉCRITURE QUI NE RETROUVE PAS SA LIGNE DIT LA MÊME CHOSE QU'UN REFUS.

     Depuis que `updateChild` et `updateProfile` relisent leur ligne
     (`.select("id").single()`), un refus de la RLS n'arrive plus en 42501 mais
     en PGRST116 — « aucune ligne » là où une seule était demandée. Sans la
     ligne de correspondance, ce code retombait sur `error.generic` :
     « L'opération n'a pas abouti. Réessayez. », qui invite à refaire ce qui ne
     peut pas marcher. Supprimez-la dans `OverlearnErrorKeys.database` et ce
     test rougit.
     */
    @Test("une ligne invisible après écriture dit aussi « pas à vous »")
    func rowNotFoundAfterWrite() {
        #expect(OverlearnErrorKeys.database(code: "PGRST116") == "error.forbidden")
        #expect(OverlearnErrorKeys.rpc(code: "PGRST116") == "error.forbidden")
    }

    @Test("le garde-fou du dernier administrateur a son propre message")
    func lastAdmin() {
        #expect(OverlearnErrorKeys.database(code: "23001") == "error.lastAdmin")
    }

    @Test("un code INCONNU retombe sur une clé générique, jamais sur le message du serveur")
    func unknownCode() {
        #expect(OverlearnErrorKeys.database(code: "42P01") == "error.generic")
        #expect(OverlearnErrorKeys.database(code: nil) == "error.generic")
        #expect(OverlearnErrorKeys.auth(code: "quelque_chose_de_neuf") == "auth.error.generic")
    }

    @Test("les codes GoTrue sont traduits comme sur le web")
    func authCodes() {
        #expect(OverlearnErrorKeys.auth(code: "invalid_credentials") == "auth.error.invalidCredentials")
        #expect(OverlearnErrorKeys.auth(code: "signup_disabled") == "auth.error.signUpClosed")
        #expect(OverlearnErrorKeys.auth(code: "over_request_rate_limit") == "auth.error.rateLimit")
        // Une réauthentification demandée est un de NOS codes, pas un code
        // GoTrue : la ligne existe pour ça.
        #expect(OverlearnErrorKeys.auth(code: "reauthentication_needed") == "error.OL004")
    }

    @Test("chaque clé de la table existe dans le corpus de textes")
    func keysExist() {
        // Une clé d'erreur absente de `ui_strings` afficherait du VIDE au
        // moment précis où le parent a besoin d'une explication.
        for key in OverlearnErrorKeys.authCodes.values where !key.hasPrefix("error.OL") {
            #expect(BundledFallback.french[key] != nil, "clé absente du corpus : \(key)")
        }
        #expect(BundledFallback.french["error.generic"] != nil)
        #expect(BundledFallback.french["error.forbidden"] != nil)
        #expect(BundledFallback.french["error.lastAdmin"] != nil)
        #expect(BundledFallback.french["auth.error.generic"] != nil)
    }
}
