import Foundation

/**
 TYPOGRAPHIE FRANÇAISE, À L'AFFICHAGE — port de
 `packages/i18n/src/typography.ts`.

 Le français met une espace avant `: ; ! ?`, avant un guillemet fermant et avant
 `%`, et une espace après un guillemet ouvrant. Si cette espace est ordinaire,
 la ligne peut se couper dessus : on lit alors une ligne qui commence par
 `» mot` ou par `?`, et un lecteur débutant trébuche exactement là. L'espace
 correcte est donc une ESPACE FINE INSÉCABLE (U+202F).

 POURQUOI À L'AFFICHAGE ET NON EN BASE : le texte stocké reste tel qu'Aïda l'a
 écrit, avec une espace ordinaire tapée au clavier. Personne ne doit lui
 demander de connaître U+202F, et la règle n'est pas la même en anglais.

 Ce que la fonction ne touche pas, et pourquoi :
   - les adresses web et électroniques : une fine dans une URL la casse ;
   - `12:30` : deux points entre chiffres ne sont pas une ponctuation de phrase ;
   - `%` qui ne suit pas un nombre (le `%s` d'un gabarit) ;
   - les autres langues.

 Les caractères invisibles sont écrits en ÉCHAPPEMENT (`\u{202F}`) et jamais en
 littéral : un copier-coller d'espaces invisibles d'un éditeur à l'autre est la
 meilleure façon de perdre une heure.
 */

/// Espace fine insécable.
public let narrowNoBreakSpace = "\u{202F}"

/// Espace insécable ordinaire.
public let noBreakSpace = "\u{00A0}"

/// Les espaces qu'on remplace par une fine : ordinaire, insécable, déjà fine.
private let spaceClass = "[ \u{00A0}\u{202F}]"

/// Adresses web et électroniques : protégées telles quelles.
private let protectedPattern =
    "(?:https?://|mailto:|tel:|www\\.)\\S+|[^\\s@]+@[^\\s@]+\\.[^\\s@]+"

/// Ponctuation qui réclame une fine AVANT elle.
/// `[!?]+` en un seul groupe : « Quoi ?! » prend une fine, pas deux.
private let beforePattern = "(\(spaceClass)*)([;»]|[!?]+|%|:)"

/// Guillemet ouvrant : la fine va APRÈS lui.
private let afterOpeningPattern = "(«)(\(spaceClass)*)"

private let protectedRegex = try! NSRegularExpression(pattern: protectedPattern)
private let beforeRegex = try! NSRegularExpression(pattern: beforePattern)
private let afterOpeningRegex = try! NSRegularExpression(pattern: afterOpeningPattern)

private func isDigit(_ scalar: unichar?) -> Bool {
    guard let scalar, let character = Unicode.Scalar(scalar) else { return false }
    return ("0"..."9").contains(Character(character))
}

/// Applique les fines à un fragment déjà débarrassé des adresses.
///
/// Le travail se fait en UTF-16 (`NSString`), comme en JavaScript : les deux
/// implémentations comptent donc les caractères de la même façon, et un emoji
/// ne décale pas l'une par rapport à l'autre.
private func spaceFragment(_ fragment: String) -> String {
    let whole = fragment as NSString
    var result = ""
    var cursor = 0

    for match in beforeRegex.matches(
        in: fragment, range: NSRange(location: 0, length: whole.length))
    {
        let spaceRange = match.range(at: 1)
        let punctuationRange = match.range(at: 2)
        let punctuation = whole.substring(with: punctuationRange)
        let hasSpace = spaceRange.length > 0

        let beforeIndex = match.range.location - 1
        let before: unichar? = beforeIndex >= 0 ? whole.character(at: beforeIndex) : nil
        let afterIndex = match.range.location + match.range.length
        let after: unichar? =
            afterIndex < whole.length ? whole.character(at: afterIndex) : nil

        var keepAsIs = false

        // Rien devant quoi poser la fine : la ponctuation ouvre le fragment.
        if before == nil, !hasSpace { keepAsIs = true }

        if punctuation == ":" {
            // `12:30`, et le `::` d'un sélecteur recopié dans un texte.
            if isDigit(before), isDigit(after) { keepAsIs = true }
            if let after, let scalar = Unicode.Scalar(after),
                Character(scalar) == "/" || Character(scalar) == ":"
            {
                keepAsIs = true
            }
        }

        // `%` est un pourcentage quand il suit un nombre, et seulement là.
        if punctuation == "%", !isDigit(before) { keepAsIs = true }

        result += whole.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
        result += keepAsIs
            ? whole.substring(with: match.range)
            : "\(narrowNoBreakSpace)\(punctuation)"
        cursor = match.range.location + match.range.length
    }

    result += whole.substring(from: cursor)

    // Guillemet ouvrant : la fine le suit, et l'espace éventuellement déjà
    // présente est remplacée, jamais doublée.
    let afterOpened = afterOpeningRegex.stringByReplacingMatches(
        in: result,
        range: NSRange(location: 0, length: (result as NSString).length),
        withTemplate: "$1\(narrowNoBreakSpace)"
    )
    return afterOpened
}

/**
 Le texte, avec les espaces fines insécables du français.

 Idempotente : une fine déjà posée est conservée, donc appliquer la fonction
 deux fois ne double jamais l'espace. Elle tourne à chaque affichage ; un texte
 relu ne doit pas s'écarter à chaque passage.
 */
public func frenchTypography(_ text: String) -> String {
    if text.isEmpty { return text }

    let whole = text as NSString
    var result = ""
    var cursor = 0

    // Les adresses sont recopiées sans y toucher ; tout le reste passe par la
    // règle. Une substitution globale ne saurait pas faire la différence entre
    // le `:` de « Voir : » et celui de « https:// ».
    for match in protectedRegex.matches(
        in: text, range: NSRange(location: 0, length: whole.length))
    {
        result += spaceFragment(
            whole.substring(with: NSRange(location: cursor, length: match.range.location - cursor)))
        result += whole.substring(with: match.range)
        cursor = match.range.location + match.range.length
    }

    return result + spaceFragment(whole.substring(from: cursor))
}

/// Le texte tel qu'il doit s'afficher dans la langue demandée.
///
/// Seul le français a ces espaces. L'anglais colle sa ponctuation au mot, et
/// l'appliquer là-bas ajouterait un blanc que personne n'écrit.
public func applyTypography(_ text: String, _ locale: OverlearnLocale) -> String {
    locale == .default ? frenchTypography(text) : text
}
