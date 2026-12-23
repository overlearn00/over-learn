import Foundation
import PostgREST

/// Ce que le produit laisse ouvert à qui n'a pas de compte — port de
/// `getSiteSettings` (`apps/web/lib/site.ts`).
public struct SiteSettings: Sendable, Equatable {
    public let signUpOpen: Bool
    public let demoOpen: Bool

    /// Les valeurs de repli sont celles du web : inscriptions fermées, démo
    /// ouverte. C'est aussi l'état réel du produit.
    public init(signUpOpen: Bool = false, demoOpen: Bool = true) {
        self.signUpOpen = signUpOpen
        self.demoOpen = demoOpen
    }
}

public enum LegalDocumentType: String, Sendable, Hashable, Identifiable {
    case terms
    case privacy

    public var id: String { rawValue }
}

/**
 Un texte légal publié, avec son corps.

 Le corps est du texte avec deux marques et deux seulement : `#` ou `##` en tête
 de ligne pour un intertitre, `**` ignoré. C'est ce que rend la page web
 `/mentions/[type]` ; un moteur Markdown complet en montrerait plus d'un côté que
 de l'autre.
 */
public struct LegalPage: Decodable, Sendable, Equatable {
    public enum Block: Sendable, Equatable {
        case heading(String)
        case paragraph(String)
    }

    public let version: String
    public let title: LocalisedText?
    public let body: LocalisedText?
    public let publishedAt: Date?

    enum CodingKeys: String, CodingKey {
        case version
        case title
        case body
        case publishedAt = "published_at"
    }

    public init(
        version: String, title: LocalisedText?, body: LocalisedText?, publishedAt: Date?
    ) {
        self.version = version
        self.title = title
        self.body = body
        self.publishedAt = publishedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(String.self, forKey: .version)
        title = try container.decodeIfPresent(LocalisedText.self, forKey: .title)
        body = try container.decodeIfPresent(LocalisedText.self, forKey: .body)
        publishedAt = try container.decodeIfPresent(String.self, forKey: .publishedAt)
            .flatMap(OverlearnTimestamp.date(from:))
    }

    public func name(_ locale: OverlearnLocale) -> String { localised(title, locale) }

    public func blocks(_ locale: OverlearnLocale) -> [Block] {
        localised(body, locale)
            .components(separatedBy: .newlines)
            .map {
                $0.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "**", with: "")
            }
            .filter { !$0.isEmpty }
            .map { line in
                for mark in ["## ", "# "] where line.hasPrefix(mark) {
                    return .heading(String(line.dropFirst(mark.count)))
                }
                return .paragraph(line)
            }
    }
}

/**
 LES LECTURES SANS COMPTE, avec la seule clé publiable.

 La RLS n'ouvre à un visiteur que des référentiels actifs, les réglages publics
 et les textes légaux publiés. Une passerelle à part, et non celle du parent :
 un écran d'avant la connexion n'a pas l'objet qui sait lire un compte.
 */
public protocol PublicGateway: Sendable {
    func siteSettings() async throws -> SiteSettings
    func subjects() async throws -> [Subject]
    func languages() async throws -> [AppLanguage]
    /// La dernière version publiée, ou `nil` si aucune ne l'est.
    func legalPage(_ type: LegalDocumentType) async throws -> LegalPage?
}

public final class SupabasePublicGateway: PublicGateway {
    private let config: OverlearnConfig
    private let client: PostgrestClient

    public init(config: OverlearnConfig) {
        self.config = config
        self.client = PostgrestClient(
            url: config.supabaseURL.appendingPathComponent("rest/v1"),
            headers: [
                "apikey": config.publishableKey,
                "Authorization": "Bearer \(config.publishableKey)",
            ],
            logger: nil,
            fetch: OverlearnHTTP.fetch,
            retryEnabled: false
        )
    }

    private struct AuthSettings: Decodable {
        let disable_signup: Bool?
    }

    /// Le réglage du serveur d'authentification. Sans réponse, `true` comme sur
    /// le web : c'est l'autre réglage qui décide, et le serveur refuserait de
    /// toute façon l'inscription (`auth.error.signUpClosed`).
    private func authAllowsSignUp() async -> Bool {
        var request = URLRequest(
            url: config.supabaseURL.appendingPathComponent("auth/v1/settings"))
        request.setValue(config.publishableKey, forHTTPHeaderField: "apikey")
        guard let (data, _) = try? await OverlearnHTTP.fetch(request),
            let settings = try? JSONDecoder().decode(AuthSettings.self, from: data)
        else { return true }
        return settings.disable_signup != true
    }

    private static let signUpKey = "public_signup_open"
    private static let demoKey = "demo_mode_enabled"

    public func siteSettings() async throws -> SiteSettings {
        async let authOpen = authAllowsSignUp()
        do {
            let response: PostgrestResponse<[AppSettingRow]> =
                try await client
                .from("app_settings")
                .select("key,value")
                .in("key", values: [Self.signUpKey, Self.demoKey])
                .execute()
            func value(_ key: String) -> Bool? { response.value.first { $0.key == key }?.bool }
            let settingOpen = value(Self.signUpKey) ?? false
            let serverOpen = await authOpen
            return SiteSettings(
                signUpOpen: settingOpen && serverOpen, demoOpen: value(Self.demoKey) ?? true)
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func subjects() async throws -> [Subject] {
        do {
            let response: PostgrestResponse<[Subject]> =
                try await client
                .from("subjects")
                .select("code,label,short_label")
                .eq("is_active", value: true)
                .order("sort_order")
                .execute()
            return response.value
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func languages() async throws -> [AppLanguage] {
        do {
            let response: PostgrestResponse<[AppLanguage]> =
                try await client
                .from("languages")
                .select("code,label")
                .eq("is_active", value: true)
                .order("sort_order")
                .execute()
            return response.value
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func legalPage(_ type: LegalDocumentType) async throws -> LegalPage? {
        do {
            let response: PostgrestResponse<[LegalPage]> =
                try await client
                .from("legal_documents")
                .select("version,title,body,published_at")
                .eq("doc_type", value: type.rawValue)
                .order("published_at", ascending: false)
                .limit(1)
                .execute()
            return response.value.first
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }
}
