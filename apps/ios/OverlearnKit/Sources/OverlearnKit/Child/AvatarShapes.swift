import Foundation

/**
 LE VOCABULAIRE DES FORMES D'AVATAR — lu, jamais inventé.

 `avatar_items.shape_key` est une DONNÉE en base (ADR 0020) : Aïda publie une
 pièce sans migration et sans déploiement. Ce fichier ne décide donc pas quelles
 pièces existent ; il dit ce que l'application SAIT DESSINER, et comment lire
 une clé.

 Pourquoi ce découpage vit en Swift et non dans l'écran : une clé est un petit
 langage (`hair-long-t2` = une forme et une nuance), et un langage se teste. Le
 dessin, lui, est dans `Overlearn/Child/AvatarArt.swift` — la géométrie est de
 la présentation, le découpage de la clé est de la lecture.

 UNE CLÉ INCONNUE NE DESSINE RIEN, et ne casse rien : une pièce mal saisie
 laisse un trou, exactement comme sur le web. C'est pour ça que tout rend un
 optionnel plutôt que de lever.

 LA DETTE EST NOMMÉE : la géométrie existe en deux langages (trois avec
 Android), et l'ADR 0051 décide qu'elle devienne une donnée partagée
 (`packages/avatar/shapes.json`). Tant que ce fichier n'existe pas, la barrière
 `avatar-vocabulaire` (`scripts/check-avatar-shapes.mjs`) compare le vocabulaire
 d'ici à celui de `apps/web/components/avatar.tsx` et échoue sur un écart : une
 coiffure ajoutée d'un seul côté ne peut pas passer en silence.
 */

/// Les cinq formes de coiffure de la charte. L'ordre est celui du web.
public enum AvatarHairForm: String, Sendable, CaseIterable {
    case court
    case long
    case boucle
    case tresses
    case foulard
}

/// Les cinq palettes vestimentaires de la charte, trois couleurs chacune.
public enum AvatarOutfitStyle: String, Sendable, CaseIterable {
    case streetwear
    case gothique
    case classique
    case boheme
    case sportif
}

/// Les accessoires dessinés. `acc-medaille` est celui que le badge des sept
/// jours ouvre : une pièce dont la forme n'existerait pas s'afficherait comme
/// une absence, et l'enfant croirait avoir gagné le vide.
public enum AvatarAccessory: String, Sendable, CaseIterable {
    case lunettes
    case casquette
    case etoile
    case medaille
}

/// Les deux fonds.
public enum AvatarBackground: String, Sendable, CaseIterable {
    case uni
    case cercles
}

/// Une coiffure : sa forme, et sa nuance de 1 à 4. `hair-long` vaut
/// `hair-long-t1`, comme sur le web.
public struct AvatarHair: Sendable, Equatable {
    public let form: AvatarHairForm
    public let shade: Int

    public init(form: AvatarHairForm, shade: Int) {
        self.form = form
        self.shade = shade
    }
}

/**
 LA LECTURE D'UNE CLÉ DE FORME.

 Quatre familles, quatre expressions, et les mêmes bornes que le web :

 - `skin-1` … `skin-8` — huit nuances, numérotées et jamais nommées par une
   référence ethnique (décision de la charte). Hors bornes, rien : une clé
   `skin-12` ne doit pas se voir comme une tête transparente.
 - `hair-<forme>` ou `hair-<forme>-t<1..4>`.
 - `outfit-<style>`, style parmi les cinq palettes.
 - `acc-<nom>` et `bg-<nom>`, listes fermées.
 */
public enum AvatarShape {
    /// Le numéro de teint d'une clé, ou `nil`. Bornes 1-8.
    public static func skinShade(_ key: String?) -> Int? {
        guard let key, key.hasPrefix("skin-") else { return nil }
        guard let shade = Int(key.dropFirst("skin-".count)), (1...8).contains(shade) else {
            return nil
        }
        return shade
    }

    /// La coiffure d'une clé, ou `nil`.
    public static func hair(_ key: String?) -> AvatarHair? {
        guard let key, key.hasPrefix("hair-") else { return nil }
        let reste = String(key.dropFirst("hair-".count))
        let morceaux = reste.split(separator: "-", omittingEmptySubsequences: false)
        guard let premier = morceaux.first, let form = AvatarHairForm(rawValue: String(premier))
        else { return nil }

        switch morceaux.count {
        case 1:
            // Sans nuance : la première, comme sur le web.
            return AvatarHair(form: form, shade: 1)
        case 2:
            let suffixe = morceaux[1]
            guard suffixe.hasPrefix("t"), let shade = Int(suffixe.dropFirst()),
                (1...4).contains(shade)
            else { return nil }
            return AvatarHair(form: form, shade: shade)
        default:
            return nil
        }
    }

    /// Le style de tenue d'une clé, ou `nil`.
    public static func outfit(_ key: String?) -> AvatarOutfitStyle? {
        guard let key, key.hasPrefix("outfit-") else { return nil }
        return AvatarOutfitStyle(rawValue: String(key.dropFirst("outfit-".count)))
    }

    /// L'accessoire d'une clé, ou `nil`.
    public static func accessory(_ key: String?) -> AvatarAccessory? {
        guard let key, key.hasPrefix("acc-") else { return nil }
        return AvatarAccessory(rawValue: String(key.dropFirst("acc-".count)))
    }

    /// Le fond d'une clé, ou `nil`.
    public static func background(_ key: String?) -> AvatarBackground? {
        guard let key, key.hasPrefix("bg-") else { return nil }
        return AvatarBackground(rawValue: String(key.dropFirst("bg-".count)))
    }

    /**
     TOUTES LES CLÉS QUE CETTE VERSION SAIT DESSINER.

     Elle sert à la barrière de vocabulaire et aux tests. Ce n'est PAS la liste
     des pièces publiées — celle-là vit en base, et elle peut être plus courte
     (une pièce non publiée) comme plus longue (une pièce dont la forme n'est pas
     encore dessinée, qui laissera un trou et que la barrière signale).
     */
    public static var knownKeys: [String] {
        var keys = (1...8).map { "skin-\($0)" }
        for form in AvatarHairForm.allCases {
            keys.append("hair-\(form.rawValue)")
            keys.append(contentsOf: (1...4).map { "hair-\(form.rawValue)-t\($0)" })
        }
        keys.append(contentsOf: AvatarOutfitStyle.allCases.map { "outfit-\($0.rawValue)" })
        keys.append(contentsOf: AvatarAccessory.allCases.map { "acc-\($0.rawValue)" })
        keys.append(contentsOf: AvatarBackground.allCases.map { "bg-\($0.rawValue)" })
        return keys
    }

    /// Cette clé est-elle dessinée ? Pour griser une pièce que l'application ne
    /// saurait pas montrer — et pour que les tests le disent avant la recette.
    public static func isDrawn(_ key: String) -> Bool {
        skinShade(key) != nil || hair(key) != nil || outfit(key) != nil
            || accessory(key) != nil || background(key) != nil
    }
}
