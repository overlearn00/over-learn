import Foundation

/**
 LES MODÈLES DE LA PROGRESSION, DES BADGES ET DE L'AVATAR.

 CE FICHIER NE GAGNE AUCUN BADGE. `award_badges` le fait en base, sur un
 déclencheur après chaque tentative ; ici, un badge est une ligne lue, avec un
 drapeau `earned` que la base a posé. La différence n'est pas théorique : la
 règle d'un badge est une DONNÉE (`badges.rule`, qu'Aïda modifie depuis
 l'administration sans migration), et une app qui la relirait pour décider
 afficherait un badge que le compte n'a pas.

 Il ne compte rien non plus : `child_metrics` compte par question,
 `child_streak` compte les jours dans le fuseau de la famille, `child_to_review`
 nomme les questions qui ont résisté. Trois fonctions, trois réponses, aucune
 arithmétique de ce côté-ci.

 Et il ne vérifie aucun déblocage : `set_child_avatar` refuse une pièce non
 gagnée, inconnue ou rangée dans la mauvaise catégorie. `AvatarItem.isUnlocked`
 ci-dessous ne sert qu'à GRISER un bouton et à nommer le badge qui l'ouvre —
 c'est de l'affichage, et la base reste la barrière.
 */

// ---------------------------------------------------------------- les badges

/**
 UN BADGE, VU PAR UN ENFANT : son nom, sa condition, et s'il est gagné.

 La condition est écrite en clair (`description`), parce qu'un badge dont on
 ignore la règle n'est pas un objectif, c'est une surprise — et une surprise ne
 fait travailler personne. C'est le raisonnement de l'écran web, et il tient
 ici.

 `iconName` est une DONNÉE (`badges.icon_name`), choisie par Aïda : la liste
 n'est donc pas fermée, et un nom sans dessin embarqué retombe sur une médaille
 générique plutôt que de laisser un trou (ADR 0051).
 */
public struct ChildBadge: Sendable, Equatable, Identifiable {
    public let code: String
    public let label: String
    public let description: String
    public let iconName: String
    public let isEarned: Bool
    /// Quand il a été gagné, pour que les plus récents viennent en premier.
    /// `nil` pour un badge à gagner.
    public let awardedAt: Date?

    public var id: String { code }

    public init(
        code: String, label: String, description: String, iconName: String, isEarned: Bool,
        awardedAt: Date? = nil
    ) {
        self.code = code
        self.label = label
        self.description = description
        self.iconName = iconName
        self.isEarned = isEarned
        self.awardedAt = awardedAt
    }
}

/**
 UNE QUESTION À REVOIR — une invitation, pas un bulletin.

 `child_to_review` choisit : une question est à revoir si, dans la PREMIÈRE
 série où elle a été posée, elle n'a pas été trouvée du premier coup. Cette
 règle-là est en SQL et elle y reste ; l'écran n'en connaît même pas l'énoncé.

 Aucun score, aucun pourcentage, aucun rouge : la liste nomme des questions.
 */
public struct ReviewItem: Sendable, Equatable, Identifiable {
    public let exerciseId: String
    public let subjectCode: String
    public let prompt: String

    public var id: String { exerciseId }

    public init(exerciseId: String, subjectCode: String, prompt: String) {
        self.exerciseId = exerciseId
        self.subjectCode = subjectCode
        self.prompt = prompt
    }
}

/// La ligne que `child_to_review` rend, telle quelle.
struct ReviewRow: Decodable, Sendable {
    let exerciseId: String
    let subjectCode: String?
    let prompt: String?

    enum CodingKeys: String, CodingKey {
        case exerciseId = "exercise_id"
        case subjectCode = "subject_code"
        case prompt
    }

    /**
     LA CONSIGNE ARRIVE EN FRANÇAIS, et ce n'est pas un oubli à rattraper ici.

     `child_to_review` lit `content #>> '{fr,prompt}'`. Traduire demanderait de
     changer la fonction, pas l'écran — et le web affiche exactement la même
     chose. Un repli construit ici (« la version anglaise si elle existe »)
     ferait diverger les deux clients sur la même liste.
     */
    func item() -> ReviewItem? {
        guard let subjectCode, let prompt, !prompt.isEmpty else { return nil }
        return ReviewItem(exerciseId: exerciseId, subjectCode: subjectCode, prompt: prompt)
    }
}

/// Une ligne de `badges`, avant d'être croisée avec ce que l'enfant a gagné.
struct BadgeRow: Decodable, Sendable {
    let code: String
    let label: LocalisedText?
    let description: LocalisedText?
    let iconName: String

    enum CodingKeys: String, CodingKey {
        case code
        case label
        case description
        case iconName = "icon_name"
    }
}

/// Une ligne de `student_badges` : le badge gagné et sa date.
struct EarnedBadgeRow: Decodable, Sendable {
    let badgeCode: String
    let awardedAt: Date?

    enum CodingKeys: String, CodingKey {
        case badgeCode = "badge_code"
        case awardedAt = "awarded_at"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        badgeCode = try container.decode(String.self, forKey: .badgeCode)
        // `OverlearnTimestamp` et non le décodeur par défaut : Postgres rend un
        // `timestamptz` avec ou sans fraction de seconde selon la ligne, et une
        // seule des deux formes perdrait la date d'un badge sur deux — sans
        // erreur visible, puisque les gagnés seraient alors mal rangés. La
        // leçon vient de `AttemptSessionStart`, dans l'espace parent.
        let texte = try container.decodeIfPresent(String.self, forKey: .awardedAt)
        awardedAt = texte.flatMap(OverlearnTimestamp.date(from:))
    }
}

// --------------------------------------------------------------- l'avatar

/**
 LE CHOIX D'UN ENFANT : une clé de pièce par catégorie, ou rien.

 C'est la forme exacte de `children.avatar` (un `jsonb`), et c'est ce que
 `set_child_avatar` attend. Les cinq catégories sont celles de la contrainte de
 `avatar_items` : une sixième catégorie n'existerait pas en base.

 Teint et fond portent TOUJOURS une valeur côté écran — un avatar sans teint
 n'est pas un choix de style, c'est un trou —, mais ce défaut est posé par
 l'éditeur, pas ici : ce type dit ce que la base contient.
 */
public struct AvatarChoice: Codable, Sendable, Equatable {
    public var skin: String?
    public var hair: String?
    public var outfit: String?
    public var accessory: String?
    public var background: String?

    public init(
        skin: String? = nil, hair: String? = nil, outfit: String? = nil,
        accessory: String? = nil, background: String? = nil
    ) {
        self.skin = skin
        self.hair = hair
        self.outfit = outfit
        self.accessory = accessory
        self.background = background
    }

    /// La clé choisie dans une catégorie, pour lire et écrire sans `switch`
    /// recopié dans chaque écran.
    public subscript(category: AvatarCategory) -> String? {
        get {
            switch category {
            case .skin: return skin
            case .hair: return hair
            case .outfit: return outfit
            case .accessory: return accessory
            case .background: return background
            }
        }
        set {
            switch category {
            case .skin: skin = newValue
            case .hair: hair = newValue
            case .outfit: outfit = newValue
            case .accessory: accessory = newValue
            case .background: background = newValue
            }
        }
    }
}

/**
 LES CINQ CATÉGORIES, dans l'ordre où l'éditeur les présente.

 L'ordre est celui du web (`CATEGORIES` dans `/enfant/avatar`) : on choisit un
 teint avant une casquette. Les catégories elles-mêmes viennent de la
 contrainte `avatar_items_category_known` — ce n'est pas une liste d'écran, c'est
 le vocabulaire de la base.
 */
public enum AvatarCategory: String, Sendable, CaseIterable, Identifiable {
    case skin
    case hair
    case outfit
    case accessory
    case background

    public var id: String { rawValue }

    /// La clé `ui_strings` du nom de la catégorie.
    public var labelKey: String { "avatar.category.\(rawValue)" }

    /**
     LA CATÉGORIE PORTE-T-ELLE TOUJOURS UNE VALEUR ?

     Teint et fond, oui : sans eux il n'y a pas d'avatar. Les trois autres
     peuvent rester vides — ne pas porter de chapeau est une décision, et
     l'éditeur propose donc « Aucune ». Même règle que `ALWAYS_SET` sur le web.
     */
    public var isAlwaysSet: Bool { self == .skin || self == .background }
}

/**
 UNE PIÈCE DU CATALOGUE, telle qu'`avatar_items` la publie.

 `isUnlocked` est calculé À PARTIR DES BADGES GAGNÉS lus en base, et il ne sert
 qu'à l'affichage : une pièce verrouillée reste VISIBLE et désactivée, avec le
 badge qui l'ouvre (ADR 0051). La cacher ferait disparaître l'objectif ; la
 laisser cliquable mentirait, puisque `set_child_avatar` refuserait.
 */
public struct AvatarItem: Sendable, Equatable, Identifiable {
    /// La clé de la PIÈCE (`avatar_items.key`), celle qu'on enregistre dans
    /// `children.avatar`. Nommée `itemKey` et non `key` parce que dans cette
    /// application « key » désigne une clé de texte d'interface : la barrière
    /// « clés iOS » lit `key:` comme un texte à traduire, et elle a raison de
    /// le faire — c'est ce qui empêche un écran de partir muet.
    public let itemKey: String
    public let category: AvatarCategory
    public let label: String
    public let shapeKey: String
    /// Le code du badge qui l'ouvre, ou `nil` si la pièce est libre.
    public let unlockBadgeCode: String?
    public let isUnlocked: Bool
    /// Le NOM du badge qui l'ouvre, pour l'écrire à côté de la pièce. Vide pour
    /// une pièce libre.
    public let unlockBadgeLabel: String

    public var id: String { itemKey }

    public init(
        itemKey: String, category: AvatarCategory, label: String, shapeKey: String,
        unlockBadgeCode: String? = nil, isUnlocked: Bool = true, unlockBadgeLabel: String = ""
    ) {
        self.itemKey = itemKey
        self.category = category
        self.label = label
        self.shapeKey = shapeKey
        self.unlockBadgeCode = unlockBadgeCode
        self.isUnlocked = isUnlocked
        self.unlockBadgeLabel = unlockBadgeLabel
    }
}

/// Une ligne d'`avatar_items`, avant d'être croisée avec les badges gagnés.
struct AvatarItemRow: Decodable, Sendable {
    let key: String
    let category: String
    let label: LocalisedText?
    let shapeKey: String
    let unlockBadgeCode: String?

    enum CodingKeys: String, CodingKey {
        case key
        case category
        case label
        case shapeKey = "shape_key"
        case unlockBadgeCode = "unlock_badge_code"
    }
}

/**
 LE MESSAGE DE LA BULLE — choisi par la base, affiché par l'écran.

 `avatar_message_today` rend TOUJOURS une clé, le message neutre compris : le
 choix est entièrement en SQL, parce que « aujourd'hui » est le jour de la
 FAMILLE, pris dans son fuseau et sur l'heure applicative. Calculé ici, ce
 serait le jour de l'appareil — et « Bravo ! Tu viens de gagner un badge »
 resterait affiché le lendemain, le défaut que la fonction a corrigé.

 Les paramètres arrivent en texte et partent tels quels dans le traducteur : un
 message ICU peut nommer un badge, et c'est la base qui dit lequel.
 */
public struct AvatarMessage: Decodable, Sendable, Equatable {
    public let key: String
    public let params: [String: String]

    public init(key: String, params: [String: String] = [:]) {
        self.key = key
        self.params = params
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let lue = try container.decodeIfPresent(String.self, forKey: .key)
        // Repli sur le message neutre si la fonction n'a rien dit : une bulle
        // vide ne doit jamais apparaître, même en cas de panne.
        key = (lue?.isEmpty == false) ? lue! : AvatarMessage.neutralKey
        params = try container.decodeIfPresent([String: String].self, forKey: .params) ?? [:]
    }

    enum CodingKeys: String, CodingKey {
        case key
        case params
    }

    /// La clé du message neutre, celle que la base rend quand rien n'a été posé
    /// aujourd'hui.
    public static let neutralKey = "avatar.message.neutral"
    public static let neutral = AvatarMessage(key: AvatarMessage.neutralKey)
}

/**
 UNE LIGNE DE `student_badges` AVEC SON BADGE, pour la fin d'une série.

 La jointure rend le libellé et l'icône en une lecture : l'écran de fin n'a pas
 à relire le catalogue pour nommer trois badges. C'est la même sélection que le
 web (`badge_code, awarded_at, badges(label, icon_name)`).

 La description n'est pas demandée : la fin de série montre une pastille, pas
 une fiche. Une colonne qu'on n'affiche pas est une colonne qu'on ne transporte
 pas.
 */
struct EarnedWithBadgeRow: Decodable, Sendable {
    let badgeCode: String
    let awardedAt: Date?
    let badges: JoinedBadge?

    struct JoinedBadge: Decodable, Sendable {
        let label: LocalisedText?
        let iconName: String?

        enum CodingKeys: String, CodingKey {
            case label
            case iconName = "icon_name"
        }
    }

    enum CodingKeys: String, CodingKey {
        case badgeCode = "badge_code"
        case awardedAt = "awarded_at"
        case badges
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        badgeCode = try container.decode(String.self, forKey: .badgeCode)
        badges = try container.decodeIfPresent(JoinedBadge.self, forKey: .badges)
        // Même lecture d'horodatage que partout : Postgres rend la fraction de
        // seconde ou non, selon la colonne et la fonction.
        let texte = try container.decodeIfPresent(String.self, forKey: .awardedAt)
        awardedAt = texte.flatMap(OverlearnTimestamp.date(from:))
    }

    /// Le badge dans la langue d'affichage. Un libellé manquant laisse le CODE :
    /// une pastille vide ne dirait pas à l'enfant ce qu'il vient de gagner.
    func badge(_ locale: OverlearnLocale) -> ChildBadge {
        ChildBadge(
            code: badgeCode,
            label: localised(badges?.label, locale, fallback: badgeCode),
            description: "",
            iconName: badges?.iconName ?? "",
            isEarned: true,
            awardedAt: awardedAt)
    }
}
