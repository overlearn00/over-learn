import Foundation

/**
 MESSAGES AVEC PLURIEL — port de `packages/i18n/src/message.ts`.

 Un sous-ensemble d'ICU, volontairement petit, et le port doit s'arrêter
 EXACTEMENT au même endroit que l'original : sinon les deux implémentations ne
 refusent pas les mêmes textes, et la base — qui valide l'ICU à la saisie
 (`ui_strings_validate_icu`) — accepterait des textes qu'un seul client sait
 lire.

 Pris en charge :
   - `{nom}` remplacé par sa valeur ;
   - `{nom, plural, =0 {…} one {…} other {…}}` : `=N` d'abord, puis la
     catégorie de la langue, puis `other` ; `#` dans la branche choisie devient
     le nombre ;
   - des `{nom}` à l'intérieur d'une branche (récursion).

 Pas pris en charge, et qui doit le rester : `select`, `selectordinal`,
 l'échappement par apostrophe.

 Une variable absente laisse le BLOC ENTIER intact — un trou visible vaut mieux
 qu'un nombre inventé, et c'est ce qui permet de passer un gabarit à un écran
 qui le remplira lui-même.
 */

/// La valeur d'une variable de message. Un nombre et une chaîne ne se traitent
/// pas pareil : un nombre passe par le formateur de la langue (« 1 000 »), une
/// chaîne reste telle quelle — une version (« cgu-2026-01 ») n'est pas une
/// quantité.
public enum MessageValue: Sendable, Equatable {
    case number(Double)
    case text(String)
}

extension MessageValue: ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral,
    ExpressibleByStringLiteral
{
    public init(integerLiteral value: Int) { self = .number(Double(value)) }
    public init(floatLiteral value: Double) { self = .number(value) }
    public init(stringLiteral value: String) { self = .text(value) }
}

public typealias MessageVars = [String: MessageValue]

/// Le nombre tel que la langue l'écrit. Jamais `String(value)` : le français
/// écrit « 1 000 » avec une espace fine insécable, l'anglais « 1,000 ».
private func show(_ value: MessageValue, _ locale: OverlearnLocale) -> String {
    switch value {
    case .number(let number):
        guard number.isFinite else { return trimmedNumberText(number) }
        return number.formatted(.number.locale(locale.foundation))
    case .text(let text):
        return text
    }
}

/// `#` est TOUJOURS une quantité : il passe par le formateur, même reçu en
/// chaîne.
private func showCount(_ value: MessageValue, _ locale: OverlearnLocale) -> String {
    switch value {
    case .number:
        return show(value, locale)
    case .text(let text):
        guard let number = javaScriptNumber(text), number.isFinite else { return text }
        return number.formatted(.number.locale(locale.foundation))
    }
}

/// `Number(string)` de JavaScript, pour que les deux implémentations lisent une
/// chaîne de la même façon : une chaîne vide ou blanche vaut zéro là-bas, et
/// doit valoir zéro ici aussi.
private func javaScriptNumber(_ text: String) -> Double? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.isEmpty { return 0 }
    return Double(trimmed)
}

private func trimmedNumberText(_ value: Double) -> String {
    value == value.rounded() && abs(value) < 9e18 ? String(Int64(value)) : String(value)
}

/// La valeur d'une variable, PROPRE au dictionnaire passé par l'écran.
///
/// En JavaScript, `name in vars` répondait vrai pour `{constructor}` ou
/// `{toString}` : un texte contenant l'un de ces mots aurait affiché du code.
/// Un dictionnaire Swift n'a pas d'héritage, donc le piège n'existe pas ici —
/// mais les vecteurs l'interdisent quand même, pour que le jour où quelqu'un
/// remplace ce dictionnaire par un objet, l'interdiction tienne toujours.
private func own(_ vars: MessageVars?, _ name: String) -> MessageValue? {
    vars?[name]
}

/// L'indice de l'accolade fermante qui répond à celle de `start`.
private func matchingBrace(_ chars: [Character], _ start: Int) -> Int {
    var depth = 0
    var index = start
    while index < chars.count {
        if chars[index] == "{" {
            depth += 1
        } else if chars[index] == "}" {
            depth -= 1
            if depth == 0 { return index }
        }
        index += 1
    }
    return -1
}

/// `one {…} other {…}` -> [("one", "…"), ("other", "…")], dans l'ordre lu.
private func parseOptions(_ body: [Character]) -> [(selector: String, text: String)] {
    var options: [(selector: String, text: String)] = []
    var i = 0

    while i < body.count {
        while i < body.count, body[i].isWhitespace { i += 1 }
        if i >= body.count { break }

        let selectorStart = i
        while i < body.count, body[i] != "{", !body[i].isWhitespace { i += 1 }
        let selector = String(body[selectorStart..<i])

        while i < body.count, body[i].isWhitespace { i += 1 }
        guard i < body.count, body[i] == "{" else { break }

        let end = matchingBrace(body, i)
        if end < 0 { break }
        options.append((selector, String(body[(i + 1)..<end])))
        i = end + 1
    }

    return options
}

private func option(
    _ options: [(selector: String, text: String)], _ selector: String
) -> String? {
    options.first { $0.selector == selector }?.text
}

private func selectBranch(
    _ options: [(selector: String, text: String)],
    _ raw: MessageValue,
    _ locale: OverlearnLocale
) -> String? {
    let value: Double? =
        switch raw {
        case .number(let number): number
        case .text(let text): javaScriptNumber(text)
        }

    if let value, value.isFinite {
        // `=N` d'abord : une valeur exacte passe devant la catégorie de la
        // langue (« Aucun essai » plutôt que « 0 essai »).
        let exact = value == value.rounded() ? "=\(Int64(value))" : "=\(value)"
        if let branch = option(options, exact) { return branch }

        let category = PluralRules.select(value, locale)
        if let branch = option(options, category.rawValue) { return branch }
    }

    return option(options, "other")
}

private let pluralHead = try! NSRegularExpression(
    // `[A-Za-z0-9_]` et non `\w` : le `\w` d'ICU est compatible Unicode, celui
    // de JavaScript ne l'est pas. Un nom de variable accentué serait résolu ici
    // et laissé intact là-bas — deux clients, deux textes.
    pattern: "^\\s*([A-Za-z0-9_]+)\\s*,\\s*plural\\s*,([\\s\\S]*)$")

/// Le message, ses variables remplacées et ses pluriels résolus pour la langue.
///
/// Pure : elle se teste sans réseau et sans simulateur, sur le fichier de
/// vecteurs partagé.
public func formatMessage(
    _ template: String, _ vars: MessageVars?, _ locale: OverlearnLocale
) -> String {
    guard template.contains("{") else { return template }

    let chars = Array(template)
    var out = ""
    var i = 0

    while i < chars.count {
        guard let open = chars[i...].firstIndex(of: "{") else {
            out += String(chars[i...])
            break
        }

        out += String(chars[i..<open])
        let close = matchingBrace(chars, open)
        if close < 0 {
            // Accolade orpheline : on rend le reste tel quel plutôt que de
            // deviner.
            out += String(chars[open...])
            break
        }

        let inner = String(chars[(open + 1)..<close])
        let innerRange = NSRange(inner.startIndex..., in: inner)

        if let head = pluralHead.firstMatch(in: inner, range: innerRange) {
            let name = String(inner[Range(head.range(at: 1), in: inner)!])
            let body = Array(inner[Range(head.range(at: 2), in: inner)!])
            let raw = own(vars, name)
            let branch = raw.flatMap { selectBranch(parseOptions(body), $0, locale) }

            if let branch, let raw {
                out += formatMessage(
                    branch.replacingOccurrences(of: "#", with: showCount(raw, locale)),
                    vars,
                    locale
                )
            } else {
                out += String(chars[open...close])
            }
        } else {
            let name = inner.trimmingCharacters(in: .whitespaces)
            // `^\w+$` de JavaScript : ASCII seulement, exactement comme là-bas.
            let isPlainName =
                !name.isEmpty
                && name.unicodeScalars.allSatisfy {
                    ("a"..."z").contains(Character($0)) || ("A"..."Z").contains(Character($0))
                        || ("0"..."9").contains(Character($0)) || $0 == "_"
                }
            if isPlainName, let value = own(vars, name) {
                out += show(value, locale)
            } else {
                out += String(chars[open...close])
            }
        }

        i = close + 1
    }

    return out
}
