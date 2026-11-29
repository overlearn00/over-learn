import Foundation
import Testing

@testable import OverlearnKit

/**
 LE FICHIER DE VECTEURS PARTAGÉ (ADR 0053).

 `packages/i18n/test-vectors` (`icu.json` et `typographie.json`) est lu par la suite TypeScript ET par
 celle-ci. UN seul fichier : un pluriel résolu différemment en Swift et en
 TypeScript donnerait « Tu as réussi 1 questions sur 2 » sur un seul des deux
 clients, et c'est exactement le défaut qu'on refuse de voir revenir.

 Le chemin part de `#filePath` et non d'une ressource copiée : copier le fichier
 dans le paquet en ferait deux, donc deux vérités, donc un jour deux
 comportements. `swift test` tourne depuis le dépôt ; le lien est donc toujours
 valide là où cette suite s'exécute.
 */
enum Vectors {
    static var repositoryRoot: URL {
        // Tests/OverlearnKitTests/Vectors.swift -> ... -> racine du dépôt
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // OverlearnKitTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // OverlearnKit
            .deletingLastPathComponent()  // ios
            .deletingLastPathComponent()  // apps
            .deletingLastPathComponent()  // racine du dépôt
    }

    static func load<T: Decodable>(_ name: String, as type: T.Type) throws -> T {
        let url = repositoryRoot
            .appendingPathComponent("packages/i18n/test-vectors")
            .appendingPathComponent(name)
        return try JSONDecoder().decode(type, from: Data(contentsOf: url))
    }
}

/// Une variable de vecteur : un nombre ou une chaîne, comme en JSON.
enum VectorValue: Decodable {
    case number(Double)
    case text(String)

    init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let number = try? container.decode(Double.self) {
            self = .number(number)
        } else {
            self = .text(try container.decode(String.self))
        }
    }

    var messageValue: MessageValue {
        switch self {
        case .number(let number): return .number(number)
        case .text(let text): return .text(text)
        }
    }
}

struct IcuVector: Decodable {
    let cas: String
    let gabarit: String
    let variables: [String: VectorValue]
    let locale: String
    let attendu: String

    var vars: MessageVars {
        variables.mapValues(\.messageValue)
    }
}

struct TypographyVector: Decodable {
    let cas: String
    let entree: String
    let locale: String
    let attendu: String
}

struct VectorFile<Case: Decodable>: Decodable {
    let cas: [Case]
}

extension IcuVector: CustomTestStringConvertible {
    var testDescription: String { cas }
}

extension TypographyVector: CustomTestStringConvertible {
    var testDescription: String { cas }
}
