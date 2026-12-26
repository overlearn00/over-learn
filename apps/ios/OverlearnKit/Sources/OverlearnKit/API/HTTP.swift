import Foundation

/**
 LA SESSION HTTP DE L'APPLICATION, ET SES DÉLAIS.

 Pourquoi ne pas prendre `URLSession.shared` : son délai par défaut est de
 **soixante secondes** par requête. Un parent dans un train, ou un enfant sur le
 Wi-Fi d'une salle d'attente, resterait une minute entière devant un
 tourniquet — et ne saurait pas si l'application est cassée ou si c'est le
 réseau. Dix secondes suffisent pour dire « ça ne répond pas » et rendre la main.

 `waitsForConnectivity = false` pour la même raison : sans réseau, on veut
 l'échec tout de suite (le repli embarqué prend alors la main et l'écran reste
 lisible), pas une attente silencieuse jusqu'au retour du Wi-Fi.

 Ce réglage a aussi fait la différence sur la suite XCUITest : avec le délai par
 défaut, le lancement de l'application restait plus d'une minute « non au
 repos », et les parcours expiraient avant d'avoir vu le premier écran. Un
 défaut de confort pour un parent était donc aussi un test impossible à jouer.
 */
public enum OverlearnHTTP {
    /// Le délai d'une requête, en secondes.
    public static let requestTimeout: TimeInterval = 10
    /// Le délai total d'un chargement (plusieurs requêtes comprises).
    public static let resourceTimeout: TimeInterval = 25

    public static let session = makeSession(requestTimeout, resourceTimeout)

    /**
     POUR CE QUI PÈSE : une image, ou un fichier d'import (lot A4).

     Deux mégaoctets en zone mal couverte demandent plus de vingt-cinq secondes. La
     personne a lancé ce geste et voit qu'il travaille : l'attente est ici la bonne
     réponse, et la couper lui ferait tout recommencer.
     */
    static let transfer = makeSession(30, 180)

    /// Au-delà, une demande part par `transfer`.
    private static let heavyBody = 64 * 1024

    private static func makeSession(
        _ request: TimeInterval, _ resource: TimeInterval
    ) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = request
        configuration.timeoutIntervalForResource = resource
        configuration.waitsForConnectivity = false
        // Aucun cache d'URL : les textes ont leur propre cache (UIStringsCache),
        // et une réponse de PostgREST gardée par le système donnerait un corpus
        // périmé sans que personne ne sache d'où il vient.
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuration)
    }

    /// Le `fetch` attendu par les clients Supabase.
    public static let fetch:
        @Sendable (URLRequest) async throws -> (Data, URLResponse) = { request in
            let isHeavy = (request.httpBody?.count ?? 0) > heavyBody
            return try await (isHeavy ? transfer : session).data(for: request)
        }
}
