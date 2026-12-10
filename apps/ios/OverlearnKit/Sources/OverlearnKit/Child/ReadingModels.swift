import Foundation

/**
 LES MODÈLES DE LA LECTURE : des ressources, des pages, et du confort.

 CE FICHIER NE CONCLUT RIEN. Le découpage en pages vient de `resource_pages`,
 l'avancement de `child_library`, les bornes du confort de
 `set_reading_preferences`. Ici, on décode et on affiche — pour la raison écrite
 dans l'ADR 0075 : une règle tirée en Swift ne vaudrait que pour un client sur
 trois.
 */

/// Les deux types de ressource de lecture. Un texte thématique et une leçon se
/// lisent dans le MÊME écran (décision produit, `CLAUDE.md`) : ce type ne sert
/// qu'à nommer et à filtrer, jamais à présenter autrement.
public enum ResourceType: String, Sendable, Codable, CaseIterable {
    case text
    case lesson

    /// La clé `ui_strings` de son nom affiché : `resource.type.text`,
    /// `resource.type.lesson`.
    public var labelKey: String { "resource.type.\(rawValue)" }
}

/**
 UNE ENTRÉE DE LA BIBLIOTHÈQUE, avec son avancement DÉJÀ JOINT.

 `child_library` rend la liste et l'avancement ensemble, et c'est elle qui
 décide de l'ordre. Deux lectures séparées obligeraient chaque client à
 fusionner et à trier à sa façon — c'est le raisonnement de
 `apps/web/app/enfant/lire/page.tsx`, et il tient pour iOS.

 `pagesRead`, `pagesTotal` et `completed` sont des CHIFFRES DE LA BASE : rien
 n'est recompté ici. Un compteur gardé sur l'appareil serait perdu au
 changement d'appareil, et surtout modifiable.
 */
public struct LibraryEntry: Sendable, Equatable, Identifiable {
    public let resourceId: String
    public let resourceType: ResourceType
    public let slug: String
    public let title: String
    public let summary: String
    public let subjectCode: String
    public let levelCode: String
    public let pagesTotal: Int
    public let pagesRead: Int
    public let lastPage: Int
    public let completed: Bool

    /// L'identité d'une entrée tient au TYPE autant qu'à l'identifiant : un
    /// texte et une leçon peuvent porter le même identifiant de ressource dans
    /// deux tables différentes.
    public var id: String { "\(resourceType.rawValue):\(resourceId)" }

    public init(
        resourceId: String,
        resourceType: ResourceType,
        slug: String,
        title: String,
        summary: String,
        subjectCode: String,
        levelCode: String,
        pagesTotal: Int,
        pagesRead: Int,
        lastPage: Int,
        completed: Bool
    ) {
        self.resourceId = resourceId
        self.resourceType = resourceType
        self.slug = slug
        self.title = title
        self.summary = summary
        self.subjectCode = subjectCode
        self.levelCode = levelCode
        self.pagesTotal = pagesTotal
        self.pagesRead = pagesRead
        self.lastPage = lastPage
        self.completed = completed
    }
}

/**
 UNE PAGE DE LECTURE.

 `kind` n'existe que pour les leçons (`notion`, `exemple`, `astuce`) : c'est
 l'étiquette de la section, nommée par `ui_strings` (`lesson.kind.*`). Un texte
 thématique rend `nil`, et l'écran n'affiche alors pas d'étiquette — il ne
 fabrique pas un nom de remplacement.
 */
public struct ResourcePage: Sendable, Equatable {
    public let heading: String?
    public let body: String
    public let kind: String?

    public init(heading: String?, body: String, kind: String?) {
        self.heading = heading
        self.body = body
        self.kind = kind
    }
}

/**
 LES TROIS POLICES DE LECTURE, et pourquoi elles sont trois.

 Aucune n'est présentée comme un remède : il n'existe pas de police qui soigne
 la dyslexie, les études ne le montrent pas. Ce qui aide, c'est de pouvoir
 essayer (ADR 0034). La liste est la MÊME que celle du web
 (`lib/reading.ts`), et c'est `set_reading_preferences` qui refuse une valeur
 hors liste : ici, elle sert à proposer des boutons.
 */
public enum ReadingFont: String, Sendable, Codable, CaseIterable {
    case lexend
    case atkinson
    case opendyslexic

    /// La clé `ui_strings` du nom affiché de la police.
    public var labelKey: String { "reading.font.\(rawValue)" }

    /// La famille de la charte qui porte cette police. Les trois sont
    /// AUTO-HÉBERGÉES et embarquées dans l'application (`FontRegistry`) :
    /// aucune n'est appelée sur un CDN, règle du projet.
    public var family: OverLearnFontFamily {
        switch self {
        case .lexend: return .lexend
        case .atkinson: return .atkinson
        case .opendyslexic: return .opendyslexic
        }
    }
}

/**
 LE CONFORT DE LECTURE : des PRÉFÉRENCES, pas une donnée sur l'enfant.

 Taille, interligne, espacement des lettres, vitesse de la voix, police. Rien
 de tout cela ne dit qui est l'enfant : la règle du projet — prénom et niveau
 scolaire, rien d'autre — n'est pas entamée, et lui éviter de refaire ses
 réglages à chaque texte est exactement ce que le produit doit faire
 (`apps/web/app/enfant/lire/actions.ts`).

 LES BORNES NE SONT PAS ICI. `set_reading_preferences` ramène un nombre hors
 bornes et refuse une police hors liste, pour les trois clients à la fois
 (déplacement S1, ADR 0059). Les valeurs ci-dessous sont une COPIE des défauts
 de la fonction SQL, pour afficher quelque chose avant la première écriture ;
 si elles doivent changer, elles changent d'abord en base.
 */
public struct ReadingPreferences: Sendable, Equatable {
    public let size: Double
    public let line: Double
    public let letter: Double
    public let rate: Double
    public let font: ReadingFont

    public init(
        size: Double = 1,
        line: Double = 1.8,
        letter: Double = 0,
        rate: Double = 1,
        font: ReadingFont = .lexend
    ) {
        self.size = size
        self.line = line
        self.letter = letter
        self.rate = rate
        self.font = font
    }

    /// Les réglages par défaut, tels que `set_reading_preferences` les pose.
    public static let fallback = ReadingPreferences()

    /// Les quatre crans de taille proposés, dans l'ordre. A− et A+ se déplacent
    /// dedans, comme sur le web (`READING_SIZES`).
    public static let sizes: [Double] = [1, 1.15, 1.35, 1.6]

    /// La police proposée par le bouton « Police dys » de la barre d'outils.
    public static let dysFont: ReadingFont = .opendyslexic

    public func with(
        size: Double? = nil,
        line: Double? = nil,
        letter: Double? = nil,
        rate: Double? = nil,
        font: ReadingFont? = nil
    ) -> ReadingPreferences {
        ReadingPreferences(
            size: size ?? self.size,
            line: line ?? self.line,
            letter: letter ?? self.letter,
            rate: rate ?? self.rate,
            font: font ?? self.font)
    }
}

/**
 LES CRANS PROPOSÉS PAR L'ÉCRAN, ET LEURS BORNES.

 CE NE SONT PAS LES BORNES QUI DÉCIDENT. `set_reading_preferences` ramène toute
 valeur hors bornes (migration `20261129120000`, ADR 0059), pour les trois
 clients à la fois. Ce qui est écrit ici sert à dessiner des boutons qui ne
 proposent pas l'impossible, et les valeurs sont celles de la fonction SQL et du
 réglage web (`components/reading-settings.tsx`) — à l'identique, sinon le même
 geste ne donnerait pas le même confort d'un écran à l'autre.

 CE QUI TIENT CETTE COPIE : la barrière `scripts/check-lecture-parite.mjs`, dans
 `pnpm guards`. Elle lit les `least(greatest(…))` de la migration la plus
 récente qui définit `set_reading_preferences` et les compare à ces constantes
 ET à celles du web — bornes, crans, défauts, et le pas d'un geste. Avant elle,
 rien ne tenait la copie : l'épreuve qui s'en réclamait comparait
 `ReadingComfort` à `ReadingComfort` (défaut D5 de `docs/ios/audit-i4.md`), donc
 une borne élargie en base laissait l'enfant d'iOS devant un « A+ » désactivé
 sans explication, et personne ne le voyait avant une capture.

 SI UNE VALEUR DOIT CHANGER, ELLE CHANGE D'ABORD EN BASE, par une migration ;
 les trois copies suivent dans la même PR, sinon la barrière refuse.
 */
public enum ReadingComfort {
    public static let size: ClosedRange<Double> = 1...1.6
    public static let line: ClosedRange<Double> = 1.4...2.6
    public static let letter: ClosedRange<Double> = 0...0.12
    public static let rate: ClosedRange<Double> = 0.5...1.4

    /// Le pas d'un geste, comme le `step` des curseurs du web.
    public static let lineStep = 0.2
    public static let letterStep = 0.02
    public static let rateStep = 0.1
}

// MARK: - Décodage

/**
 Un champ traduisible, dans la langue demandée.

 Repli sur le français, jamais sur la clé brute ni sur une chaîne vide
 décorée : `fr` est obligatoire en base (`CLAUDE.md`), donc ce repli trouve
 toujours quelque chose quand la ligne existe.
 */
private func pickTranslation(_ field: [String: String]?, _ locale: OverlearnLocale) -> String {
    field?[locale.rawValue] ?? field?[OverlearnLocale.default.rawValue] ?? ""
}

/// L'entrée telle que `child_library` la rend : les champs traduisibles sont
/// des objets par langue, et le repli français est celui du projet.
struct LibraryRow: Decodable, Sendable {
    let resourceId: String
    let resourceType: String
    let slug: String
    let title: [String: String]?
    let summary: [String: String]?
    let subjectCode: String
    let levelCode: String
    let pagesTotal: Int
    let pagesRead: Int
    let lastPage: Int
    let completed: Bool

    enum CodingKeys: String, CodingKey {
        case resourceId = "resource_id"
        case resourceType = "resource_type"
        case slug
        case title
        case summary
        case subjectCode = "subject_code"
        case levelCode = "level_code"
        case pagesTotal = "pages_total"
        case pagesRead = "pages_read"
        case lastPage = "last_page"
        case completed
    }

    /**
     L'entrée dans une langue, ou `nil` quand elle n'est pas montrable.

     Un type inconnu rend `nil` plutôt que d'ouvrir un écran vide : si la base
     gagne un troisième type de ressource, cette version de l'application ne
     prétend pas savoir le lire. Un titre vide la fait disparaître aussi — une
     ligne sans titre n'est pas ouvrable.
     */
    func localised(_ locale: OverlearnLocale) -> LibraryEntry? {
        guard let type = ResourceType(rawValue: resourceType) else { return nil }
        let shownTitle = applyTypography(pickTranslation(title, locale), locale)
        guard !shownTitle.isEmpty else { return nil }

        return LibraryEntry(
            resourceId: resourceId,
            resourceType: type,
            slug: slug,
            title: shownTitle,
            summary: applyTypography(pickTranslation(summary, locale), locale),
            subjectCode: subjectCode,
            levelCode: levelCode,
            pagesTotal: pagesTotal,
            pagesRead: pagesRead,
            lastPage: lastPage,
            completed: completed)
    }
}

/// Une page telle que `resource_pages` la rend.
struct ResourcePageRow: Decodable, Sendable {
    let heading: String?
    let body: String?
    let kind: String?

    /**
     La page prête à afficher, AVEC LA TYPOGRAPHIE FRANÇAISE.

     Elle est posée ici, sur la prose la plus lue du produit, exactement là où
     le web la pose (`lib/resources.ts`) : c'est sur une page de lecture qu'un
     guillemet fermant seul en début de ligne se voit le plus, et c'est là
     qu'un lecteur dys trébuche. La règle elle-même vit dans
     `I18n/Typography.swift`, partagée avec tout le reste de l'application.
     */
    func localised(_ locale: OverlearnLocale) -> ResourcePage {
        ResourcePage(
            heading: heading.map { applyTypography($0, locale) },
            body: applyTypography(body ?? "", locale),
            kind: kind)
    }
}

/**
 Les préférences enregistrées, lues avec PRUDENCE.

 Une valeur absente, d'un ancien format ou hors liste retombe sur le défaut
 plutôt que de casser la lecture : c'est le même repli que fait
 `readPreferences` sur le web, et il protège le RENDU, pas la donnée.

 LE THÈME N'EST PAS LU ICI. Il vit bien dans la même colonne, mais sur iOS le
 thème est un réglage de l'appareil (`ThemeStore`, I1) : le mélanger à cet
 écran ferait changer l'apparence de l'application au milieu d'une lecture. Il
 n'est donc ni lu ni réécrit par le lecteur, et `set_reading_preferences`
 laisse en place une clé qu'on ne lui transmet pas.
 */
struct ReadingPreferencesRow: Decodable, Sendable {
    let readingPreferences: Stored?

    struct Stored: Decodable, Sendable {
        let size: Double?
        let line: Double?
        let letter: Double?
        let rate: Double?
        let font: String?
    }

    enum CodingKeys: String, CodingKey {
        case readingPreferences = "reading_preferences"
    }

    var preferences: ReadingPreferences {
        let stored = readingPreferences
        return ReadingPreferences(
            size: stored?.size ?? ReadingPreferences.fallback.size,
            line: stored?.line ?? ReadingPreferences.fallback.line,
            letter: stored?.letter ?? ReadingPreferences.fallback.letter,
            rate: stored?.rate ?? ReadingPreferences.fallback.rate,
            font: stored?.font.flatMap(ReadingFont.init(rawValue:))
                ?? ReadingPreferences.fallback.font)
    }
}

/**
 UNE LIGNE DE `resume_reading`.

 La fonction rend moins de colonnes que `child_library` : ni résumé, ni
 niveau, ni drapeau « terminé ». Ce n'est pas un oubli de la base — elle ne
 rend QUE des lectures commencées et non finies, donc « terminé » y vaut faux
 par construction, et le résumé ne sert pas sur une carte qu'on reprend.

 L'entrée est convertie en `LibraryEntry` plutôt que de vivre dans un type à
 elle : le lecteur s'ouvre sur une entrée de bibliothèque, et deux types pour
 la même chose feraient deux chemins d'ouverture à tenir.
 */
struct ResumeRow: Decodable, Sendable {
    let resourceId: String
    let resourceType: String
    let slug: String
    let title: [String: String]?
    let subjectCode: String
    let pagesTotal: Int
    let lastPage: Int
    let pagesRead: Int

    enum CodingKeys: String, CodingKey {
        case resourceId = "resource_id"
        case resourceType = "resource_type"
        case slug
        case title
        case subjectCode = "subject_code"
        case pagesTotal = "pages_total"
        case lastPage = "last_page"
        case pagesRead = "pages_read"
    }

    /// L'entrée dans une langue, ou `nil` quand elle n'est pas montrable — même
    /// règle que `LibraryRow` : un type inconnu ou un titre vide disparaît au
    /// lieu d'ouvrir un écran que cette version ne sait pas lire.
    func localised(_ locale: OverlearnLocale, levelCode: String) -> LibraryEntry? {
        guard let type = ResourceType(rawValue: resourceType) else { return nil }
        let shownTitle = applyTypography(pickTranslation(title, locale), locale)
        guard !shownTitle.isEmpty else { return nil }

        return LibraryEntry(
            resourceId: resourceId,
            resourceType: type,
            slug: slug,
            title: shownTitle,
            summary: "",
            subjectCode: subjectCode,
            levelCode: levelCode,
            pagesTotal: pagesTotal,
            pagesRead: pagesRead,
            lastPage: lastPage,
            completed: false)
    }
}

// ============================================================= l'illustration

/**
 L'ILLUSTRATION D'UNE RESSOURCE : UN CHEMIN ET UNE DESCRIPTION.

 Pas une adresse. La base rend le chemin du fichier dans le stockage et son
 texte de remplacement (lot H, `resource_detail`), et c'est le client qui
 demande l'adresse signée, avec la session de celui qui regarde. Une adresse
 signée vit une heure : la garder plus longtemps que sa validité, ou l'écrire
 sur le disque, ferait d'une protection un faux-semblant.

 LA DESCRIPTION VOYAGE AVEC LE CHEMIN, et ce n'est pas un ornement : c'est ce
 qu'un enfant qui emploie VoiceOver entend à la place de l'image. Elle peut être
 vide — une fiche mal remplie, une langue manquante —, et dans ce cas l'écran
 MASQUE l'image au lecteur d'écran plutôt que de lui lire un nom de fichier.
 */
public struct ResourceIllustration: Sendable, Equatable {
    public let path: String
    public let alt: String

    public init(path: String, alt: String) {
        self.path = path
        self.alt = alt
    }

    /// Montrable à un lecteur d'écran seulement si quelqu'un a écrit ce qu'on y
    /// voit. Sinon l'image est décorative malgré elle, et se masque.
    public var isDescribed: Bool { !alt.isEmpty }
}

/**
 LA FICHE D'UNE RESSOURCE, PAGES COMPRISES : UN SEUL APPEL.

 `resource_detail` rend la fiche et les pages ensemble (lot H). L'écran de
 lecture n'a donc plus à demander les pages d'un côté et l'illustration de
 l'autre — et surtout, le filtre qui n'ouvre que les images dont la fiche est
 publiée est posé une fois, en base, pour les trois clients.
 */
public struct ResourceDetail: Sendable, Equatable {
    public let pages: [ResourcePage]
    /// `nil` est LE CAS NORMAL : pas d'illustration, ou une illustration dont la
    /// fiche n'est pas publiée. Ce n'est pas une erreur, et l'écran ne doit rien
    /// en dire.
    public let illustration: ResourceIllustration?

    public init(pages: [ResourcePage], illustration: ResourceIllustration?) {
        self.pages = pages
        self.illustration = illustration
    }
}

/// La fiche telle que `resource_detail` la rend.
struct ResourceDetailRow: Decodable, Sendable {
    let mediaPath: String?
    let mediaAlt: [String: String]?
    let pages: [ResourcePageRow]?

    enum CodingKeys: String, CodingKey {
        case mediaPath = "media_path"
        case mediaAlt = "media_alt"
        case pages
    }

    /**
     La fiche prête à afficher.

     UNE ILLUSTRATION SANS CHEMIN N'EXISTE PAS : c'est le chemin qui décide, et
     une description seule ne fabrique pas une image. L'inverse est permis — un
     chemin sans description donne une image que le lecteur d'écran ignorera.
     */
    func localised(_ locale: OverlearnLocale) -> ResourceDetail {
        let illustration = mediaPath.map {
            ResourceIllustration(path: $0, alt: pickTranslation(mediaAlt, locale))
        }
        return ResourceDetail(
            pages: (pages ?? []).map { $0.localised(locale) },
            illustration: illustration)
    }
}
