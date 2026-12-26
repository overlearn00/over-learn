import Foundation
import Testing

@testable import OverlearnKit

/// Répond à la place du réseau, et garde ce qui est parti.
private final class StubbedSite: URLProtocol {
    struct Sent: Equatable {
        let url: String?
        let method: String?
        let token: String?
    }
    private static let lock = NSLock()
    nonisolated(unsafe) private static var answers: [(Int, String)] = []
    nonisolated(unsafe) private static var log: [Sent] = []

    static func prepare(_ answers: [(Int, String)]) {
        lock.withLock {
            self.answers = answers
            log = []
        }
    }
    static var sent: [Sent] { lock.withLock { log } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        let answer = Self.lock.withLock { () -> (Int, String)? in
            Self.log.append(
                Sent(
                    url: request.url?.absoluteString, method: request.httpMethod,
                    token: request.value(forHTTPHeaderField: "Authorization")))
            return Self.answers.isEmpty ? nil : Self.answers.removeFirst()
        }
        guard let answer, let url = request.url,
            let response = HTTPURLResponse(
                url: url, statusCode: answer.0, httpVersion: nil, headerFields: nil)
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.networkConnectionLost))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(answer.1.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

private struct TwoTokens: AuthGateway {
    var first: String? = "ancien"
    var second: String? = "neuf"
    func restore() async -> OverlearnUser? { nil }
    func signIn(email: String, password: String) async throws -> OverlearnUser {
        OverlearnUser(id: "u-1", email: email)
    }
    func signOut() async throws {}
    func accessToken() async -> String? { first }
    func renewedAccessToken() async -> String? { second }
}

@Suite("Appels au site", .serialized)
struct SiteCallsTests {
    private static let ok = #"{"ok":"admin.team.invited"}"#

    private func calls(_ tokens: TwoTokens = TwoTokens()) throws -> SiteCalls {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubbedSite.self]
        return try #require(
            SiteCalls(
                siteURL: URL(string: "https://exemple.test/"), tokens: tokens,
                configuration: configuration))
    }

    @Test("l'adresse du site ne sert qu'en HTTPS")
    func address() {
        #expect(SiteCalls.address(URL(string: "https://exemple.test/")) == "https://exemple.test")
        #expect(SiteCalls.address(nil) == nil)
        for refused in [
            "http://exemple.test", "exemple.test", "https://", "https://a@b.test",
            "https://b.test?x=1", "https://b.test#x", "https://a b",
        ] {
            #expect(SiteCalls.address(URL(string: refused)) == nil, "\(refused)")
        }
    }

    @Test("le jeton part dans l'en-tête, à cette adresse")
    func token() async throws {
        StubbedSite.prepare([(200, Self.ok)])
        let reply = try await calls().post(.invitation, ["role": .text("editor")])
        #expect(reply == .done("admin.team.invited"))
        #expect(
            StubbedSite.sent == [
                .init(
                    url: "https://exemple.test/api/admin/invitation", method: "POST",
                    token: "Bearer ancien")
            ])
    }

    @Test("un jeton refusé se renouvelle une fois, pas deux")
    func renewal() async throws {
        StubbedSite.prepare([(401, #"{"error":"error.OL004"}"#), (200, Self.ok)])
        #expect(try await calls().post(.plan, [:]) == .done("admin.team.invited"))
        #expect(StubbedSite.sent.map(\.token) == ["Bearer ancien", "Bearer neuf"])

        let refused = (401, #"{"error":"error.OL004"}"#)
        StubbedSite.prepare([refused, refused, (200, Self.ok)])
        #expect(try await calls().post(.plan, [:]) == .refused("error.OL004"))
        #expect(StubbedSite.sent.count == 2)

        StubbedSite.prepare([refused, (200, Self.ok)])
        let same = try calls(TwoTokens(second: "ancien"))
        #expect(await same.post(.plan, [:]) == .refused("error.OL004"))
    }

    @Test("sans jeton, rien ne part ; sans réponse, rien n'est renvoyé")
    func silence() async throws {
        StubbedSite.prepare([(200, Self.ok)])
        let signedOut = try calls(TwoTokens(first: nil))
        #expect(await signedOut.post(.plan, [:]) == .refused("error.OL004"))
        #expect(StubbedSite.sent.isEmpty)

        StubbedSite.prepare([])
        #expect(try await calls().post(.plan, [:]) == .lost)
        #expect(StubbedSite.sent.count == 1)
    }

    @Test("une redirection n'est pas suivie")
    func redirection() async throws {
        let url = try #require(URL(string: "https://ailleurs.test"))
        let task = URLSession.shared.dataTask(with: url)
        let response = try #require(
            HTTPURLResponse(url: url, statusCode: 302, httpVersion: nil, headerFields: nil))
        let next = await NoRedirection().urlSession(
            URLSession.shared, task: task, willPerformHTTPRedirection: response,
            newRequest: URLRequest(url: url))
        #expect(next == nil)
        task.cancel()
    }

    @Test("une réponse illisible est une réponse perdue")
    func reading() {
        func read(_ status: Int, _ body: String) -> SiteReply {
            .read(status: status, body: Data(body.utf8))
        }
        #expect(read(200, Self.ok) == .done("admin.team.invited"))
        #expect(read(403, #"{"error":"error.OL032"}"#) == .refused("error.OL032"))
        for (status, body) in [
            (200, ""), (200, "<html>"), (200, "[]"), (200, #"{"ok":1}"#), (502, "<html>"),
            (500, #"{"error":"Internal Server Error"}"#), (302, Self.ok),
        ] {
            #expect(read(status, body) == .lost, "\(status) \(body)")
        }
    }

    @Test("un état Stripe non lu n'est jamais dit synchronisé")
    func stripe() {
        func states(_ body: String) -> StripeStates {
            StripeStates(.read(status: 200, body: Data(body.utf8)))
        }
        let read = states(
            #"{"stripe":true,"plans":{"a":"synced","b":"unsynced","c":null,"d":"autre"}}"#)
        #expect(read.isConfigured == true)
        #expect(
            ["a", "b", "c", "d", "absente"].map { read[$0] }
                == [.synced, .unsynced, .irrelevant, .unknown, .unknown])
        for silent in [
            StripeStates(), StripeStates(.lost), states(#"{"plans":{"a":"synced"}}"#),
            states(#"{"stripe":"oui","plans":{"a":"synced"}}"#), states(#"{"stripe":true}"#),
        ] {
            #expect(silent.isConfigured == nil)
            #expect(silent["a"] == .unknown)
        }
    }
}
