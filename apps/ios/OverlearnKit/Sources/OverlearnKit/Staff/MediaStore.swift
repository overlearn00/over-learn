import Foundation
import Observation

/// Les lectures des images (lot A4). La liste est celle du bandeau (`siteImages`).
extension StaffGateway {
    /// Une image, ou le refus OL034 : supprimée depuis que la liste s'est affichée.
    func image(id: String) async throws -> AdminMedia {
        guard let image = try await images("id", id).first else {
            throw OverlearnRequestFailure(errorKey: "error.OL034")
        }
        return image
    }

    /// Cette fiche existe-t-elle ? Le chemin porte un suffixe tiré au hasard.
    func hasImage(at path: String) async throws -> Bool {
        try await !images("path", path).isEmpty
    }

    private func images(_ column: String, _ value: String) async throws -> [AdminMedia] {
        var query = MediaForm.query
        query.filters = [column: value]
        query.limit = 1
        return try await list(query)
    }
}

/// La description d'une image, en français comme sur le site.
public enum MediaForm {
    /// `media_list` du site : les plus récentes d'abord.
    public static let query = AdminListQuery(
        table: ContentEntity.media.table, columns: "id,path,alt,status", order: "created_at")
    public static let field = "alt"

    static func edit(_ image: AdminMedia?) -> StaffForm {
        StaffForm([field: LocalisedEdit.read(image?.alt, .fr)])
    }

    /// Obligatoire dès l'envoi : sans elle, l'image n'existe pas pour un enfant qui
    /// utilise un lecteur d'écran.
    static func description(_ form: StaffForm) throws -> String {
        let text = form.trimmed(field)
        guard !text.isEmpty else {
            throw ContentRefusal("admin.media.altRequired", [field: "common.required"])
        }
        return text
    }
}

/// LES IMAGES (lot A4) : la liste, et l'envoi — port de `app/admin/medias`.
@Observable
@MainActor
public final class MediaStore: StaffScreen {
    public internal(set) var state = ScreenState()
    public private(set) var images: [AdminMedia] = []
    public private(set) var workflow = WorkflowSettings()
    /// Pourquoi la base refuserait de publier.
    public private(set) var blockers: [String: String] = [:]
    /// Change à chaque relecture : une vignette illisible se redemande.
    public private(set) var reads = 0
    /// L'image choisie, DÉJÀ nettoyée : c'est ce fichier-là qui partira.
    public private(set) var chosen: OutgoingImage?
    /// Sa vignette, tirée du fichier nettoyé.
    public private(set) var preview: Picture?
    /// La description de l'image à envoyer.
    public var form: StaffForm {
        didSet { staff.keep(form, ContentEntity.media.table, id: nil) }
    }

    private let gateway: any StaffGateway
    private let staff: StaffStore

    public init(staff: StaffStore) {
        self.staff = staff
        self.gateway = staff.gateway
        self.form = staff.draft(ContentEntity.media.table, id: nil) ?? MediaForm.edit(nil)
    }

    public func load() async { await read() }

    func reread() async throws {
        let gateway = self.gateway
        async let workflow = gateway.workflowSettings()
        let images = try await gateway.siteImages()
        let blockers = try await gateway.publishBlockers(.media, images.map(\.id))
        self.workflow = try await workflow
        await staff.thumbnails.renew()
        (self.images, self.blockers) = (images, blockers)
        reads += 1
    }

    func refused(_ refusal: ContentRefusal) {
        form.refuse(refusal.messageKey, fields: refusal.fields)
    }

    public func announce(_ key: String) { state.say(key) }

    public func setStatus(_ status: ContentStatus, of image: AdminMedia) async {
        await work {
            try await gateway.setStatus(status, of: .media, id: image.id)
            state.say("admin.statusChanged")
        }
    }

    // ------------------------------------------------------------------ l'envoi

    /**
     Lit et nettoie tout de suite : une image illisible se dit au moment du choix, et
     l'aperçu montre exactement ce qui partira.

     `name` : `nil` pour une photo de la photothèque. `side` : celui de l'aperçu, en pixels.
     */
    public func choose(
        name: String?, previewSide side: Int, bytes: @escaping @Sendable () async throws -> Data?
    ) async {
        guard !state.isWorking else { return }
        state.isWorking = true
        defer { state.isWorking = false }
        (chosen, preview) = (nil, nil)
        form.clearMessage()
        if let original = try? await bytes(),
            let image = await Self.clean(original, name, previewSide: side)
        {
            (chosen, preview) = image
            (state.noticeKey, state.failure) = (nil, nil)
        } else {
            state.fail(OverlearnRequestFailure(errorKey: "admin.media.unreadable"))
        }
    }

    /// Hors du fil principal : décoder et réécrire une photo prend un moment.
    private nonisolated static func clean(
        _ bytes: Data, _ name: String?, previewSide side: Int
    ) async -> (OutgoingImage, Picture?)? {
        ImageCleaner.clean(bytes, name: name).map {
            ($0, ImageCleaner.thumbnail($0.bytes, side: side))
        }
    }

    public func send(authorId: String) async {
        await work {
            form.clearMessage()
            guard let chosen else { throw ContentRefusal("admin.media.noFile") }
            try await deposit(chosen, MediaForm.description(form), authorId)
            (self.chosen, preview) = (nil, nil)
            form = MediaForm.edit(nil)
            state.say("admin.media.uploaded")
        }
    }

    /**
     LE FICHIER, PUIS LA FICHE, en brouillon. Sans fiche, le fichier est retiré : il serait
     invisible ici et impossible à supprimer.

     Un réseau qui coupe peut perdre la RÉPONSE d'une fiche bien créée. On regarde donc
     avant de retirer ; et si l'on ne peut pas regarder, on ne retire rien, sinon la fiche
     montrerait une image disparue.
     */
    private func deposit(
        _ image: OutgoingImage, _ description: String, _ authorId: String
    ) async throws {
        let path = image.path()
        try await staff.storage.upload(image.bytes, as: image.format, to: path)
        do {
            _ = try await gateway.insert(
                table: ContentEntity.media.table,
                values: image.record(path: path, description: description, authorId: authorId),
                column: "id")
        } catch {
            let exists = try? await gateway.hasImage(at: path)
            if exists == true { return }
            if exists == false { await staff.storage.remove(path) }
            throw error
        }
    }
}

/// UNE IMAGE : corriger sa description, ou la supprimer.
@Observable
@MainActor
public final class MediaEditor: StaffScreen {
    public internal(set) var state = ScreenState()
    public private(set) var image: AdminMedia?
    public private(set) var blocker: String?
    public var form: StaffForm {
        didSet { staff.keep(form, ContentEntity.media.table, id: id) }
    }

    private let id: String
    private let gateway: any StaffGateway
    private let staff: StaffStore

    public init(id: String, staff: StaffStore) {
        self.id = id
        self.staff = staff
        self.gateway = staff.gateway
        self.form = staff.draft(ContentEntity.media.table, id: id) ?? MediaForm.edit(nil)
    }

    public func load() async { await read() }

    func reread() async throws {
        let image = try await gateway.image(id: id)
        blocker = try await gateway.publishBlocker(.media, id: id)
        self.image = image
        if !form.isDirty { form = MediaForm.edit(image) }
    }

    func refused(_ refusal: ContentRefusal) {
        form.refuse(refusal.messageKey, fields: refusal.fields)
    }

    public func save() async {
        await work {
            form.clearMessage()
            let description = try MediaForm.description(form)
            // Relue juste avant d'écrire : c'est d'elle que viennent les autres langues.
            let alt = LocalisedEdit.write(try await gateway.image(id: id).alt, .fr, description)
            try await gateway.update(
                table: ContentEntity.media.table,
                values: [MediaForm.field: localisedJSON(alt)], column: "id", equals: id)
            form.accept()
            state.say("admin.saved")
        }
    }

    /// Seul un administrateur supprime, comme sur le site. Un éditeur n'a pas de bouton.
    public static func canDelete(_ role: StaffRole) -> Bool { role == .admin }

    /**
     Vrai quand l'image n'existe plus : l'écran revient à la liste.

     LA FICHE, PUIS LE FICHIER : l'inverse laisserait une fiche qui montre une image
     disparue, au milieu d'un texte publié.
     */
    public func delete() async -> Bool {
        guard !state.isWorking else { return false }
        state.isWorking = true
        defer { state.isWorking = false }
        do {
            let path = try await gateway.image(id: id).path
            try await gateway.remove(
                table: ContentEntity.media.table, column: "id", equals: id)
            await staff.storage.remove(path)
            staff.forgetDrafts(ContentEntity.media.table, id: id)
            return true
        } catch {
            state.fail(error)
            return false
        }
    }
}
