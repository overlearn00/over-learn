import Foundation
import PostgREST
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
     « Quelque chose n'a pas fonctionné. Réessayez. », qui invite à refaire ce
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

/**
 LA PANNE DE RÉSEAU, SÉPARÉE DU REFUS DU SERVEUR (lot I9).

 Ces épreuves portent sur la FRONTIÈRE, c'est-à-dire sur le seul endroit où le
 porteur de l'échec décide de ce que l'écran dira. Elles construisent de vraies
 `URLError` et une vraie `PostgrestError` décodée depuis la réponse de PostgREST
 — pas des doublures — parce que c'est précisément la forme réelle de l'erreur
 qui était en question : `URLSession` remonte une `URLError` NON EMBALLÉE à
 travers `HTTPClient.send` et `PostgrestBuilder.execute`.
 */
@Suite("Panne de réseau et refus du serveur")
struct OfflineDistinctionTests {
    private func postgrest(code: String) throws -> PostgrestError {
        // La seule façon honnête d'obtenir un code : le décoder comme le fait
        // le client, depuis le corps que PostgREST renvoie.
        let corps = #"{"code":"\#(code)","message":"refus","details":null,"hint":null}"#
        return try JSONDecoder().decode(PostgrestError.self, from: Data(corps.utf8))
    }

    @Test("une demande qui n'est jamais arrivée demande la clé « hors ligne »")
    func networkFailures() {
        for code: URLError.Code in [
            .notConnectedToInternet, .networkConnectionLost, .timedOut,
            .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed,
            .dataNotAllowed, .internationalRoamingOff, .callIsActive,
        ] {
            let échec = OverlearnRequestFailure(postgrest: URLError(code))
            #expect(échec.errorKey == OverlearnErrorKeys.offline, "code \(code.rawValue)")
            #expect(échec.isOffline, "code \(code.rawValue)")
        }
    }

    @Test("un refus du serveur reste un refus, et ne propose pas de refaire")
    func serverRefusals() throws {
        let interdit = OverlearnRequestFailure(postgrest: try postgrest(code: "42501"))
        #expect(interdit.errorKey == "error.forbidden")
        #expect(interdit.isOffline == false)

        let notre = OverlearnRequestFailure(postgrest: try postgrest(code: "OL050"))
        #expect(notre.errorKey == "error.OL050")
        #expect(notre.isOffline == false)
    }

    @Test("une tâche annulée n'est pas une panne : l'enfant a tourné la page")
    func cancellationIsNotOffline() {
        // `cancelled` arrive quand l'écran se ferme ou qu'un geste en remplace
        // un autre. Annoncer « pas de connexion » ferait chercher un problème
        // de Wi-Fi à qui n'a fait que changer d'avis.
        #expect(OverlearnErrorKeys.isOffline(URLError(.cancelled)) == false)
        #expect(OverlearnErrorKeys.isOffline(URLError(.badServerResponse)) == false)
        #expect(OverlearnErrorKeys.isOffline(URLError(.unsupportedURL)) == false)
    }

    @Test("une réponse illisible est notre faute, pas une panne de réseau")
    func decodingIsNotOffline() {
        let échec = OverlearnRequestFailure(
            postgrest: DecodingError.dataCorrupted(
                .init(codingPath: [], debugDescription: "inlisible")))
        #expect(échec.errorKey == OverlearnErrorKeys.generic)
        #expect(échec.isOffline == false)
    }

    @Test("un échec construit à la main ne propose pas de refaire sans qu'on le dise")
    func handBuiltFailureDefault() {
        #expect(OverlearnRequestFailure(errorKey: "error.notFound").isOffline == false)
        #expect(
            OverlearnRequestFailure(errorKey: OverlearnErrorKeys.offline, isOffline: true)
                .isOffline)
    }

    /**
     LA CLÉ ATTENDUE NE LAISSE PAS L'ÉCRAN MUET — aujourd'hui comme demain.

     Écrite pour tenir des DEUX côtés de l'événement : tant que la clé n'est pas
     en base, le texte servi est celui de son repli ; le jour où elle y entre,
     c'est le sien. Dans les deux cas, ce n'est jamais la clé brute, et jamais
     le vide. `error.offline` a fait ce trajet le 2026-12-10 : elle est en base,
     donc elle a quitté cette table — il n'en reste qu'une, `common.retry`.
     */
    @Test("chaque clé attendue a un repli qui EXISTE dans le corpus")
    func expectedKeysHaveFallback() {
        // La table entière, et non deux clés écrites à la main : une entrée
        // ajoutée demain sans repli ferait échouer cette épreuve, pas un
        // écran chez un enfant.
        for (clé, repli) in OverlearnErrorKeys.awaited {
            #expect(BundledFallback.french[repli] != nil, "repli absent pour \(clé) : \(repli)")
        }
        #expect(OverlearnErrorKeys.awaited.count == 1)
    }

    @Test("une clé attendue ne sort JAMAIS brute ni vide à l'écran")
    func expectedKeysNeverShowRaw() {
        // Écrite pour tenir des DEUX côtés de l'événement : tant qu'Aïda n'a
        // pas posé la clé, le texte servi est celui du repli ; le jour où elle
        // la pose, c'est le sien. Dans les deux cas, jamais la clé, jamais le
        // vide — c'est exactement ce que la première capture du lot montrait,
        // avant que `StatusMessage` ne passe par la table.
        let traducteur = Translator(strings: BundledFallback.french, locale: .fr)
        for clé in OverlearnErrorKeys.awaited.keys {
            let texte = traducteur(clé, orElse: OverlearnErrorKeys.fallback(for: clé))
            #expect(!texte.isEmpty, "texte vide pour \(clé)")
            #expect(texte != clé, "clé brute à l'écran pour \(clé)")
        }
    }

    @Test("le repli d'une clé ORDINAIRE est elle-même : les écrans n'ont rien à savoir")
    func fallbackOfAnOrdinaryKey() {
        #expect(OverlearnErrorKeys.fallback(for: "error.forbidden") == "error.forbidden")
        // `error.offline` EST EN BASE depuis le 2026-12-10 : elle a quitté la
        // table des clés attendues, elle est redevenue une clé ordinaire, et
        // son repli est donc elle-même. Cette ligne tenait l'inverse jusque-là.
        #expect(
            OverlearnErrorKeys.fallback(for: OverlearnErrorKeys.offline)
                == OverlearnErrorKeys.offline)
        // Le contraste reste tenu, par la seule clé qui attend encore la base.
        #expect(OverlearnErrorKeys.fallback(for: OverlearnErrorKeys.retry) == "site.sample.again")
    }
}
