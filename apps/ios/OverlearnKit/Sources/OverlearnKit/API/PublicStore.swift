import Foundation
import Observation

/**
 CE QU'UN VISITEUR SANS COMPTE PEUT VOIR : réglages publics, matières, langues,
 textes légaux. Rien n'est gardé sur le disque (ADR 0049).
 */
@Observable
@MainActor
public final class PublicStore {
    public private(set) var settings = SiteSettings()
    public private(set) var subjects: [Subject] = []
    public private(set) var languages: [AppLanguage] = []
    public private(set) var legalPages: [LegalDocumentType: LegalPage] = [:]
    /// Le refus de la lecture d'un texte légal, seul écran qui n'a rien à
    /// montrer sans sa réponse.
    public private(set) var errorKey: String?

    private let gateway: any PublicGateway

    public init(gateway: any PublicGateway) {
        self.gateway = gateway
    }

    /// Trois lectures indépendantes, et chacune garde son repli : un visiteur
    /// hors ligne voit l'écran de connexion et la démo, pas une panne.
    public func load() async {
        let gateway = self.gateway
        async let settings = try? gateway.siteSettings()
        async let subjects = try? gateway.subjects()
        async let languages = try? gateway.languages()
        if let value = await settings { self.settings = value }
        if let value = await subjects { self.subjects = value }
        if let value = await languages { self.languages = value }
    }

    public func loadLegalPage(_ type: LegalDocumentType) async {
        errorKey = nil
        do {
            guard let page = try await gateway.legalPage(type) else {
                errorKey = OverlearnErrorKeys.generic
                return
            }
            legalPages[type] = page
        } catch let failure as OverlearnRequestFailure {
            errorKey = failure.errorKey
        } catch {
            errorKey = OverlearnErrorKeys.generic
        }
    }
}
