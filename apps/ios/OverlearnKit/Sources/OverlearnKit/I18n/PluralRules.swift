import Foundation

/**
 LES RÈGLES DE PLURIEL DU CLDR, pour les deux langues servies.

 `Intl.PluralRules` existe en JavaScript ; `Foundation` n'expose pas
 d'équivalent public (son choix de catégorie est enfoui dans le format
 `.stringsdict`). Les deux règles sont donc écrites ici, telles que le CLDR les
 publie, et le fichier de vecteurs partagé
 (`packages/i18n/test-vectors/icu.json`) prouve qu'elles répondent comme
 `Intl` — c'est tout l'intérêt d'un fichier lu par les deux suites (ADR 0053).

 Le jour où l'arabe arrive, il apporte trois catégories de plus : elles
 s'ajoutent ici ET dans le fichier de vecteurs, et les deux suites échouent
 ensemble jusqu'à ce que les deux implémentations la gèrent.
 */
public enum PluralCategory: String, Sendable, CaseIterable {
    case zero, one, two, few, many, other
}

/// Les « opérandes » du CLDR dont nos deux règles ont besoin :
/// `i` (partie entière, en valeur absolue), `v` (nombre de décimales écrites)
/// et `e` (exposant d'une notation compacte — toujours 0 chez nous).
struct PluralOperands {
    let i: UInt64
    let v: Int

    init(_ value: Double) {
        let absolute = abs(value)
        // Les décimales sont lues sur l'écriture du nombre, comme le fait le
        // CLDR : « 1,0 » a une décimale, « 1 » n'en a aucune.
        let text = PluralOperands.plainString(absolute)
        if let dot = text.firstIndex(of: ".") {
            i = UInt64(text[text.startIndex..<dot]) ?? 0
            v = text.distance(from: text.index(after: dot), to: text.endIndex)
        } else {
            i = UInt64(text) ?? UInt64(absolute.rounded(.down))
            v = 0
        }
    }

    /// Sans notation scientifique : `1e+06` n'est pas une écriture décimale, et
    /// 1 000 000 doit être lu comme tel (c'est la catégorie `many` du français).
    private static func plainString(_ value: Double) -> String {
        if value == value.rounded(), abs(value) < 9e18 {
            return String(UInt64(value))
        }
        return String(format: "%.10f", value)
            .replacingOccurrences(of: "0+$", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\.$", with: "", options: .regularExpression)
    }
}

public enum PluralRules {
    /// La catégorie d'un nombre dans une langue.
    public static func select(_ value: Double, _ locale: OverlearnLocale) -> PluralCategory {
        let o = PluralOperands(value)
        switch locale {
        case .fr:
            // CLDR, français :
            //   one  : i = 0,1
            //   many : e = 0 et i ≠ 0 et i % 1000000 = 0 et v = 0
            //   other: le reste
            if o.i == 0 || o.i == 1 { return .one }
            if o.i != 0, o.i % 1_000_000 == 0, o.v == 0 { return .many }
            return .other
        case .en:
            // CLDR, anglais : one : i = 1 et v = 0. Donc 0 est au PLURIEL.
            return (o.i == 1 && o.v == 0) ? .one : .other
        }
    }
}
