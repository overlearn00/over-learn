import Foundation
import Observation

/// La recherche dans les textes de l'interface, une langue à la fois.
@Observable
@MainActor
public final class InterfaceTextsStore: StaffScreen {
    /// Ce qui est demandé à la base : la langue, et la recherche envoyée.
    public struct Request: Sendable, Equatable {
        public var language = EditLanguage.fr
        public var search = ""
    }

    public var request = Request()
    public internal(set) var state = ScreenState()
    public private(set) var items: [InterfaceText] = []
    public private(set) var missing: [String] = []

    private let gateway: any StaffGateway

    public init(gateway: any StaffGateway) { self.gateway = gateway }

    public var query: AdminListQuery { InterfaceTexts.search(request.search, request.language) }

    public func load() async { await read() }

    func reread() async throws {
        let (gateway, asked, query) = (self.gateway, request, self.query)
        async let missing = gateway.missingTexts(asked.language)
        let items: [InterfaceText] = try await gateway.list(query)
        let absent = try await missing
        // La demande a changé pendant la lecture : une autre réponse arrive.
        guard asked == request else { throw CancellationError() }
        self.items = items
        self.missing = absent
    }
}

/// UN TEXTE DE L'INTERFACE, corrigé dans une langue avec le français sous les yeux.
@Observable
@MainActor
public final class InterfaceTextEditor: StaffScreen {
    public static let field = "value"

    public let key: String
    public internal(set) var state = ScreenState()
    public var language: EditLanguage {
        didSet { if language != oldValue { state = ScreenState() } }
    }
    private var french: InterfaceText?
    public private(set) var revisions: [InterfaceTextRevision] = []
    /// Le texte enregistré, par langue. Absent : cette langue n'est pas écrite.
    private var saved: [EditLanguage: InterfaceText] = [:]
    private var forms: [EditLanguage: StaffForm] = [:]

    private let gateway: any StaffGateway
    private let staff: StaffStore

    public init(key: String, language: EditLanguage, staff: StaffStore) {
        self.key = key
        self.language = language
        self.staff = staff
        self.gateway = staff.gateway
        for language in EditLanguage.allCases {
            forms[language] = staff.draft(InterfaceTexts.table, id: key, language)
        }
    }

    public var form: StaffForm {
        get { forms[language] ?? StaffForm() }
        set {
            forms[language] = newValue
            staff.keep(newValue, InterfaceTexts.table, id: key, language)
        }
    }

    public var languageIsMissing: Bool { saved[language] == nil }
    /// Le français à garder sous les yeux quand on traduit. `nil` quand c'est lui
    /// qu'on corrige : il est déjà dans le champ.
    public var reference: InterfaceText? { language.isRequired ? nil : french }
    /// Où ce texte apparaît.
    public var context: String? {
        let context = saved[language]?.context ?? french?.context
        return context?.isEmpty == false ? context : nil
    }

    public func load() async { await read() }

    func reread() async throws {
        let (gateway, key, asked) = (self.gateway, self.key, language)
        async let french = gateway.interfaceText(key, .fr)
        async let revisions: [InterfaceTextRevision] = gateway.list(
            InterfaceTexts.revisions(key, asked))
        let text = try await gateway.interfaceText(key, asked)
        let others = try await (french, revisions)
        guard asked == language else { throw CancellationError() }
        saved[asked] = text
        (self.french, self.revisions) = others
        if forms[asked]?.isDirty != true {
            forms[asked] = StaffForm([Self.field: text?.value ?? ""])
        }
    }

    func refused(_ refusal: ContentRefusal) {
        form.refuse(refusal.messageKey, fields: refusal.fields)
    }

    public func save() async {
        await work {
            form.clearMessage()
            let value = form.trimmed(Self.field)
            guard !value.isEmpty else {
                throw ContentRefusal("admin.error.frRequired", [Self.field: "common.required"])
            }
            // Accolades, pluriel et rôle : la base vérifie, l'écran montre sa réponse.
            try await gateway.saveInterfaceText(key, language, value)
            form.accept()
            state.say("admin.saved")
        }
    }
}

/// CE QUE LIT UN VISITEUR, rassemblé par page.
@Observable
@MainActor
public final class SiteStore: StaffScreen {
    public internal(set) var state = ScreenState()
    public var language = EditLanguage.fr
    public private(set) var texts: [InterfaceText] = []
    /// `nil` : la base n'a pas répondu, et ce n'est pas zéro.
    public private(set) var publishedQuestions: Int?
    public private(set) var images: [AdminMedia] = []
    /// L'image en place, ou une chaîne vide.
    public private(set) var hero = ""
    /// Celle qu'on vient de choisir, pas encore enregistrée.
    public var chosenHero: String?

    private let gateway: any StaffGateway

    public init(gateway: any StaffGateway) { self.gateway = gateway }

    public func load() async { await read() }

    func reread() async throws {
        let (gateway, asked) = (self.gateway, language)
        async let questions = try? await gateway.count(.faqItem, status: .published)
        async let images = gateway.siteImages()
        async let hero = gateway.heroImage()
        let texts: [InterfaceText] = try await gateway.everyRow(InterfaceTexts.every(asked))
        let others = try await (questions, images, hero)
        guard asked == language else { throw CancellationError() }
        self.texts = texts
        (publishedQuestions, self.images, self.hero) = others
        if chosenHero == self.hero { chosenHero = nil }
    }

    public func saveHero() async {
        guard let chosenHero else { return }
        await work {
            // Les images sont relues : celle-ci a pu être dépubliée entre-temps.
            if let key = SiteHero.refusalKey(chosenHero, among: try await gateway.siteImages()) {
                throw OverlearnRequestFailure(errorKey: key)
            }
            try await gateway.chooseHeroImage(chosenHero)
            state.say("admin.saved")
        }
    }
}
