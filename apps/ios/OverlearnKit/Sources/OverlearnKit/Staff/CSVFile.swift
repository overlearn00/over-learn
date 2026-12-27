import Foundation

/**
 LIRE ET ÉCRIRE UN CSV (lot A4) — port de `apps/web/lib/csv.ts`, règle pour règle.

 Un fichier lu autrement ici que sur le site donnerait deux rapports pour les mêmes
 lignes. Rien n'est jugé : la base dit si une ligne est bonne.

 Tout se compte en `Unicode.Scalar`. Pour Swift, « retour chariot, saut de ligne »
 est UN caractère, et une apostrophe suivie d'un accent en est un autre : la fin de
 ligne de Windows ne serait jamais reconnue.
 */
public enum CSVFile {
    /// Au-delà, le fichier ne se lit même pas : deux mille lignes en sont loin.
    public static let maximumBytes = 10 * 1024 * 1024

    private static let mark: Unicode.Scalar = "\u{FEFF}"
    private static let separator: Unicode.Scalar = ";"
    private static let formulaStarts: Set<Unicode.Scalar> = ["=", "+", "-", "@", "\t", "\r"]

    /**
     Le texte du fichier, ou `nil` s'il n'est pas en UTF-8.

     Décodé quand même, chaque accent deviendrait un caractère de remplacement, écrit
     dans un contenu publié si « mettre à jour » est coché. L'encodage d'origine ne se
     devine pas : on refuse.
     */
    public static func text(of bytes: Data) -> String? {
        String(bytes: bytes, encoding: .utf8).map(withoutMark)
    }

    /// Les lignes et leurs cellules. Une cellule entre guillemets peut contenir le
    /// séparateur et des retours à la ligne.
    public static func rows(_ text: String) -> [[String]] {
        let text = Array(withoutMark(text).unicodeScalars)
        if text.allSatisfy(isBlank) { return [] }
        let separator = detected(in: text.prefix { $0 != "\n" })

        var rows: [[String]] = []
        var row: [String] = []
        var cell = String.UnicodeScalarView()
        var isQuoted = false

        func endCell() {
            row.append(withoutApostrophe(String(cell)))
            cell = String.UnicodeScalarView()
        }

        var index = 0
        while index < text.count {
            let read = text[index]
            index += 1
            if isQuoted {
                if read != "\"" {
                    cell.append(read)
                } else if index < text.count, text[index] == "\"" {
                    // Deux guillemets de suite : un guillemet littéral.
                    cell.append(read)
                    index += 1
                } else {
                    isQuoted = false
                }
            } else if read == "\"" {
                isQuoted = true
            } else if read == separator {
                endCell()
            } else if read == "\n" {
                endCell()
                rows.append(row)
                row = []
            } else if read != "\r" {
                cell.append(read)
            }
        }
        // La dernière ligne n'est pas forcément terminée par un retour.
        if !cell.isEmpty || !row.isEmpty {
            endCell()
            rows.append(row)
        }
        // Une ligne entièrement vide n'est pas une donnée.
        return rows.filter { $0.contains { !$0.unicodeScalars.allSatisfy(isBlank) } }
    }

    /// Chaque ligne sous les noms de la première. « Subject code » et « subject-code »
    /// valent `subject_code` ; une colonne sans nom disparaît, une cellule absente est
    /// vide.
    public static func objects(_ rows: [[String]]) -> [[String: String]] {
        let keys = (rows.first ?? []).map(key)
        return rows.dropFirst().map { row in
            var object: [String: String] = [:]
            for (index, key) in keys.enumerated() where !key.isEmpty {
                object[key] = index < row.count ? row[index] : ""
            }
            return object
        }
    }

    /// Un fichier prêt pour Excel : marque en tête, point-virgule, retours de Windows.
    public static func write(_ rows: [[String]]) -> String {
        let lines = rows.map { row in
            row.map { quoted(withApostrophe($0)) }.joined(separator: String(separator))
        }
        return String(mark) + lines.joined(separator: "\r\n") + "\r\n"
    }

    // --------------------------------------------------------------- le détail

    private static func withoutMark(_ text: String) -> String {
        guard text.unicodeScalars.first == mark else { return text }
        return String(text.unicodeScalars.dropFirst())
    }

    private static func detected(in header: ArraySlice<Unicode.Scalar>) -> Unicode.Scalar {
        func count(_ candidate: Unicode.Scalar) -> Int { header.filter { $0 == candidate }.count }
        let (semicolons, commas, tabs) = (count(";"), count(","), count("\t"))
        if tabs > semicolons, tabs > commas { return "\t" }
        return commas > semicolons ? "," : separator
    }

    /// Ce que JavaScript appelle un blanc : l'espace insécable et la marque en sont.
    private static func isBlank(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x09...0x0D, 0x20, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F,
            0x3000, 0xFEFF:
            return true
        default: return false
        }
    }

    private static func key(_ name: String) -> String {
        let start = name.unicodeScalars.drop(while: isBlank)
        let end = start.lastIndex { !isBlank($0) }.map { start.index(after: $0) }
        var key = String.UnicodeScalarView()
        var isInGap = false
        for scalar in String(start[..<(end ?? start.startIndex)]).lowercased().unicodeScalars {
            let isGap = scalar == "-" || isBlank(scalar)
            if !isGap { key.append(scalar) } else if !isInGap { key.append("_") }
            isInGap = isGap
        }
        return String(key)
    }

    private static func startsFormula(_ scalar: Unicode.Scalar?) -> Bool {
        scalar.map(formulaStarts.contains) ?? false
    }

    /// Le tableur exécute une cellule qui commence par `=` : l'apostrophe l'en empêche.
    private static func withApostrophe(_ value: String) -> String {
        startsFormula(value.unicodeScalars.first) ? "'" + value : value
    }

    /// La relecture la retire, sinon chaque aller-retour en ajouterait une.
    private static func withoutApostrophe(_ value: String) -> String {
        let scalars = value.unicodeScalars
        guard scalars.first == "'", startsFormula(scalars.dropFirst().first) else { return value }
        return String(scalars.dropFirst())
    }

    private static func quoted(_ value: String) -> String {
        let needsQuotes = value.unicodeScalars.contains {
            $0 == "\"" || $0 == "\n" || $0 == "\r" || $0 == separator
        }
        guard needsQuotes else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"", options: .literal) + "\""
    }
}
