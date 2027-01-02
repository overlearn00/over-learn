#if DEBUG
    import Foundation
    import OverlearnKit
    // SwiftUI pour les couleurs des tokens, UIKit pour dessiner l'illustration
    // du montage : les deux ne servent qu'à cela, et qu'en DEBUG.
    import SwiftUI
    import UIKit

    /**
     LE MONTAGE DE LA SUITE DE PARCOURS — DEBUG SEULEMENT (ADR 0061).

     POURQUOI IL EXISTE. XCUITest lance l'application pour de vrai, et
     l'application parle à Supabase. Or aucune suite ne peut dépendre d'un projet
     Supabase joignable : un test qui échoue parce qu'un réseau est coupé apprend
     à ignorer les échecs, et I1 l'a déjà écrit noir sur blanc. Conséquence, en
     I1 : les parcours s'arrêtaient à l'écran de connexion.

     Ce qui n'allait plus en I2, parce que les deux écrans les plus coûteux à
     rater sont précisément derrière la connexion : la PORTE DU CODE PARENTAL et
     la CONFIRMATION DE SUPPRESSION. Les laisser sans parcours aurait voulu dire
     les vérifier à la main, à chaque PR, pour toujours.

     CE QU'IL N'EST PAS. Ce n'est pas une base de remplacement, et il ne décide
     d'aucune règle : il REJOUE les réponses que la base donnerait, y compris ses
     statuts (`ok`, `wrong`, `locked`). Le code « juste » est une constante de ce
     fichier, pas une règle du produit — et il n'existe que dans une compilation
     DEBUG.

     POURQUOI LA PORTE RESTE FERMÉE EN RELEASE. `#if DEBUG` enveloppe le fichier
     entier, et `SWIFT_ACTIVE_COMPILATION_CONDITIONS` est vide en Release
     (`project.yml` le pose explicitement, pour ne pas dépendre d'un défaut de
     XcodeGen). Il n'y a donc, dans le binaire signé, ni ce code, ni le drapeau
     qui l'allume. C'est le même raisonnement, et la même garantie, que le
     remplacement d'environnement de `OverlearnConfig`.

     CE QUI VÉRIFIE QUE LE DRAPEAU N'EST PAS ÉCOUTÉ TOUT SEUL : les quatre
     XCUITests de I1 et `testSansLeDrapeauAucuneFausseBaseNeMonte` lancent
     l'application SANS l'argument, et trouvent l'écran de connexion — donc le
     vrai câblage. Un montage qui s'allumerait de lui-même les ferait échouer.
     */
    enum TestBackend {
        /// Le drapeau, posé par un argument de lancement (`-OLFakeBackend 1`).
        static var isRequested: Bool {
            UserDefaults.standard.bool(forKey: "OLFakeBackend")
        }

        /// Le code que la fausse base accepte. Quatre chiffres, comme la vraie.
        static let correctPin = "1234"

        /// Un compte qui n'a RIEN fait : ni consentement, ni code, ni profil.
        ///
        /// Posé par `-OLFakeOnboarding 1`, il sert aux captures d'écran de la
        /// mise en route, qu'aucun autre chemin n'atteint : une fois le
        /// consentement donné, `account_state()` ne renvoie plus jamais le
        /// parent sur cet écran, et c'est le comportement voulu.
        static var startsEmpty: Bool {
            UserDefaults.standard.bool(forKey: "OLFakeOnboarding")
        }

        /**
         UN APPAREIL SANS RÉSEAU — et pourquoi il faut ce drapeau (lot I9).

         LE SIMULATEUR NE SAIT PAS COUPER SON RÉSEAU. Il n'a pas de mode avion :
         il emprunte la pile réseau du Mac, et la couper couperait la machine de
         développement — y compris la session qui conduit la capture. Le
         Conditionneur de lien d'Apple agit lui aussi sur tout le Mac et demande
         le mot de passe. Il n'y a donc PAS de capture « vraiment hors ligne »
         possible ici, et le dire est plus utile que de l'arranger.

         Posé par `-OLFakeOffline 1`, ce drapeau fait lever à la fausse
         passerelle l'erreur EXACTE qu'`URLSession` lève dans ce cas, passée à
         l'initialiseur que la vraie passerelle emploie
         (`OverlearnRequestFailure(postgrest:)`). Tout ce qui suit est du code de
         production : la reconnaissance de la panne, la clé demandée, le repli,
         le message, le bouton. Ce qui est imité, c'est le transport — et
         seulement lui.

         La DISTINCTION elle-même (panne contre refus) n'est pas prouvée par la
         capture mais par `OfflineDistinctionTests`, qui construit de vraies
         `URLError` et une vraie `PostgrestError` décodée.
         */
        static var isOffline: Bool {
            UserDefaults.standard.bool(forKey: "OLFakeOffline")
        }

        /// L'erreur de transport, construite comme la vraie.
        static var offlineFailure: OverlearnRequestFailure {
            OverlearnRequestFailure(postgrest: URLError(.notConnectedToInternet))
        }

        /**
         UNE HORLOGE ACCÉLÉRÉE, pour que la suite puisse VOIR la fenêtre de
         trente minutes se refermer.

         Posée par `-OLClockFactor 120` : le temps virtuel avance cent vingt
         fois plus vite, donc les trente minutes passent en quinze secondes de
         montre. Sans elle, le seul test possible du retour au premier plan
         serait un test qui ne peut pas échouer.

         CE QU'ELLE NE FAIT PAS, et c'est le point : elle ne raccourcit AUCUNE
         durée et ne touche à aucun garde. `DeviceFlagKind.lifetime` vaut
         toujours trente minutes, et les quatre contrôles de `DeviceFlags`
         s'exécutent tels quels — on accélère la montre, on ne desserre pas le
         verrou. Un interrupteur qui raccourcirait la fenêtre serait une porte
         dérobée dans le type qui garde la porte.

         Les trois repères restent COHÉRENTS entre eux, comme sur un vrai
         appareil : l'heure murale et le compteur avancent du même pas, donc
         `heure − compteur` ne bouge pas, donc l'instant de démarrage est
         constant et aucun faux redémarrage n'est détecté.

         Sans l'argument, l'horloge réelle — donc la suite ordinaire ne change
         pas de comportement.
         */
        static var clock: DeviceClock {
            let factor = UserDefaults.standard.double(forKey: "OLClockFactor")
            guard factor > 1 else { return DeviceClock() }

            let departMural = Date()
            let departCompteur = systemContinuousSeconds()
            let demarrage = departMural.addingTimeInterval(-departCompteur)
            let ecoule: @Sendable () -> TimeInterval = {
                Date().timeIntervalSince(departMural) * factor
            }
            return DeviceClock(
                now: { departMural.addingTimeInterval(ecoule()) },
                continuous: { departCompteur + ecoule() },
                bootInstant: { demarrage }
            )
        }

        /// Un appareil sans compte (`-OLFakeSignedOut 1`) : la connexion et ce
        /// qu'elle ouvre.
        static var startsSignedOut: Bool {
            UserDefaults.standard.bool(forKey: "OLFakeSignedOut")
        }

        /// Des inscriptions ouvertes côté réglage (`-OLFakeSignUpOpen 1`). Le
        /// serveur d'authentification, lui, refuse toujours : c'est le cas à
        /// éprouver, et c'est l'état du vrai projet.
        static var signUpLooksOpen: Bool {
            UserDefaults.standard.bool(forKey: "OLFakeSignUpOpen")
        }

        /**
         UN COMPTE D'ÉQUIPE (`-OLFakeStaff admin`), et le nombre de clés qu'il a
         déjà inscrites (`-OLFakeStaffKeys 1`). Sans le premier, un parent.
         */
        static var staffRole: StaffRole? {
            UserDefaults.standard.string(forKey: "OLFakeStaff").flatMap(StaffRole.init(rawValue:))
        }

        /// Les outils de simulation fermés, comme en production
        /// (`-OLFakeSimulationClosed 1`).
        static var isSimulationOpen: Bool {
            !UserDefaults.standard.bool(forKey: "OLFakeSimulationClosed")
        }

        static var staffKeys: Int { UserDefaults.standard.integer(forKey: "OLFakeStaffKeys") }

        /// Le code que la fausse porte accepte. Aucune vraie clé ne le produit.
        static let correctSecondFactor = "123456"

        static let staff = FakeStaffGateway()
        static let siteCalls = FakeSiteCalls()
        static let media = FakeMediaStorage()
        static let site = FakePublicGateway()
        static let auth = FakeAuthGateway()
        static let parent = FakeParentGateway()
        /// L'entraînement, rejoué : trois questions, un plafond de deux essais,
        /// et les mêmes retours que `record_attempt`.
        static let child = FakeChildGateway()
        /// Les textes : aucun réseau, donc le repli embarqué prend la main —
        /// exactement ce qui se passe au premier lancement d'un parent.
        static let strings = EmptyUIStringsGateway()

        /// Ce que la personne aurait choisi. Les sélecteurs appartiennent au système :
        /// une suite ne les pilote pas, et leur contenu change d'un simulateur à l'autre.
        enum ChosenFile { case image, data }

        /// `nil` hors du montage : le vrai sélecteur s'ouvre.
        static func chosenFile(_ kind: ChosenFile) -> URL? {
            guard isRequested else { return nil }
            let folder = FileManager.default.temporaryDirectory
            let url = folder.appendingPathComponent(kind == .image ? "Étal.png" : BulkKind.text.templateName)
            let csv = """
                slug;title_fr
                les-abeilles;Les abeilles
                au-marche;Au marché
                sans-titre;
                """
            try? (kind == .image ? picture() : Data(csv.utf8)).write(to: url)
            return url
        }

        /// Un dessin, dans les couleurs de la charte.
        static func picture() -> Data {
            let side = OverLearnComponent.childMeasure
            return UIGraphicsImageRenderer(size: CGSize(width: side, height: side / 2)).pngData {
                context in
                UIColor(OverLearnTheme.Light.surfaceBrandSubtle).setFill()
                context.fill(CGRect(x: 0, y: 0, width: side, height: side / 2))
                UIColor(OverLearnTheme.Light.surfaceAccentSubtle).setFill()
                context.cgContext.fillEllipse(
                    in: CGRect(x: side / 4, y: side / 8, width: side / 2, height: side / 4))
            }
        }
    }

    /// Le stockage des images, rejoué. Un chemin qui contient « absente » n'a pas de
    /// fichier, comme après une suppression à la main.
    struct FakeMediaStorage: MediaStorage {
        func addresses(of paths: [String]) async throws -> [String: URL] {
            if TestBackend.isOffline { throw TestBackend.offlineFailure }
            return paths.filter { !$0.contains("absente") }.reduce(into: [:]) { result, path in
                result[path] = URL(string: "https://stockage.exemple.test/\(path)")
            }
        }

        func read(_ address: URL) async throws -> Data { TestBackend.picture() }

        func upload(_ bytes: Data, as format: ImageFormat, to path: String) async throws {
            if TestBackend.isOffline { throw TestBackend.offlineFailure }
        }

        func remove(_ path: String) async {}
    }

    /// Le site, rejoué : ses réponses, et rien de ce qu'il a reçu.
    struct FakeSiteCalls: SiteGateway {
        func post(_ endpoint: SiteEndpoint, _ body: [String: StaffJSON]) async -> SiteReply {
            if TestBackend.isOffline { return .refused("error.generic") }
            switch endpoint {
            case .invitation:
                TestBackend.staff.join(email: text(body["email"]), role: text(body["role"]))
                return .done("admin.team.invited")
            case .testFamily:
                TestBackend.staff.addTestFamily(named: text(body["display_name"]))
                return .done("admin.simulation.created")
            case .plan:
                return .done("admin.plans.stripe.synced")
            case .planStates:
                return .data(
                    .object([
                        "stripe": .bool(true),
                        "plans": .object([
                            "mensuel": .text("synced"), "annuel": .text("unsynced"),
                        ]),
                    ]))
            }
        }

        private func text(_ value: StaffJSON?) -> String {
            guard case .text(let text) = value else { return "" }
            return text
        }
    }

    /// Une porte d'authentification déjà ouverte : la suite n'a pas à taper un
    /// mot de passe que personne ne vérifierait.
    final class FakeAuthGateway: AuthGateway, @unchecked Sendable {
        private let lock = NSLock()
        private var user: OverlearnUser? =
            TestBackend.startsSignedOut
            ? nil
            : OverlearnUser(
                id: "00000000-0000-0000-0000-000000000001", email: "parent@exemple.test")

        // `withLock` et non `lock()` / `unlock()` : les deux sont interdits
        // dans un contexte asynchrone depuis Swift 6, et pour une bonne raison
        // — une tâche suspendue en tenant un verrou le tient sur un fil qu'elle
        // ne possède plus.
        func restore() async -> OverlearnUser? {
            lock.withLock { user }
        }

        func signIn(email: String, password: String) async throws -> OverlearnUser {
            let signedIn = OverlearnUser(id: "00000000-0000-0000-0000-000000000001", email: email)
            lock.withLock { user = signedIn }
            return signedIn
        }

        func signOut() async throws {
            lock.withLock { user = nil }
        }

        func accessToken() async -> String? { "jeton-de-test" }

        func currentUserId() async -> String? { await restore()?.id }

        func changePassword(_ newPassword: String) async throws {}

        /// Le refus exact de GoTrue quand `disable_signup` est vrai.
        func signUp(email: String, password: String) async throws -> OverlearnUser? {
            throw OverlearnAuthFailure(code: "signup_disabled")
        }

        func requestPasswordReset(email: String) async throws {
            if TestBackend.isOffline { throw URLError(.notConnectedToInternet) }
        }

        // ------------------------------------------------------ second facteur
        //
        // Les réponses de GoTrue, rejouées : une clé non confirmée ne compte
        // pas, le bon code ouvre `aal2`, et retirer la clé présentée referme.

        private var keys: [SecondFactor] = (0..<TestBackend.staffKeys).map {
            SecondFactor(id: "cle-\($0 + 1)", isVerified: true)
        }
        private var presentedKey: String?
        private var enrolments = 0

        func secondFactors() async throws -> [SecondFactor] {
            if TestBackend.isOffline { throw URLError(.notConnectedToInternet) }
            return lock.withLock { keys }
        }

        func sessionHasSecondFactor() async -> Bool { lock.withLock { presentedKey != nil } }

        func enrollSecondFactor(name: String) async throws -> PendingSecondFactor {
            lock.withLock {
                enrolments += 1
                let id = "nouvelle-cle-\(enrolments)"
                keys.append(SecondFactor(id: id, isVerified: false))
                return PendingSecondFactor(id: id, secret: "CLE FICTIVE DU MONTAGE")
            }
        }

        func verifySecondFactor(id: String, code: String) async throws {
            guard code == TestBackend.correctSecondFactor else {
                throw OverlearnAuthFailure(code: "mfa_verification_failed")
            }
            lock.withLock {
                keys = keys.map {
                    $0.id == id ? SecondFactor(id: id, isVerified: true) : $0
                }
                presentedKey = id
            }
        }

        func removeSecondFactor(id: String) async throws {
            lock.withLock {
                keys.removeAll { $0.id == id }
                if presentedKey == id { presentedKey = nil }
            }
        }
    }

    /**
     L'ADMINISTRATION, REJOUÉE : les octets que PostgREST rendrait.

     Des contenus inventés, en mémoire. Une écriture se relit, comme en base, et
     aucune règle n'est vérifiée ici : c'est le travail de la base, et pgTAP
     l'éprouve.
     */
    final class FakeStaffGateway: StaffGateway, @unchecked Sendable {
        private typealias Row = [String: Any]
        private let lock = NSLock()
        private var tables: [String: [Row]]

        init() {
            let data = Data(FakeStaffGateway.content.utf8)
            tables = (try? JSONSerialization.jsonObject(with: data)) as? [String: [Row]] ?? [:]
        }

        func rows(_ query: AdminListQuery) async throws -> Data {
            if TestBackend.isOffline { throw TestBackend.offlineFailure }
            var rows = lock.withLock { tables[query.table] ?? [] }.filter { row in
                Self.matches(row, query.search) && query.filters.allSatisfy { column, value in
                    // Un booléen de PostgREST s'écrit `true` dans l'adresse.
                    guard let stored = row[column] else { return true }
                    if let flag = stored as? Bool { return "\(flag)" == value }
                    return "\(stored)" == value
                }
            }
            // La seconde colonne de tri est toujours croissante.
            rows.sort { one, other in
                let first = Self.compare(one[query.order], other[query.order])
                if first != .orderedSame {
                    return (first == .orderedAscending) == query.ascending
                }
                guard let then = query.then else { return false }
                return Self.compare(one[then], other[then]) == .orderedAscending
            }
            let page = rows.dropFirst(query.offset).prefix(query.limit)
            return try JSONSerialization.data(withJSONObject: Array(page))
        }

        /// `ilike`, sur l'une des colonnes.
        private static func matches(_ row: Row, _ search: AdminListQuery.Search?) -> Bool {
            guard let search else { return true }
            return search.columns.contains {
                (row[$0] as? String)?.localizedCaseInsensitiveContains(search.text) == true
            }
        }

        private static func compare(_ one: Any?, _ other: Any?) -> ComparisonResult {
            if let one = one as? String, let other = other as? String {
                return one.compare(other)
            }
            if let one = one as? NSNumber, let other = other as? NSNumber {
                return one.compare(other)
            }
            return .orderedSame
        }

        func call(_ function: String, _ parameters: [String: StaffJSON]) async throws -> Data {
            let given = try Self.plain(parameters)
            func text(_ name: String) -> String { given[name] as? String ?? "" }
            let result: Any?
            switch function {
            case "content_coverage", "staff_list", "children_count_by_level",
                "ui_strings_missing", "test_families":
                return try JSONSerialization.data(
                    withJSONObject: lock.withLock { tables[function] ?? [] })
            case "find_family":
                let family: Row? = lock.withLock { tables[function]?.first }
                if text("p_email") == "parent@exemple.test" {
                    result = family
                } else {
                    result = nil
                }
            case "simulation_state":
                result =
                    ["enabled": TestBackend.isSimulationOpen, "email_domains": "exemple.test, essai.test"]
                    as Row
            case "test_child_view":
                let view: Row? = lock.withLock { tables[function]?.first }
                result = view
            case "set_test_time_offset":
                let seconds = given["p_offset_seconds"] as? Int ?? 0
                change("test_families", "parent_id", text("p_parent_id")) {
                    $0["offset_seconds"] = seconds
                    $0["simulated_now"] = ISO8601DateFormatter().string(
                        from: Self.today.addingTimeInterval(Double(seconds)))
                }
                result = nil
            case "reset_test_family":
                result = nil
            case "delete_demo_content":
                result = ["exercises": 24, "texts": 3, "lessons": 2, "badges": 1] as Row
            case "publish_legal_document":
                change("legal_documents", "id", text("p_id")) {
                    $0["published_at"] = "2026-12-08T10:00:00+00:00"
                }
                result = nil
            case "revoke_staff_role":
                let id = text("p_user_id")
                lock.withLock {
                    tables["staff_list"]?.removeAll { $0["user_id"] as? String == id }
                    if id == Self.me { left = true }
                }
                result = nil
            case "staff_exercise_answer":
                result = find("exercises", text("p_exercise_id"))?["correct_choice_id"]
            case "exercise_is_untouched":
                result = find("exercises", text("p_exercise_id"))?["status"] as? String == "draft"
            case "content_publish_check":
                result =
                    switch text("p_entity") {
                    case "text": "l'image d'illustration est encore en brouillon"
                    case "badge" where text("p_id") == "or": "il manque la condition"
                    default: nil
                    }
            case "move_faq_item":
                move("faq_items", text("p_id"), up: text("p_direction") == "up")
                result = nil
            case "content_delete_check":
                let row = find(Self.table(text("p_entity")), text("p_id"))
                result = row?["status"] as? String == "draft" ? nil : "il a déjà été publié"
            case "delete_content":
                let id = text("p_id")
                lock.withLock {
                    tables[Self.table(text("p_entity"))]?.removeAll { $0["id"] as? String == id }
                }
                result = nil
            case "content_import_columns":
                result = Self.columns[text("p_kind")]
            case "staff_exercise_answers":
                result = ["ex-1": 2, "ex-2": 1]
            case "validate_content_import":
                // La dernière ligne est refusée, les autres passent.
                let total = (given["p_rows"] as? [Row])?.count ?? 0
                let isUpdate = given["p_update_existing"] as? Bool == true
                result =
                    [
                        "total": total, "valid": max(0, total - 1), "rejected": min(1, total),
                        "published_updates": isUpdate ? 1 : 0,
                        "rows": [
                            ["line": total + 1, "ok": false, "errors": ["le titre est vide"]]
                        ],
                    ] as Row
            case "import_content":
                let total = (given["p_rows"] as? [Row])?.count ?? 0
                let updated = given["p_update_existing"] as? Bool == true ? 1 : 0
                result =
                    [
                        "imported": total - 1, "created": total - 1 - updated,
                        "updated": updated,
                        "rejected": [
                            ["line": total + 1, "ok": false, "errors": ["le titre est vide"]]
                        ],
                    ] as Row
            case "paginate_body":
                result = text("p_body").components(separatedBy: "\n\n")
            default:
                result = nil
            }
            return try JSONSerialization.data(
                withJSONObject: result ?? NSNull(), options: .fragmentsAllowed)
        }

        func count(_ entity: ContentEntity, status: ContentStatus) async throws -> Int {
            if TestBackend.isOffline { throw TestBackend.offlineFailure }
            return status == .published ? 12 : 3
        }

        func update(
            table: String, values: [String: StaffJSON], column: String, equals id: String
        ) async throws {
            let written = try Self.plain(values)
            lock.withLock {
                tables[table] = tables[table]?.map { row in
                    row[column] as? String == id ? row.merging(written) { $1 } : row
                }
            }
        }

        func upsert(
            table: String, values: [String: StaffJSON], keys: [String], column: String
        ) async throws {
            let written = try Self.plain(values)
            lock.withLock {
                var rows = tables[table] ?? []
                let same = rows.firstIndex { row in
                    keys.allSatisfy { row[$0] as? String == written[$0] as? String }
                }
                if let same {
                    rows[same].merge(written) { $1 }
                } else {
                    rows.append(written)
                }
                tables[table] = rows
            }
        }

        func remove(table: String, column: String, equals id: String) async throws {
            lock.withLock { tables[table]?.removeAll { $0[column] as? String == id } }
        }

        private static let columns = [
            "text": ["slug", "subject_code", "level_code", "theme_slug", "title_fr", "body_fr"],
            "exercise": [
                "code", "type", "subject_code", "level_code", "text_slug", "prompt_fr",
                "choice_1", "choice_2", "choice_3", "choice_4", "correct", "explanation_fr",
            ],
            "lesson": [
                "slug", "subject_code", "level_code", "title_fr", "summary_fr",
                "section_heading_fr", "section_body_fr", "section_kind",
            ],
        ]

        private static let me = "00000000-0000-0000-0000-000000000001"
        /// Le 8 décembre 2026 à dix heures, la date réelle de ce montage.
        private static let today = Date(timeIntervalSince1970: 1_796_724_000)
        private var left = false

        /// La personne a retiré son propre rôle.
        var hasLeft: Bool { lock.withLock { left } }

        func join(email: String, role: String) {
            lock.withLock {
                tables["staff_list", default: []].append([
                    "user_id": "membre-neuf", "email": email, "role": role,
                    "since": "2026-12-08T10:00:00+00:00",
                ])
            }
        }

        func addTestFamily(named name: String) {
            lock.withLock {
                tables["test_families", default: []].append([
                    "parent_id": "famille-neuve", "display_name": name, "offset_seconds": 0,
                    "simulated_now": "2026-12-08T10:00:00+00:00",
                    "real_now": "2026-12-08T10:00:00+00:00", "children": [Row](),
                ])
            }
        }

        private func change(
            _ table: String, _ column: String, _ id: String, _ write: (inout Row) -> Void
        ) {
            lock.withLock {
                guard var rows = tables[table],
                    let place = rows.firstIndex(where: { $0[column] as? String == id })
                else { return }
                write(&rows[place])
                tables[table] = rows
            }
        }

        /// L'échange de rang de `move_faq_item` ; au bout de la liste, rien ne bouge.
        private func move(_ table: String, _ id: String, up isUp: Bool) {
            lock.withLock {
                var rows = tables[table] ?? []
                rows.sort { Self.compare($0["sort_order"], $1["sort_order"]) == .orderedAscending }
                guard let from = rows.firstIndex(where: { $0["id"] as? String == id }) else {
                    return
                }
                let to = from + (isUp ? -1 : 1)
                guard rows.indices.contains(to) else { return }
                let rank = rows[from]["sort_order"]
                rows[from]["sort_order"] = rows[to]["sort_order"]
                rows[to]["sort_order"] = rank
                tables[table] = rows
            }
        }

        func insert(
            table: String, values: [String: StaffJSON], column: String
        ) async throws -> String {
            let id = "neuf-\(table)"
            // Les défauts de la table.
            let defaults: Row = [
                "id": id, "status": "draft", "updated_at": "2026-12-06T10:00:00+00:00",
                "created_at": "2026-12-06T10:00:00+00:00", "publish_at": NSNull(),
                "media_id": NSNull(),
            ]
            let row = defaults.merging(try Self.plain(values)) { $1 }
            lock.withLock { tables[table, default: []].insert(row, at: 0) }
            return row[column] as? String ?? id
        }

        private func find(_ table: String, _ id: String) -> Row? {
            lock.withLock { tables[table]?.first { $0["id"] as? String == id } }
        }

        private static func table(_ entity: String) -> String {
            ContentEntity(rawValue: entity)?.table ?? entity
        }

        private static func plain(_ values: [String: StaffJSON]) throws -> Row {
            let data = try JSONEncoder().encode(values)
            var row = try JSONSerialization.jsonObject(with: data) as? Row ?? [:]
            // Postgres rend un instant, pas l'heure locale qu'on lui a écrite.
            if let typed = row["publish_at"] as? String {
                let parts = typed.split(separator: " ").map(String.init)
                let date = PublishAt.date(
                    from: "\(parts[0])T\(parts[1].prefix(5))", timeZone: parts[2])
                row["publish_at"] = date.map { ISO8601DateFormatter().string(from: $0) }
            }
            return row
        }

        private static let content = """
            {
             "admin_audit_log":[
              {"id":"journal-1","actor_id":"00000000-0000-0000-0000-000000000001",
               "action":"status_changed","entity_type":"exercise","entity_id":"ex-1",
               "details":{"title":"Les homophones"},"occurred_at":"2026-12-05T09:30:00+00:00"},
              {"id":"journal-2","actor_id":null,"action":"content_imported",
               "entity_type":"text","entity_id":"lot-1","details":null,
               "occurred_at":"2026-12-04T08:00:00+00:00"},
              {"id":"journal-3","actor_id":"00000000-0000-0000-0000-000000000002",
               "action":"action_a_venir","entity_type":"text","entity_id":"txt-1",
               "details":{"from":"draft","to":"published"},
               "occurred_at":"2026-12-03T17:45:00+00:00"}],
             "content_coverage":[
              {"subject_code":"francais","subject_label":{"fr":"Français"},
               "level_code":"cm1","level_label":{"fr":"CM1"},"published_exercises":12,
               "published_resources":3,"draft_exercises":2,"draft_resources":0},
              {"subject_code":"francais","subject_label":{"fr":"Français"},
               "level_code":"cm2","level_label":{"fr":"CM2"},"published_exercises":0,
               "published_resources":0,"draft_exercises":1,"draft_resources":0}],
             "staff_list":[
              {"user_id":"00000000-0000-0000-0000-000000000001",
               "email":"equipe@exemple.test","role":"admin","since":null},
              {"user_id":"00000000-0000-0000-0000-000000000002",
               "email":"aida@exemple.test","role":"admin",
               "since":"2026-11-03T09:00:00+00:00"},
              {"user_id":"00000000-0000-0000-0000-000000000003",
               "email":"assistance@exemple.test","role":"support",
               "since":"2026-12-01T09:00:00+00:00"}],
             "find_family":[
              {"display_name":"Famille Martin","is_test_account":true,
               "created_at":"2026-10-02T09:00:00+00:00","consent_is_current":true,
               "subscription_status":"active",
               "children":[{"first_name":"Lina","level_code":"cm1"},
                {"first_name":"Noé","level_code":"cm2"}]}],
             "test_families":[
              {"parent_id":"famille-1","display_name":"Famille d'essai",
               "offset_seconds":604800,"simulated_now":"2026-12-15T10:00:00+00:00",
               "real_now":"2026-12-08T10:00:00+00:00",
               "children":[{"child_id":"enfant-1","first_name":"Lina","level_code":"cm1"}]}],
             "test_child_view":[
              {"first_name":"Lina","simulated_now":"2026-12-15T10:00:00+00:00",
               "avatar":{"skin":"teint-3","accessory":"lunettes"},
               "answered":42,"correct":35,"distinct_days":6,
               "badges":[{"code":"trois-jours","awarded_at":"2026-12-12T16:30:00+00:00"}]}],
             "plans":[
              {"id":"formule-1","code":"mensuel","name":{"fr":"Mensuel","en":"Monthly"},
               "features":{"fr":["Tous les exercices","Deux enfants"]},"amount_cents":990,
               "currency":"EUR","billing_interval":"month","trial_days":7,"is_active":true,
               "is_demo":false,"sort_order":10,"stripe_lookup_key":"mensuel_v1",
               "stripe_price_id":"prix-fictif-1"},
              {"id":"formule-2","code":"annuel","name":{"fr":"Annuel"},"features":{},
               "amount_cents":8900,"currency":"EUR","billing_interval":"year","trial_days":0,
               "is_active":false,"is_demo":true,"sort_order":20,"stripe_lookup_key":null,
               "stripe_price_id":null,"status":"draft"}],
             "legal_documents":[
              {"id":"cgu-1","doc_type":"terms","version":"cgu-2026-01",
               "title":{"fr":"Conditions générales"},"body":{"fr":"Article 1. Texte fictif."},
               "published_at":"2026-01-15T08:00:00+00:00",
               "created_at":"2026-01-10T08:00:00+00:00"},
              {"id":"cgu-2","doc_type":"terms","version":"cgu-2026-02",
               "title":{"fr":"Conditions générales"},"body":{"fr":"Article 1. Texte corrigé."},
               "published_at":null,"created_at":"2026-12-02T08:00:00+00:00"}],
             "subjects":[
              {"code":"francais","label":{"fr":"Français","en":"French"},"short_label":null,
               "sort_order":1,"is_active":true},
              {"code":"maths","label":{"fr":"Mathématiques","en":"Maths"},
               "short_label":{"fr":"Maths","en":"Maths"},"sort_order":2,"is_active":true}],
             "school_levels":[
              {"code":"cm1","label":{"fr":"CM1"},"cycle":"primaire","sort_order":4,
               "is_active":true},
              {"code":"cm2","label":{"fr":"CM2"},"cycle":"primaire","sort_order":5,
               "is_active":true},
              {"code":"terminale","label":{"fr":"Terminale"},"cycle":"lycee","sort_order":12,
               "is_active":false}],
             "children_count_by_level":[{"level_code":"cm1","children":4}],
             "themes":[
              {"slug":"vie-quotidienne","label":{"fr":"Vie quotidienne"},
               "description":{"fr":"Le marché, la maison, l'école."},"sort_order":1,
               "is_active":true,"status":"published"},
              {"slug":"nature","label":{"fr":"Nature"},"description":null,"sort_order":2,
               "is_active":true,"status":"draft"}],
             "badges":[
              {"code":"trois-jours","label":{"fr":"Trois jours de suite"},
               "description":{"fr":"Reviens trois jours d'affilée."},"icon_name":"flame",
               "status":"published","sort_order":1,"rule":{"type":"streak_days","count":3}},
              {"code":"as-des-maths","label":{"fr":"As des maths"},
               "description":{"fr":"Réussis presque tout en maths."},"icon_name":"target",
               "status":"draft","sort_order":2,
               "rule":{"type":"subject_mastery","subject_code":"maths","threshold_pct":80,
                "min_answers":10}},
              {"code":"or","label":{"fr":"Or"},"description":{"fr":"Un badge à finir."},
               "icon_name":"medal","status":"draft","sort_order":3,"rule":null}],
             "avatar_items":[
              {"key":"teint-3","category":"skin","label":{"fr":"Teint 3"},"shape_key":"skin-3",
               "unlock_badge_code":null,"sort_order":3,"status":"published"},
              {"key":"lunettes","category":"accessory","label":{"fr":"Lunettes"},
               "shape_key":"acc-lunettes","unlock_badge_code":"trois-jours","sort_order":1,
               "status":"draft"}],
             "faq_items":[
              {"id":"faq-1","question":{"fr":"Faut-il un abonnement ?"},
               "answer":{"fr":"Non, on peut essayer avant."},"sort_order":10,
               "status":"published"},
              {"id":"faq-2","question":{"fr":"Pour quels niveaux ?","en":"Which levels?"},
               "answer":{"fr":"Du CP à la Terminale.","en":"All of them."},"sort_order":20,
               "status":"draft"}],
             "ui_strings":[
              {"key": "common.save", "lang": "fr", "value": "Enregistrer", "context": "Le bouton qui enregistre un formulaire"},
              {"key": "common.cancel", "lang": "fr", "value": "Annuler", "context": null},
              {"key": "welcome.tagline", "lang": "fr", "value": "S'entraîner en français, en anglais et en mathématiques, du CP à la Terminale.", "context": null},
              {"key": "welcome.intro", "lang": "fr", "value": "Un compte pour le parent, un profil par enfant. Des exercices courts, toujours accompagnés de leur explication.", "context": null},
              {"key": "common.save", "lang": "en", "value": "Save", "context": null}],
             "ui_strings_missing":[{"key":"common.cancel","french":"Annuler"}],
             "ui_string_revisions":[
              {"id":"texte-1","key":"common.save","lang":"fr","revision":1,
               "previous_value":"Valider","changed_at":"2026-12-01T09:30:00+00:00"}],
             "app_settings":[
              {"key":"daily_question_count","value":10,
               "description":"Le nombre de questions par jour.",
               "editor":{"kind":"int","min":1,"max":30,"group":"contenu"}},
              {"key":"demo_open","value":true,"description":"La démonstration est ouverte.",
               "editor":{"kind":"bool","group":"contenu"}},
              {"key":"feature_x","value":"a","description":"Une nature inconnue de l'écran.",
               "editor":{"kind":"couleur","group":"contenu"}},
              {"key":"publish_roles","value":["admin","editor"],
               "description":"Qui peut publier.",
               "editor":{"kind":"roles","options":["admin","editor"],"group":"contenu"}},
              {"key":"site_hero_media_id","value":"","description":"L'image d'accueil.",
               "editor":{"kind":"media","group":"contenu"}}],
             "media":[
              {"id":"img-1","path":"illustrations/marche.webp","status":"published",
               "created_at":"2026-12-01T09:30:00+00:00","alt":{"fr":"Un étal de fruits"}},
              {"id":"img-2","path":"illustrations/absente.jpg","status":"draft",
               "created_at":"2026-11-30T09:30:00+00:00","alt":{"fr":"Une ruche au printemps"}}],
             "exercises":[
              {"id":"ex-1","type":"reformulation","subject_code":"francais","level_code":"cm1",
               "text_id":null,"status":"draft","correct_choice_id":"b",
               "updated_at":"2026-12-05T09:30:00+00:00","publish_at":null,
               "content":{"fr":{"prompt":"Quelle phrase dit la même chose que « Il pleut des cordes » ?",
                "explanation":"L'expression veut dire qu'il pleut très fort.",
                "choices":[{"id":"a","label":"Des cordes tombent du ciel."},
                 {"id":"b","label":"Il pleut très fort."},
                 {"id":"c","label":"Il va bientôt pleuvoir."}]}}},
              {"id":"ex-2","type":"comprehension","subject_code":"francais","level_code":"cm2",
               "text_id":"txt-1","status":"published","correct_choice_id":"a",
               "updated_at":"2026-12-04T08:00:00+00:00","publish_at":null,
               "content":{"fr":{"prompt":"Où se passe l'histoire ?",
                "explanation":"Le texte parle d'un marché dès la première phrase.",
                "choices":[{"id":"a","label":"Au marché"},{"id":"b","label":"À l'école"}]}}},
              {"id":"ex-3","type":"positioning","subject_code":"maths","level_code":"cm1",
               "text_id":null,"status":"draft","correct_choice_id":"c",
               "updated_at":"2026-12-01T08:00:00+00:00","publish_at":null,
               "content":{"fr":{"prompt":"Combien font sept fois huit ?",
                "explanation":"Sept fois huit font cinquante-six.",
                "choices":[{"id":"a","label":"48"},{"id":"b","label":"54"},
                 {"id":"c","label":"56"},{"id":"d","label":"63"},{"id":"e","label":"64"}]}}}],
             "texts":[
              {"id":"txt-1","slug":"au-marche","subject_code":"francais","level_code":"cm2",
               "theme_slug":"vie-quotidienne","status":"draft","media_id":null,
               "title":{"fr":"Au marché"},
               "body":{"fr":"Le samedi, Awa va au marché avec son père.\\n\\nElle choisit les fruits."},
               "updated_at":"2026-12-03T08:00:00+00:00","publish_at":"2027-09-01T06:00:00+00:00"}],
             "lessons":[
              {"id":"lec-1","slug":"les-fractions","subject_code":"maths","level_code":"cm1",
               "status":"published","title":{"fr":"Les fractions"},
               "content":{"fr":{"summary":"Partager en parts égales.",
                "sections":[{"heading":"Un tiers","body":"Une part sur trois parts égales.",
                  "kind":"notion"},
                 {"heading":"À retenir","body":"Les parts ont toujours la même taille.",
                  "kind":"astuce"}]}},
               "updated_at":"2026-12-02T08:00:00+00:00","publish_at":null}],
             "content_revisions":[
              {"id":"rev-2","entity_type":"exercise","entity_id":"ex-1","revision":2,
               "changed_at":"2026-12-05T09:30:00+00:00",
               "changed_by":"00000000-0000-0000-0000-000000000001",
               "snapshot":{"content":{"fr":{"prompt":"Que veut dire « Il pleut des cordes » ?"}}}},
              {"id":"rev-1","entity_type":"exercise","entity_id":"ex-1","revision":1,
               "changed_at":"2026-12-01T09:30:00+00:00","changed_by":null,
               "snapshot":{"content":{"fr":{"prompt":"Première version importée."}}}}]
            }
            """
    }

    /// Ce que la base rend à un visiteur sans compte.
    final class FakePublicGateway: PublicGateway {
        func siteSettings() async throws -> SiteSettings {
            SiteSettings(signUpOpen: TestBackend.signUpLooksOpen, demoOpen: true)
        }

        func subjects() async throws -> [Subject] { try await TestBackend.parent.subjects() }

        func languages() async throws -> [AppLanguage] {
            try await TestBackend.parent.languages()
        }

        func legalPage(_ type: LegalDocumentType) async throws -> LegalPage? {
            LegalPage(
                version: type == .terms ? "cgu-2026-01" : "confidentialite-2026-01",
                title: [
                    "fr": type == .terms
                        ? "Conditions générales d'utilisation" : "Politique de confidentialité"
                ],
                body: [
                    "fr": "## Article 1\nTexte **fictif** du montage de test.\n\n## Article 2\nFin."
                ],
                publishedAt: OverlearnTimestamp.date(from: "2026-01-15T08:00:00+00:00"))
        }
    }

    /// Les textes, sans réseau : l'application retombe sur `fallback.fr.json`.
    final class EmptyUIStringsGateway: UIStringsGateway {
        func fetch(locale: OverlearnLocale) async throws -> UIStrings {
            throw OverlearnRequestFailure(errorKey: "error.generic")
        }
    }

    /**
     Les réponses que la base donnerait, et SES STATUTS.

     Le comptage des essais est rejoué parce que c'est lui que la porte du code
     doit afficher : cinq erreurs, puis `locked`. Ce n'est pas une règle écrite
     ici — c'est une imitation, et la vraie vit dans `verify_parent_pin`.
     */
    final class FakeParentGateway: ParentGateway, @unchecked Sendable {
        private let lock = NSLock()
        private var failedAttempts = 0
        private var consentRecorded = false
        private var pinChanged = false
        private var profiles: [ChildProfile] =
            TestBackend.startsEmpty
            ? []
            : [
                // LINA A COMPOSÉ SON AVATAR, NOÉ NON — et les deux cas doivent
                // paraître sur la même capture (lot K). Un montage où tous les
                // enfants auraient un avatar ne prouverait pas que le repli
                // tient, et un montage où aucun n'en aurait ne prouverait rien
                // du tout.
                //
                // LA TABLE DES FORMES NE PORTE QUE LES PIÈCES PORTÉES, comme
                // `children_for_device()` la rend : elle est agrégée sur les
                // pièces de CET enfant, publiées. Lui donner tout le catalogue
                // serait une forme que la base ne rend jamais, et c'est
                // précisément le genre d'écart qu'un test ne verrait pas.
                ChildProfile(
                    id: "11111111-1111-1111-1111-111111111111", firstName: "Lina",
                    levelCode: "cm1", levelLabel: ["fr": "CM1", "en": "Year 5"],
                    avatar: AvatarChoice(
                        skin: "teint-3", hair: "cheveux-longs", outfit: "tenue-streetwear",
                        accessory: "lunettes", background: "fond-cercles"),
                    avatarShapes: [
                        "teint-3": "skin-3",
                        "cheveux-longs": "hair-long-t2",
                        "tenue-streetwear": "outfit-streetwear",
                        "lunettes": "acc-lunettes",
                        "fond-cercles": "bg-cercles",
                    ]),
                ChildProfile(
                    id: "22222222-2222-2222-2222-222222222222", firstName: "Noé",
                    levelCode: "6e", levelLabel: ["fr": "Sixième", "en": "Year 7"]),
            ]

        /// Le montage garde le fuseau de son compte : celui du simulateur ne
        /// doit changer aucune date attendue par un parcours.
        func rememberTimezone(_ identifier: String) async throws -> String { "Europe/Paris" }

        func accountState() async throws -> AccountState {
            let count = lock.withLock { profiles.count }
            // L'ORDRE D'AIGUILLAGE EST CELUI DE LA BASE, et le montage le
            // rejoue : consentement, puis code, puis premier profil. Les trois
            // drapeaux retombent dès que le geste est fait, comme
            // `account_state()` le ferait.
            let empty = TestBackend.startsEmpty
            let consented = lock.withLock { consentRecorded }
            let pinSet = lock.withLock { pinChanged }
            let role = TestBackend.staff.hasLeft ? nil : TestBackend.staffRole
            let isVerified = await TestBackend.auth.sessionHasSecondFactor()
            return AccountState(
                displayName: "Parent d'essai", locale: "fr",
                needsConsent: empty && !consented,
                termsVersion: "cgu-2026-01", privacyVersion: "confidentialite-2026-01",
                needsPin: empty && !pinSet, childrenCount: count, maxChildren: 2,
                canAddChild: count < 2, staffRole: role?.rawValue,
                staffNeedsMfa: role != nil && !isVerified)
        }

        func children() async throws -> [ChildProfile] {
            lock.withLock { profiles }
        }

        func child(id: String) async throws -> ChildProfile? {
            lock.withLock { profiles.first { $0.id == id } }
        }

        /**
         LES CHIFFRES DES CARTES, EN FICTION ASSUMÉE.

         Ils servent à deux choses, et à rien d'autre : montrer la mise en page
         sur une capture, et donner à la suite XCUITest de quoi vérifier qu'une
         carte paraît AVANT ses nombres. Les valeurs sont donc stables et
         inventées, comme le reste de ce montage, et le premier enfant a des
         matières commencées quand le second n'en a aucune — les deux états de
         l'anneau se voient alors sur la même capture.
         */
        func subjects() async throws -> [Subject] {
            [
                Subject(
                    code: "francais", label: ["fr": "Français", "en": "French"],
                    shortLabel: ["fr": "Français", "en": "French"]),
                Subject(
                    code: "maths", label: ["fr": "Mathématiques", "en": "Maths"],
                    shortLabel: ["fr": "Maths", "en": "Maths"]),
                Subject(
                    code: "anglais", label: ["fr": "Anglais", "en": "English"],
                    shortLabel: ["fr": "Anglais", "en": "English"]),
            ]
        }

        func childMetrics(id: String) async throws -> ChildMetrics {
            guard id.hasPrefix("1") else { return ChildMetrics(bySubject: [:]) }
            return ChildMetrics(
                bySubject: [
                    "francais": SubjectProgress(attempted: 12, solved: 9),
                    "maths": SubjectProgress(attempted: 5, solved: 3),
                ],
                exercisesAttempted: 17, solved: 12, solvedWithoutHints: 10, minutesSpent: 47.5)
        }

        func childStreak(id: String) async throws -> Int {
            id.hasPrefix("1") ? 4 : 0
        }

        func lastActivity(childId: String) async throws -> Date? {
            guard childId.hasPrefix("1") else { return nil }
            // Une date FIXE, et c'est important : une date relative à
            // maintenant ferait changer la capture à chaque passage, donc un
            // diff de capture à chaque exécution de la suite.
            return OverlearnTimestamp.date(from: "2026-12-05T09:30:00+00:00")
        }

        func publishedBadgeCount() async throws -> Int { 12 }

        func earnedBadgeCount(childId: String) async throws -> Int {
            childId.hasPrefix("1") ? 3 : 0
        }

        func recentBadges(childId: String, limit: Int, locale: OverlearnLocale) async throws
            -> [ChildBadge]
        {
            guard childId.hasPrefix("1") else { return [] }
            return [
                ChildBadge(
                    code: "premiere-serie", label: "Première série", description: "",
                    iconName: "sprout", isEarned: true, awardedAt: nil),
                ChildBadge(
                    code: "trois-jours", label: "Trois jours de suite", description: "",
                    iconName: "flame", isEarned: true, awardedAt: nil),
            ]
        }

        func toReview(childId: String, limit: Int) async throws -> [ReviewItem] {
            guard childId.hasPrefix("1") else { return [] }
            return [
                ReviewItem(
                    exerciseId: "revoir-1", subjectCode: "francais",
                    prompt: "Quel mot reprend le sujet de la phrase ?")
            ]
        }

        /// Lina a un niveau conseillé ; Noé a passé le test, sans niveau.
        func lastPlacement(childId: String) async throws -> FinishedPlacement? {
            FinishedPlacement(
                suggestedLevelCode: childId.hasPrefix("1") ? "cm2" : nil,
                endedAt: Date(timeIntervalSince1970: 1_800_000_000))
        }

        private var messagesLus = false
        private var recoitLesMessages = true

        func notifications() async throws -> [ParentNotification] {
            let lus = lock.withLock { messagesLus }
            return [
                ParentNotification(
                    id: "msg-1", kind: "badge",
                    childId: "11111111-1111-1111-1111-111111111111",
                    createdAt: OverlearnTimestamp.date(from: "2026-12-05T17:10:00+00:00"),
                    isRead: lus),
                // Un genre que la base connaît et qui n'a pas de texte : il ne
                // doit pas faire de carte vide.
                ParentNotification(
                    id: "msg-2", kind: "weekly-summary", childId: nil, createdAt: nil,
                    isRead: lus),
            ]
        }

        func receivesNotifications() async throws -> Bool {
            lock.withLock { recoitLesMessages }
        }

        func notificationRules() async throws -> NotificationRules { NotificationRules() }

        func markNotificationsRead() async throws { lock.withLock { messagesLus = true } }

        func setReceivesNotifications(_ inApp: Bool) async throws {
            lock.withLock { recoitLesMessages = inApp }
        }

        /// Les niveaux que l'imitation connaît, avec leur étiquette telle que
        /// la base la rendrait. La sixième est FERMÉE, et Noé y est inscrit :
        /// c'est le cas que `LevelChoices` existe pour tenir.
        private static let niveaux: [SchoolLevel] = [
            SchoolLevel(code: "cm1", label: ["fr": "CM1"]),
            SchoolLevel(code: "cm2", label: ["fr": "CM2"]),
            SchoolLevel(code: "6e", label: ["fr": "Sixième"], isActive: false),
        ]

        private static func etiquetteDeNiveau(_ code: String) -> LocalisedText {
            niveaux.first { $0.code == code }?.label ?? ["fr": code]
        }

        func schoolLevels() async throws -> [SchoolLevel] { Self.niveaux }

        func languages() async throws -> [AppLanguage] {
            [
                AppLanguage(code: "fr", label: ["fr": "Français"]),
                AppLanguage(code: "en", label: ["fr": "Anglais"]),
            ]
        }

        func legalDocuments(versions: [String]) async throws -> [LegalDocument] {
            [
                LegalDocument(
                    docType: "terms", version: "cgu-2026-01",
                    title: ["fr": "Conditions générales d'utilisation"]),
                LegalDocument(
                    docType: "privacy", version: "confidentialite-2026-01",
                    title: ["fr": "Politique de confidentialité"]),
            ]
        }

        func pinState() async throws -> PinState {
            lock.withLock {
                PinState(hasPin: true, failedCount: failedAttempts, loginAgeSeconds: 30)
            }
        }

        func accessState() async throws -> AccessState {
            AccessState(
                hasAccess: true, status: "trialing",
                trialEndsAt: Date(timeIntervalSince1970: 1_800_000_000), maxChildren: 2)
        }

        func recordConsent(termsVersion: String, privacyVersion: String) async throws {
            lock.withLock { consentRecorded = true }
        }

        /// Le même comptage que la base, pour que l'écran puisse l'afficher.
        private func judge(_ pin: String) -> PinOutcome {
            lock.withLock {
                if failedAttempts >= 5 { return .locked }
                if pin == TestBackend.correctPin {
                    failedAttempts = 0
                    return .ok
                }
                failedAttempts += 1
                return failedAttempts >= 5 ? .locked : .wrong
            }
        }

        func setPin(newPin: String, currentPin: String?) async throws -> PinOutcome {
            guard let currentPin else {
                lock.withLock { pinChanged = true }
                return .ok
            }
            return judge(currentPin)
        }

        func verifyPin(_ pin: String) async throws -> PinOutcome { judge(pin) }

        func resetPin(newPin: String) async throws {}

        func createChild(firstName: String, levelCode: String) async throws -> String {
            let id = UUID().uuidString
            lock.withLock {
                profiles.append(
                    ChildProfile(
                        id: id, firstName: firstName, levelCode: levelCode,
                        // L'ÉTIQUETTE VIENT DE LA LISTE DES NIVEAUX, comme en
                        // base : fabriquer « CM1 » en mettant « cm1 » en
                        // capitales donnerait « 6E » pour « 6e », et la charte
                        // dys écarte les capitales. Un niveau inconnu garde son
                        // code plutôt que d'inventer un libellé.
                        levelLabel: Self.etiquetteDeNiveau(levelCode)))
            }
            return id
        }

        func updateChild(id: String, firstName: String, levelCode: String) async throws {
            lock.withLock {
                if let index = profiles.firstIndex(where: { $0.id == id }) {
                    // L'AVATAR SURVIT AU RENOMMAGE. `update_child` ne touche
                    // pas `children.avatar` : le recopier ici n'est pas une
                    // précaution, c'est la fidélité au SQL. Sans cela, la
                    // marche de capture qui renomme un enfant verrait son
                    // avatar disparaître, et le défaut passerait pour un
                    // défaut de l'écran.
                    profiles[index] = ChildProfile(
                        id: id, firstName: firstName, levelCode: levelCode,
                        levelLabel: profiles[index].levelLabel,
                        avatar: profiles[index].avatar,
                        avatarShapes: profiles[index].avatarShapes)
                }
            }
        }

        func deleteChild(id: String, pin: String) async throws -> PinOutcome {
            let outcome = judge(pin)
            guard outcome == .ok else { return outcome }
            lock.withLock { profiles.removeAll { $0.id == id } }
            return .ok
        }

        func updateProfile(displayName: String?, locale: String) async throws {}

        func deleteAccount(parentId: String, confirmation: String, pin: String) async throws
            -> PinOutcome
        {
            judge(pin)
        }
    }

    /**
     L'ENTRAÎNEMENT, REJOUÉ — ET SES RETOURS, PAS SES RÈGLES.

     Il imite `record_attempt` : il compare le choix à une bonne réponse, compte
     les RÉPONSES (jamais les sauts), applique un plafond de deux essais, et
     rend le même `jsonb`. Ce n'est pas la règle du produit — elle est en base,
     et un `p_skip_if_unpublished` y porte le saut en une transaction. C'est une
     IMITATION, DEBUG seulement, pour deux usages et deux seulement :

       - les captures d'écran de revue, qui doivent montrer la question, le
         retour sur la réponse et la fin de série sans projet Supabase
         joignable ;
       - la suite XCUITest, qui doit pouvoir jouer une série entière — c'est le
         seul moyen de vérifier que la réponse se FIGE une fois validée et que
         l'explication arrive au bon moment.

     LE CONTENU EST FICTIF ET STABLE : des questions inventées, pas celles
     d'Aïda. Stable, parce qu'une capture qui change à chaque passage produit un
     diff à chaque exécution de la suite.
     */
    final class FakeChildGateway: ChildGateway, @unchecked Sendable {
        private let lock = NSLock()

        /// Les réponses justes, par question. En base, cette colonne n'est
        /// lisible par AUCUN client : ici elle existe parce que c'est la base
        /// qu'on imite, pas un client qui tricherait.
        private static let bonnesReponses = [
            "ex-1": "b", "ex-2": "a", "ex-3": "c", "pos-1": "a",
        ]
        private static let maxTries = 2

        /// Les réponses enregistrées : (question -> réponses, trouvée).
        private var reponses: [String: (tries: Int, correct: Bool)] = [:]
        private var ended = false
        /// CE QUE LA SÉRIE OUVERTE EST VRAIMENT. La base le garde dans
        /// `attempt_sessions` ; le montage doit le garder aussi, sinon un test
        /// de positionnement se relit comme un entraînement et sert les
        /// questions de français — le défaut exact qu'on cherche à empêcher.
        private var kind: AttemptSessionKind = .practice
        private var subject: String? = "francais"
        /// L'avatar enregistré. Le montage le GARDE, comme `children.avatar` :
        /// un enregistrement qui ne changerait rien ferait passer un écran
        /// cassé pour un écran qui marche.
        private var avatar = AvatarChoice(
            skin: "teint-3", hair: "cheveux-longs", outfit: "tenue-streetwear",
            background: "fond-cercles")

        /// Trois questions, dans l'ordre : deux de français, une de maths.
        private var questions: [Exercise] {
            [
                Exercise(
                    id: "ex-1", type: .reformulation, subjectCode: "francais",
                    prompt: "Lina part faire les courses. Quelle phrase dit la même chose ?",
                    explanation:
                        "« Se rendre » et « partir faire » disent le même déplacement.",
                    choices: [
                        ExerciseChoice(id: "a", label: "Lina reste à la maison."),
                        ExerciseChoice(id: "b", label: "Lina se rend au magasin."),
                        ExerciseChoice(id: "c", label: "Lina appelle le magasin."),
                    ]),
                // LES DEUX QUESTIONS DE COMPRÉHENSION SONT RATTACHÉES AU TEXTE
                // « Au marché » (`res-texte-1`), comme en base : c'est ce
                // rattachement qui fait paraître « Passer aux questions » à la
                // fin de ce texte-là, et qui laisse une leçon sans questions.
                Exercise(
                    id: "ex-2", type: .comprehension, subjectCode: "francais",
                    prompt: "Pourquoi Lina compare-t-elle les prix ?",
                    explanation:
                        "Elle a trente euros : comparer lui permet de ne pas dépasser.",
                    choices: [
                        ExerciseChoice(id: "a", label: "Pour ne pas dépasser son budget."),
                        ExerciseChoice(id: "b", label: "Pour aller plus vite."),
                    ],
                    textId: "res-texte-1", textSlug: "au-marche"),
                Exercise(
                    id: "ex-3", type: .comprehension, subjectCode: "francais",
                    prompt: "Combien lui reste-t-il après vingt-deux euros de courses ?",
                    explanation: "Trente euros moins vingt-deux euros font huit euros.",
                    choices: [
                        ExerciseChoice(id: "a", label: "Douze euros."),
                        ExerciseChoice(id: "b", label: "Deux euros."),
                        ExerciseChoice(id: "c", label: "Huit euros."),
                    ],
                    textId: "res-texte-1", textSlug: "au-marche"),
                // UNE QUESTION DE POSITIONNEMENT, et une seule : elle n'existe
                // que pour que l'écran de choix montre la carte du test. La
                // base la rendrait sous le même filtre de type, et elle ne
                // tombe JAMAIS dans une série d'entraînement.
                Exercise(
                    id: "pos-1", type: .positioning, subjectCode: "francais",
                    prompt: "Quel mot est un verbe ?",
                    explanation: "« Courir » dit une action : c'est un verbe.",
                    choices: [
                        ExerciseChoice(id: "a", label: "Courir."),
                        ExerciseChoice(id: "b", label: "Rouge."),
                    ]),
            ]
        }

        func accessState() async throws -> AccessState {
            AccessState(hasAccess: true, status: "trialing", maxChildren: 2)
        }

        func subjects() async throws -> [Subject] {
            try await TestBackend.parent.subjects()
        }

        func dailyExercise(childId: String) async throws -> DailyExercise {
            // `done_today` reste faux : c'est l'état par lequel un enfant
            // arrive, et celui que la capture doit montrer. L'état « fait » se
            // capture en finissant la série.
            DailyExercise(
                available: true, doneToday: lock.withLock { ended },
                subjectCode: "francais", itemCount: 3, minutes: 5)
        }

        func exercises(
            levelCode: String, subjectCode: String?, textId: String?, types: [ExerciseType],
            locale: OverlearnLocale
        ) async throws -> [Exercise] {
            // La matière est filtrée ICI comme la base le ferait : sans cela,
            // l'écran de choix compterait les questions de français dans la
            // case « Mathématiques », et la capture montrerait une matière
            // jouable qui ne l'est pas.
            questions.filter { question in
                (types.isEmpty || types.contains(question.type))
                    && (subjectCode == nil || question.subjectCode == subjectCode)
                    // LE TEXTE AUSSI est filtré en base : une question
                    // rattachée à un autre texte ne doit pas faire paraître
                    // « Passer aux questions » au bas d'une leçon.
                    && (textId == nil || question.textId == textId)
            }
        }

        func session(id: String) async throws -> AttemptSession? {
            lock.withLock {
                AttemptSession(
                    id: id, childId: "11111111-1111-1111-1111-111111111111", kind: kind,
                    subjectCode: subject, levelCode: "cm1",
                    endedAt: ended ? Date(timeIntervalSince1970: 1_800_000_000) : nil)
            }
        }

        /**
         LA SÉRIE, COMME `practice_session_view` LA RENDRAIT.

         Le filtre de type, l'état de chaque question et la désignation de celle
         qui est en cours sont tenus ICI, du côté « serveur » de l'imitation —
         là où la vraie fonction les tient. L'app, elle, ne conclut plus rien :
         si cette imitation concluait autrement, les captures montreraient un
         écran que la base ne produit pas.
        */
        func practiceSeries(id: String, locale: OverlearnLocale) async throws -> PracticeSeries {
            lock.withLock {
                let types: [ExerciseType] =
                    kind == .placement ? [.positioning] : [.reformulation, .comprehension]
                let items = questions
                    .filter { types.contains($0.type) }
                    .filter { subject == nil || $0.subjectCode == subject }
                    .map { question -> PracticeItem in
                        let etat = reponses[question.id] ?? (tries: 0, correct: false)
                        return PracticeItem(
                            exercise: question,
                            tries: etat.tries,
                            correct: etat.correct,
                            skipped: false,
                            settled: etat.correct || etat.tries >= Self.maxTries)
                    }
                let current = ended ? nil : items.first { !$0.settled }?.exercise.id
                return PracticeSeries(
                    session: AttemptSession(
                        id: id, childId: "11111111-1111-1111-1111-111111111111", kind: kind,
                        subjectCode: subject, levelCode: "cm1",
                        endedAt: ended ? Date(timeIntervalSince1970: 1_800_000_000) : nil),
                    maxTries: Self.maxTries,
                    items: items,
                    settledCount: items.filter(\.settled).count,
                    currentExerciseId: current)
            }
        }

        func settledAnswer(sessionId: String, exerciseId: String) async throws -> String? {
            // La base ne répond que sur une question RÉGLÉE : l'imitation tient
            // la même règle, sinon la suite ne vérifierait pas ce qui protège le
            // second essai.
            lock.withLock {
                guard let etat = reponses[exerciseId],
                    etat.correct || etat.tries >= Self.maxTries
                else { return nil }
                return Self.bonnesReponses[exerciseId]
            }
        }

        /**
         LES CHIFFRES, ET LA DIFFÉRENCE ENTRE LES DEUX LECTURES.

         `child_metrics` répond à deux questions avec la même fonction, et le
         montage doit répondre aux deux :

         - AVEC une série (`sessionId`) : ce que CETTE série a donné, et rien
           d'autre — c'est l'écran de fin ;
         - SANS série : tout ce que l'enfant a fait depuis le début, l'écran de
           progression.

         Le montage garde donc un PASSÉ (`passe`) : un enfant de recette a déjà
         travaillé, sinon l'écran de progression montrerait sa phrase d'accueil
         et aucune capture ne prouverait quoi que ce soit. Ce passé est fictif et
         stable, comme le reste du montage.
         */
        private static let passe = (attempted: 12, solved: 9, sansAide: 7)

        func metrics(childId: String, sessionId: String?) async throws -> ChildMetrics {
            lock.withLock {
                let trouvees = reponses.values.filter(\.correct).count
                guard sessionId == nil else {
                    return ChildMetrics(
                        bySubject: [
                            "francais": SubjectProgress(
                                attempted: reponses.count, solved: trouvees)
                        ],
                        exercisesAttempted: reponses.count,
                        solved: trouvees,
                        solvedWithoutHints: trouvees)
                }
                let passe = Self.passe
                return ChildMetrics(
                    // UNE MATIÈRE AU MOINS : l'écran de progression montre une
                    // barre par matière, et une capture de recette sur un
                    // montage sans `by_subject` ne montrerait pas la section
                    // qu'on vient vérifier.
                    bySubject: [
                        "francais": SubjectProgress(
                            attempted: passe.attempted - 4 + reponses.count,
                            solved: passe.solved - 3 + trouvees),
                        // Une deuxième matière, moins avancée : l'écran montre
                        // une barre par matière, et deux barres identiques ne
                        // prouveraient pas que chacune lit SES chiffres.
                        "maths": SubjectProgress(attempted: 4, solved: 3),
                    ],
                    exercisesAttempted: passe.attempted + reponses.count,
                    solved: passe.solved + trouvees,
                    // Sans aide : le montage n'a pas d'indice, donc toute
                    // question trouvée l'a été sans aide. La base, elle, ne
                    // regarde que la PREMIÈRE série où la question a été posée.
                    solvedWithoutHints: passe.sansAide + trouvees)
            }
        }

        // ------------------------------------------- progression et récompenses

        /// Trois jours : assez pour que la pastille paraisse, pas assez pour
        /// que le badge des sept jours soit gagné.
        func streak(childId: String) async throws -> Int { 3 }

        /**
         DEUX BADGES GAGNÉS, TROIS À GAGNER — et l'ordre est celui de la base.

         Le montage rend la liste DÉJÀ RANGÉE, comme `SupabaseChildGateway` :
         les gagnés d'abord, les plus récents en tête. Les deux états doivent
         paraître sur la même capture, sinon la recette ne voit jamais la
         vignette au contour.
         */
        func badges(childId: String, locale: OverlearnLocale) async throws -> [ChildBadge] {
            let hier = Date().addingTimeInterval(-86_400)
            return [
                ChildBadge(
                    code: "dix-bonnes-reponses", label: "Dix sur dix",
                    description: "Dix bonnes réponses, toutes matières confondues.",
                    iconName: "target", isEarned: true, awardedAt: Date()),
                ChildBadge(
                    code: "premier-exercice", label: "Premier pas",
                    description: "Ta première bonne réponse.",
                    iconName: "sprout", isEarned: true, awardedAt: hier),
                ChildBadge(
                    code: "dix-sans-aide", label: "Sans filet",
                    description: "Dix bonnes réponses trouvées sans indice.",
                    iconName: "compass", isEarned: false),
                ChildBadge(
                    code: "trois-jours", label: "Trois jours de suite",
                    description: "Trois jours d'affilée avec au moins une réponse.",
                    iconName: "flame", isEarned: false),
                ChildBadge(
                    code: "sept-jours", label: "Une semaine entière",
                    description: "Sept jours d'affilée avec au moins une réponse.",
                    iconName: "medal", isEarned: false),
            ]
        }

        /// Une question qui a résisté : c'est ce qui fait paraître la section
        /// « À revoir », et elle n'existe que si une question a été manquée.
        func toReview(childId: String, limit: Int) async throws -> [ReviewItem] {
            [
                ReviewItem(
                    exerciseId: "ex-3", subjectCode: "francais",
                    prompt: "Combien lui reste-t-il après vingt-deux euros de courses ?")
            ]
        }

        // ------------------------------------------------------------- l'avatar

        /// Le catalogue : une pièce par catégorie au moins, et une pièce
        /// VERROUILLÉE — l'état désactivé doit paraître sur la capture, avec le
        /// badge qui l'ouvre.
        /// Les formes seules, comme l'accueil les lit : le montage les tire de
        /// SON catalogue, pour qu'une pièce ajoutée ici ne soit pas dessinée
        /// d'un côté et absente de l'autre.
        func avatarShapes() async throws -> [String: String] {
            let pieces = try await avatarItems(childId: "", locale: .default)
            return Dictionary(
                pieces.map { ($0.itemKey, $0.shapeKey) }, uniquingKeysWith: { g, _ in g })
        }

        func avatarItems(childId: String, locale: OverlearnLocale) async throws
            -> [AvatarItem]
        {
            [
                AvatarItem(
                    itemKey: "teint-3", category: .skin, label: "Teint 3", shapeKey: "skin-3"),
                AvatarItem(
                    itemKey: "teint-6", category: .skin, label: "Teint 6", shapeKey: "skin-6"),
                AvatarItem(
                    itemKey: "cheveux-longs", category: .hair, label: "Cheveux longs",
                    shapeKey: "hair-long-t2"),
                AvatarItem(
                    itemKey: "cheveux-tresses", category: .hair, label: "Tresses",
                    shapeKey: "hair-tresses"),
                AvatarItem(
                    itemKey: "tenue-streetwear", category: .outfit, label: "Streetwear",
                    shapeKey: "outfit-streetwear"),
                AvatarItem(
                    itemKey: "tenue-boheme", category: .outfit, label: "Bohème",
                    shapeKey: "outfit-boheme"),
                AvatarItem(
                    itemKey: "lunettes", category: .accessory, label: "Lunettes",
                    shapeKey: "acc-lunettes"),
                AvatarItem(
                    itemKey: "medaille", category: .accessory, label: "Médaille",
                    shapeKey: "acc-medaille", unlockBadgeCode: "sept-jours",
                    isUnlocked: false, unlockBadgeLabel: "Une semaine entière"),
                AvatarItem(
                    itemKey: "fond-cercles", category: .background, label: "Cercles",
                    shapeKey: "bg-cercles"),
            ]
        }

        func avatarChoice(childId: String) async throws -> AvatarChoice {
            lock.withLock { avatar }
        }

        /// Le message du jour. Le montage rend celui du badge : c'est le seul
        /// message automatique du produit, et c'est celui qu'une capture doit
        /// montrer.
        func avatarMessage(childId: String) async throws -> AvatarMessage {
            AvatarMessage(key: "avatar.badge.earned")
        }

        func saveAvatar(childId: String, choice: AvatarChoice) async throws {
            lock.withLock { avatar = choice }
        }

        func startSession(
            childId: String, kind: AttemptSessionKind, subjectCode: String?, textId: String?
        ) async throws -> String {
            lock.withLock {
                reponses = [:]
                ended = false
                self.kind = kind
                // Un positionnement n'a pas de matière : il les prend toutes.
                self.subject = kind == .placement ? nil : subjectCode
            }
            return "serie-de-test"
        }

        func recordAttempt(
            sessionId: String, exerciseId: String, choiceId: String, elapsedMs: Int?
        ) async throws -> AttemptOutcome {
            lock.withLock {
                let juste = Self.bonnesReponses[exerciseId] == choiceId
                var etat = reponses[exerciseId] ?? (tries: 0, correct: false)
                etat.tries += 1
                etat.correct = etat.correct || juste
                reponses[exerciseId] = etat
                return AttemptOutcome(
                    isCorrect: juste,
                    triesLeft: max(Self.maxTries - etat.tries, 0),
                    outcome: "answered",
                    autoSkipped: false)
            }
        }

        func endSession(id: String) async throws {
            lock.withLock { ended = true }
        }

        // ------------------------------------------------------ la lecture

        /**
         LA BIBLIOTHÈQUE DU MONTAGE : un texte et une leçon, et leur avancement.

         L'avancement est RENDU PAR CETTE IMITATION, comme `child_library` le
         rend : si le montage le recomptait à partir des pages notées, les
         captures montreraient un écran que la base ne produit pas — et c'est
         exactement le genre de preuve fausse qui coûte plus cher qu'une preuve
         absente.
         */
        private var pagesLues: [String: Int] = ["res-texte-1": 1]

        private var bibliotheque: [LibraryEntry] {
            [
                LibraryEntry(
                    resourceId: "res-texte-1", resourceType: .text, slug: "au-marche",
                    title: "Au marché", summary: "Lina fait les courses avec trente euros.",
                    subjectCode: "francais", levelCode: "ce1", pagesTotal: 3,
                    pagesRead: pagesLues["res-texte-1"] ?? 0,
                    lastPage: max(pagesLues["res-texte-1"] ?? 1, 1), completed: false),
                LibraryEntry(
                    resourceId: "res-lecon-1", resourceType: .lesson, slug: "les-dizaines",
                    title: "Les dizaines", summary: "Compter par paquets de dix.",
                    subjectCode: "maths", levelCode: "ce1", pagesTotal: 2,
                    pagesRead: pagesLues["res-lecon-1"] ?? 0,
                    lastPage: max(pagesLues["res-lecon-1"] ?? 1, 1), completed: false),
            ]
        }

        func library(
            childId: String, type: ResourceType?, subjectCode: String?,
            locale: OverlearnLocale
        ) async throws -> [LibraryEntry] {
            if TestBackend.isOffline { throw TestBackend.offlineFailure }
            // LE FILTRE EST APPLIQUÉ ICI PARCE QU'IL EST APPLIQUÉ EN BASE :
            // l'imitation répond ce que `child_library` répondrait avec les
            // mêmes arguments.
            return lock.withLock {
                bibliotheque.filter { entry in
                    (type == nil || entry.resourceType == type)
                        && (subjectCode == nil || entry.subjectCode == subjectCode)
                }
            }
        }

        func badgesEarned(
            childId: String, since: Date, locale: OverlearnLocale
        ) async throws -> [ChildBadge] {
            // UN SEUL BADGE, ET IL VIENT DE TOMBER : c'est ce que la base
            // rendrait après une série réussie, et c'est ce que la capture de
            // fin de série doit montrer.
            return [
                ChildBadge(
                    code: "dix-sur-dix", label: "Dix sur dix",
                    description: "", iconName: "target", isEarned: true,
                    awardedAt: Date())
            ]
        }

        func resumeReading(
            childId: String, levelCode: String, locale: OverlearnLocale
        ) async throws -> [LibraryEntry] {
            // CE QUE `resume_reading` REND : commencé, pas fini, le plus récent
            // d'abord. L'imitation applique la même règle que la fonction, et
            // elle n'en invente pas une autre — une carte « Reprendre » sur une
            // lecture terminée serait un défaut que personne ne verrait ici.
            return lock.withLock {
                bibliotheque
                    .filter { !$0.completed && $0.pagesRead > 0 }
                    .prefix(3)
                    .map { $0 }
            }
        }

        /**
         LA FICHE DU MONTAGE : pages et illustration, comme `resource_detail`.

         LE TEXTE EN A UNE, LA LEÇON N'EN A PAS, et c'est délibéré : les deux cas
         que l'écran doit savoir rendre sont alors visibles dans la Recette, donc
         capturables, sans dépendre de ce qu'Aïda a publié ce jour-là.
         */
        func resourceDetail(
            type: ResourceType, slug: String, locale: OverlearnLocale
        ) async throws -> ResourceDetail? {
            let illustration: ResourceIllustration? =
                slug == "au-marche"
                ? ResourceIllustration(
                    path: "montage/au-marche.png",
                    alt: "Lina devant l'étal des fruits, sa liste à la main")
                : nil
            return ResourceDetail(
                pages: try await pages(slug: slug, locale: locale),
                illustration: illustration)
        }

        /**
         LES OCTETS DE L'ILLUSTRATION DU MONTAGE, DESSINÉS ICI.

         Aucune image n'est embarquée dans le dépôt pour cela : une illustration
         de montage dessinée au moment où on la demande ne pèse rien, ne
         vieillit pas, et ne risque pas d'être prise pour un dessin d'Aïda. Les
         couleurs viennent des tokens — le montage n'en invente pas plus que le
         reste de l'application.

         Un chemin inconnu échoue, et c'est l'état « échec du chargement » que
         l'écran doit savoir rendre : il se voit en Recette en ouvrant une
         ressource dont le chemin ne mène à rien.
         */
        func illustrationBytes(path: String) async throws -> Data {
            guard path == "montage/au-marche.png" else {
                throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
            }
            let size = CGSize(
                width: OverLearnComponent.childMeasure,
                height: OverLearnComponent.childMeasure / 2)
            let renderer = UIGraphicsImageRenderer(size: size)
            let image = renderer.image { context in
                UIColor(OverLearnTheme.Light.surfaceBrandSubtle).setFill()
                context.fill(CGRect(origin: .zero, size: size))
                UIColor(OverLearnTheme.Light.surfaceAccentSubtle).setFill()
                context.cgContext.fillEllipse(
                    in: CGRect(
                        x: size.width / 4, y: size.height / 4,
                        width: size.width / 2, height: size.height / 2))
            }
            guard let data = image.pngData() else {
                throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
            }
            return data
        }

        private func pages(
            slug: String, locale: OverlearnLocale
        ) async throws -> [ResourcePage] {
            if slug == "les-dizaines" {
                return [
                    ResourcePage(
                        heading: "Dix, c'est un paquet",
                        body:
                            "Dix unités font une dizaine. On range les jetons par paquets de dix, "
                            + "et il reste parfois des unités à côté.",
                        kind: "notion"),
                    ResourcePage(
                        heading: "Un exemple",
                        body:
                            "Vingt-trois, c'est deux paquets de dix et trois unités. "
                            + "On écrit 23.",
                        kind: "exemple"),
                ]
            }
            return [
                // PAS DE TITRE SUR LA PREMIÈRE PAGE, et c'est voulu : un texte
                // thématique s'ouvre sur sa prose, et le titre de la ressource
                // est déjà au-dessus. Le montage portait « Au marché » deux
                // fois, et la capture donnait à croire à un défaut.
                ResourcePage(
                    heading: nil,
                    // DEUX PARAGRAPHES, séparés comme Aïda les sépare (`\n\n`) :
                    // c'est ce qui manquait au montage quand la lecture a été
                    // écrite, et la capture ne montrait donc pas ce que la
                    // Recette montre vraiment.
                    body:
                        "Lina pousse la porte du marché. Elle a trente euros dans sa poche, "
                        + "et une liste dans l'autre.\n\n"
                        + "Au rayon des fruits, elle hésite : les fraises coûtent cher, "
                        + "mais les pommes se gardent plus longtemps.",
                    kind: nil),
                ResourcePage(
                    heading: nil,
                    body:
                        "Au rayon des fruits, elle hésite\u{202F}: les pommes sont à deux euros "
                        + "le kilo, les poires à trois.",
                    kind: nil),
                ResourcePage(
                    heading: nil,
                    body:
                        "À la caisse, le total affiche vingt-deux euros. "
                        + "Lina range sa monnaie et rentre.",
                    kind: nil),
            ]
        }

        func readingPreferences(childId: String) async throws -> ReadingPreferences {
            return lock.withLock { confort }
        }

        private var confort = ReadingPreferences.fallback

        func recordReadingProgress(
            childId: String, type: ResourceType, resourceId: String, page: Int,
            locale: OverlearnLocale
        ) async throws {
            lock.withLock {
                pagesLues[resourceId] = max(pagesLues[resourceId] ?? 0, page)
            }
        }

        func saveReadingPreferences(
            childId: String, preferences: ReadingPreferences
        ) async throws {
            // LES BORNES SONT CELLES DE `set_reading_preferences`, et c'est elle
            // qui ramène une valeur hors bornes. L'imitation fait de même,
            // sinon un réglage extrême donnerait ici un écran que la base ne
            // rendrait jamais.
            lock.withLock {
                confort = preferences.with(
                    size: min(max(preferences.size, ReadingComfort.size.lowerBound),
                        ReadingComfort.size.upperBound),
                    line: min(max(preferences.line, ReadingComfort.line.lowerBound),
                        ReadingComfort.line.upperBound),
                    letter: min(max(preferences.letter, ReadingComfort.letter.lowerBound),
                        ReadingComfort.letter.upperBound),
                    rate: min(max(preferences.rate, ReadingComfort.rate.lowerBound),
                        ReadingComfort.rate.upperBound))
            }
        }
    }
#endif
