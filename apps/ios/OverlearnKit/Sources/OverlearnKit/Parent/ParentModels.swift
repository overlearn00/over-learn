import Foundation

/**
 CE QUE LA BASE DIT, ET RIEN DE PLUS.

 Chaque type de ce fichier est la forme EXACTE d'un `jsonb` rendu par une
 fonction SQL, ou d'une ligne lue par PostgREST. Aucune propriété calculée qui
 déciderait quelque chose : `canAddChild` n'est pas `childrenCount < maxChildren`
 écrit en Swift, c'est le champ `can_add_child` que `account_state()` a rempli.
 La différence n'est pas théorique — la limite vit dans `app_settings`, un
 trigger la tient (OL002), et deux clients qui la recalculeraient finiraient par
 être deux limites.

 Les champs traduisibles arrivent en JSONB par langue (`{"fr": "…"}`) : ils sont
 décodés en dictionnaire et résolus par `localised(_:)`, avec le repli français
 obligatoire du produit. Jamais le code brut à l'écran si une étiquette existe.
 */

/// Un champ traduisible de la base : la langue demandée, puis le français.
public typealias LocalisedText = [String: String]

public func localised(_ text: LocalisedText?, _ locale: OverlearnLocale, fallback: String = "")
    -> String
{
    guard let text else { return fallback }
    if let exact = text[locale.rawValue], !exact.isEmpty { return exact }
    if let french = text[OverlearnLocale.default.rawValue], !french.isEmpty { return french }
    return fallback
}

/**
 `account_state()` — ce que l'interface doit savoir pour CHOISIR l'écran.

 C'est la seule lecture dont dépend l'aiguillage, et l'ordre de cet aiguillage
 est écrit une fois dans `ParentRoute` : le reproduire dans chaque vue serait le
 reproduire faux une fois.
 */
public struct AccountState: Decodable, Sendable, Equatable {
    public let displayName: String?
    public let locale: String?
    /// Le fuseau de la FAMILLE : série, exercice du jour et heures calmes s'y comptent.
    public internal(set) var timezone: String?
    public let isTestAccount: Bool
    public let needsConsent: Bool
    public let termsVersion: String?
    public let privacyVersion: String?
    public let needsPin: Bool
    public let childrenCount: Int
    public let maxChildren: Int
    public let canAddChild: Bool
    public let staffRole: String?
    /// Membre d'équipe connecté sans second facteur : l'écran l'emmène vers
    /// l'inscription ou la vérification, comme `/admin/securite` sur le site.
    public let staffNeedsMfa: Bool

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case locale
        case timezone
        case isTestAccount = "is_test_account"
        case needsConsent = "needs_consent"
        case termsVersion = "terms_version"
        case privacyVersion = "privacy_version"
        case needsPin = "needs_pin"
        case childrenCount = "children_count"
        case maxChildren = "max_children"
        case canAddChild = "can_add_child"
        case staffRole = "staff_role"
        case staffNeedsMfa = "staff_needs_mfa"
    }

    public init(
        displayName: String? = nil,
        locale: String? = "fr",
        timezone: String? = "Europe/Paris",
        isTestAccount: Bool = false,
        needsConsent: Bool = false,
        termsVersion: String? = nil,
        privacyVersion: String? = nil,
        needsPin: Bool = false,
        childrenCount: Int = 0,
        maxChildren: Int = 2,
        canAddChild: Bool = true,
        staffRole: String? = nil,
        staffNeedsMfa: Bool = false
    ) {
        self.displayName = displayName
        self.locale = locale
        self.timezone = timezone
        self.isTestAccount = isTestAccount
        self.needsConsent = needsConsent
        self.termsVersion = termsVersion
        self.privacyVersion = privacyVersion
        self.needsPin = needsPin
        self.childrenCount = childrenCount
        self.maxChildren = maxChildren
        self.canAddChild = canAddChild
        self.staffRole = staffRole
        self.staffNeedsMfa = staffNeedsMfa
    }

    /// Le rôle d'équipe, ou `nil` pour un parent. Un rôle que cette version de
    /// l'application ne connaît pas rend `nil` : il ferme, il n'ouvre pas.
    public var staff: StaffRole? { staffRole.flatMap(StaffRole.init(rawValue:)) }

    /// La langue du COMPTE, qui n'est pas forcément celle de l'affichage. Le
    /// mot de confirmation de la suppression se lit dans celle-ci (ADR 0055).
    public var accountLocale: OverlearnLocale { OverlearnLocale(tolerant: locale) }
}

/**
 Un profil enfant, tel que `children_for_device()` et `child_for_device(id)` le
 rendent.

 Ces deux fonctions portent le filtre `parent_id = auth.uid()` DANS LEUR CORPS,
 et c'est pour cela que l'application ne l'écrit pas : `children` avait une seconde
 politique de lecture, retirée depuis (ADR 0097), qui laissait un compte d'équipe
 lire tous les enfants du produit. Un compte à la fois famille et équipe — celui
 d'Ibrahima, celui d'Aïda — se voyait installer en mode enfant sur le profil
 d'un inconnu (audit de la PR 18, point 3, puis ADR 0055). Recopier le filtre
 ici serait la quatrième recopie, donc la quatrième occasion de l'oublier.

 L'AVATAR ARRIVE AVEC LE PROFIL, EN DEUX CHAMPS, et c'est tout le lot J
 (`20261209190000_children_for_device_avatar.sql`). Le dessin demande deux
 choses, pas une : le CHOIX de l'enfant (`{catégorie: clé de pièce}`) et la
 TABLE DES FORMES des pièces qu'il porte (`clé de pièce -> clé de forme`),
 restreinte au publié par la fonction elle-même. Les deux viennent dans la MÊME
 réponse : une carte ne fait donc aucun second appel, et c'était le critère du
 lot — relire `avatar_items` depuis l'écran serait refaire en Swift ce que la
 base a déjà joint.

 LES DEUX SONT OPTIONNELS, ET LEUR NULLITÉ VEUT DIRE DEUX CHOSES DIFFÉRENTES :

 - `avatar` à `nil` : l'enfant n'a rien composé. C'est le cas du premier
   lancement, et la carte dessine le visage par défaut, comme le site.
 - `avatarShapes` à `nil` alors que `avatar` existe : aucune pièce portée n'est
   publiée aujourd'hui. Aïda peut repasser une pièce en brouillon après qu'un
   enfant l'a choisie, et la migration `20261108090400_avatar_charte_v2.sql` l'a
   fait elle-même. Le choix est conservé en base — l'effacer serait décider à la
   place de l'enfant — mais plus rien ne se dessine : le dessinateur reçoit une
   table vide et retombe sur ses défauts, exactement comme le web.

 Aucun défaut n'est écrit ici (`[:]` à la place de `nil`, par exemple) : la
 différence entre « rien choisi » et « plus rien de publié » est une information
 de la base, et un modèle qui l'aplatirait l'aurait perdue pour tout le monde.
 */
public struct ChildProfile: Decodable, Sendable, Equatable, Identifiable {
    public let id: String
    public let firstName: String
    public let levelCode: String
    /// Étiquette traduisible du niveau, rendue telle quelle par la base : la
    /// langue d'affichage n'est pas celle du compte, donc c'est au client de
    /// choisir sa traduction.
    public let levelLabel: LocalisedText?
    /// Le choix de l'enfant, tel qu'il est stocké. `nil` quand il n'a rien
    /// composé — la base rend `null` et non `{}` pour que les deux champs se
    /// lisent de la même façon.
    public let avatar: AvatarChoice?
    /// Clé de pièce -> clé de forme, pour les pièces PORTÉES et PUBLIÉES
    /// seulement. `nil` quand il n'y a rien à dessiner.
    public let avatarShapes: [String: String]?

    enum CodingKeys: String, CodingKey {
        case id
        case firstName = "first_name"
        case levelCode = "level_code"
        case levelLabel = "level_label"
        case avatar
        case avatarShapes = "avatar_shapes"
    }

    public init(
        id: String, firstName: String, levelCode: String, levelLabel: LocalisedText? = nil,
        avatar: AvatarChoice? = nil, avatarShapes: [String: String]? = nil
    ) {
        self.id = id
        self.firstName = firstName
        self.levelCode = levelCode
        self.avatar = avatar
        self.avatarShapes = avatarShapes
        self.levelLabel = levelLabel
    }

    public func levelName(_ locale: OverlearnLocale) -> String {
        localised(levelLabel, locale, fallback: levelCode)
    }
}

/// Une ligne de `school_levels`, ouverte ou fermée.
public struct SchoolLevel: Decodable, Sendable, Equatable, Identifiable {
    public let code: String
    public let label: LocalisedText?
    public let isActive: Bool

    public var id: String { code }

    enum CodingKeys: String, CodingKey {
        case code
        case label
        case isActive = "is_active"
    }

    public init(code: String, label: LocalisedText? = nil, isActive: Bool = true) {
        self.code = code
        self.label = label
        self.isActive = isActive
    }

    public func name(_ locale: OverlearnLocale) -> String {
        localised(label, locale, fallback: code)
    }
}

/**
 LES NIVEAUX PROPOSÉS DANS UNE FICHE — port de `getLevelsForChild` (web).

 Fermer un niveau pendant qu'un enfant y est inscrit ne doit pas faire
 disparaître SON niveau de sa fiche : le champ désignerait alors un autre
 niveau que celui de la base, et « Enregistrer », après une simple correction de
 prénom, y déplacerait l'enfant sans que personne ne l'ait demandé.

 Un parent peut LIRE le niveau fermé d'un autre de ses enfants (politique
 `school_levels_read_own_child`) : ce n'est pas pour autant un choix pour
 celui-ci. Seul le niveau de CET enfant survit à sa fermeture.
 */
public struct LevelChoices: Sendable, Equatable {
    public let options: [SchoolLevel]
    /// Le niveau de l'enfant est fermé : l'écran l'explique
    /// (`children.level.closed.hint`).
    public let childLevelIsClosed: Bool

    /// `childLevelCode` à `nil` pour un profil à créer : les niveaux ouverts,
    /// et eux seuls.
    public init(levels: [SchoolLevel], childLevelCode: String?) {
        options = levels.filter { $0.isActive || $0.code == childLevelCode }
        childLevelIsClosed = levels.contains { $0.code == childLevelCode && !$0.isActive }
    }
}

/// Une ligne de `languages` active, pour le choix de la langue du compte.
public struct AppLanguage: Decodable, Sendable, Equatable, Identifiable {
    public let code: String
    public let label: LocalisedText?

    public var id: String { code }

    public init(code: String, label: LocalisedText? = nil) {
        self.code = code
        self.label = label
    }

    public func name(_ locale: OverlearnLocale) -> String {
        localised(label, locale, fallback: code)
    }
}

/// Un texte légal publié (`legal_documents`). Le TITRE vient du document, pas
/// de `ui_strings` : c'est un texte opposable, et son nom en fait partie.
public struct LegalDocument: Decodable, Sendable, Equatable {
    public let docType: String
    public let version: String
    public let title: LocalisedText?

    enum CodingKeys: String, CodingKey {
        case docType = "doc_type"
        case version
        case title
    }

    public init(docType: String, version: String, title: LocalisedText? = nil) {
        self.docType = docType
        self.version = version
        self.title = title
    }

    public func name(_ locale: OverlearnLocale) -> String {
        localised(title, locale)
    }
}

/**
 `parent_pin_state()` — de quoi expliquer un refus sans le deviner.

 `loginAgeSeconds` est l'âge de la connexion PAR MOT DE PASSE, mesuré par la
 base sur l'horloge réelle (ADR 0005 : ce n'est pas une donnée métier, et un
 compte de test ne doit pas pouvoir rajeunir sa connexion).

 LA BASE NE REND PAS DE `canReset` : c'est l'âge qu'elle rend, et la comparaison
 aux trois cents secondes se fait ici, comme sur le web. Elle ne décide rien —
 elle choisit seulement QUEL ÉCRAN montrer, celui qui remplace le code ou celui
 qui propose de se reconnecter. Le refus, lui, reste celui de la base : elle
 relit l'âge dans le jeton signé et lève OL004. Un client qui mentirait ici
 n'obtiendrait qu'un écran et un refus.
 */
public struct PinState: Decodable, Sendable, Equatable {
    public let hasPin: Bool
    public let failedCount: Int
    public let lockedUntil: Date?
    public let loginAgeSeconds: Int?

    enum CodingKeys: String, CodingKey {
        case hasPin = "has_pin"
        case failedCount = "failed_count"
        case lockedUntil = "locked_until"
        case loginAgeSeconds = "login_age_seconds"
    }

    public init(
        hasPin: Bool = true, failedCount: Int = 0, lockedUntil: Date? = nil,
        loginAgeSeconds: Int? = nil
    ) {
        self.hasPin = hasPin
        self.failedCount = failedCount
        self.lockedUntil = lockedUntil
        self.loginAgeSeconds = loginAgeSeconds
    }

    /**
     La connexion est-elle assez fraîche pour réinitialiser le code ?

     LES CINQ MINUTES NE SONT PAS UNE RÈGLE ÉCRITE ICI : `reset_parent_pin`
     appelle `require_fresh_login(300)` et lève OL004 si c'est trop vieux. Cette
     propriété ne sert qu'à CHOISIR L'ÉCRAN — proposer le formulaire, ou
     proposer de se reconnecter — exactement comme le fait la page web. Si la
     base change son délai, l'écran proposera parfois un formulaire que la base
     refuse, et le parent lira OL004 : un défaut de confort, jamais une règle
     contournée.
     */
    public var loginIsFresh: Bool {
        guard let loginAgeSeconds else { return false }
        return loginAgeSeconds <= 300
    }
}

/**
 `access_state()` — l'abonnement, en LECTURE SEULE sur iOS.

 Aucun prix, aucun bouton d'achat, aucun StoreKit : l'achat est la phase I8, et
 un abonnement vendu dans une application iOS ne passe pas par Stripe Checkout.
 Les champs de prix de `access_state` ne sont donc pas décodés — ce qui n'est
 pas lu ne peut pas être affiché par distraction.
 */
public struct AccessState: Decodable, Sendable, Equatable {
    public let hasAccess: Bool
    public let status: String
    public let currentPeriodEnd: Date?
    public let cancelAt: Date?
    public let trialEndsAt: Date?
    public let maxChildren: Int

    enum CodingKeys: String, CodingKey {
        case hasAccess = "has_access"
        case status
        case currentPeriodEnd = "current_period_end"
        case cancelAt = "cancel_at"
        case trialEndsAt = "trial_ends_at"
        case maxChildren = "max_children"
    }

    public init(
        hasAccess: Bool = false,
        status: String = "none",
        currentPeriodEnd: Date? = nil,
        cancelAt: Date? = nil,
        trialEndsAt: Date? = nil,
        maxChildren: Int = 2
    ) {
        self.hasAccess = hasAccess
        self.status = status
        self.currentPeriodEnd = currentPeriodEnd
        self.cancelAt = cancelAt
        self.trialEndsAt = trialEndsAt
        self.maxChildren = maxChildren
    }

    /// La clé `ui_strings` du statut. Les six valeurs sont celles de l'enum
    /// `subscription_status` de la base, et `none` quand il n'y a pas de ligne.
    public var statusKey: String { "billing.status.\(status)" }
}

/**
 LE PIÈGE LE PLUS GRAVE DU PORTAGE, RENDU IMPOSSIBLE À OUBLIER.

 `verify_parent_pin`, `set_parent_pin`, `delete_child` et `delete_account`
 rendent un STATUT et ne lèvent PAS d'exception sur un code faux. La raison est
 mécanique et a déjà coûté deux correctifs au projet : une exception annule la
 transaction, donc l'échec que `verify_parent_pin` vient de compter. Le compteur
 resterait à zéro, le verrou de quinze minutes ne tomberait jamais, et les
 10 000 codes seraient essayables.

 Conséquence pour Swift : un appel qui REUSSIT peut très bien signifier « code
 refusé ». Un code qui regarderait seulement « est-ce que l'appel a levé ? »
 ouvrirait l'espace parent sur un mauvais code. Ce type existe pour que la
 valeur de retour ne puisse pas être ignorée : les fonctions de `ParentGateway`
 rendent un `PinOutcome`, pas un `Void`.

 Les statuts de la base ne sont pas tous orthographiés pareil (`wrong` pour
 `verify_parent_pin`, `wrong_current_pin` pour `set_parent_pin`, `wrong_pin`
 pour les deux suppressions) : `init(status:)` les ramène tous aux trois cas
 réels, et TOUT CE QUI N'EST PAS RECONNU est traité comme un refus. Un statut
 inconnu qui passerait pour un succès est précisément la faute à ne pas
 commettre.
 */
public enum PinOutcome: Sendable, Equatable {
    case ok
    case wrong
    case locked

    public init(status: String?) {
        switch status {
        case "ok": self = .ok
        case "locked": self = .locked
        default: self = .wrong
        }
    }

    /**
     La clé `ui_strings` du message, ou `nil` quand c'est un succès.

     `locked` emploie `error.OL001` — la MÊME phrase que le refus levé quand le
     verrou était déjà actif. C'est voulu : c'est la même situation, vue une
     tentative plus tôt, et le web dit déjà exactement cela (recette du
     11 novembre 2026, n° 22). Aucun libellé neuf pour une chose déjà dite.
     */
    public var errorKey: String? {
        switch self {
        case .ok: return nil
        case .wrong: return "pin.gate.wrong"
        case .locked: return "error.OL001"
        }
    }
}
