import OverlearnKit
import SwiftUI

/**
 L'ASSISTANCE AUX FAMILLES — port de `app/admin/familles`.

 Une adresse exacte, sur un geste. L'écran ne montre que ce que `find_family` rend : l'état
 d'un compte, jamais le travail d'un enfant.
 */
struct FamiliesView: View {
    /// « Second facteur vérifié » : l'assistance arrive sur cet écran.
    let noticeKey: String?
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme
    @State private var store: FamilyLookupStore

    init(gateway: any StaffGateway, noticeKey: String?, translations: TranslationStore) {
        self.noticeKey = noticeKey
        self.translations = translations
        _store = State(initialValue: FamilyLookupStore(gateway: gateway))
    }

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translator.locale }

    var body: some View {
        PageScaffold(
            titleKey: "admin.families.title", translator: translator, scheme: scheme,
            identifier: "ecran-familles", messageTick: store.state.messageTick
        ) {
            StatusMessage(
                key: noticeKey, tone: .success, translator: translator, scheme: scheme,
                identifier: "message-succes")
            ScreenMessages(
                state: store.state, translator: translator, scheme: scheme, retry: search)
            StatusMessage(
                key: "admin.families.intro", tone: .info, translator: translator, scheme: scheme)
            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                    TokenField(
                        titleKey: "admin.families.search", text: $store.address,
                        translator: translator, scheme: scheme, keyboard: .emailAddress,
                        identifier: "champ-adresse-famille"
                    )
                    .submitLabel(.search)
                    .onSubmit(search)
                    AdminNote(text: translator("admin.families.search.hint"), scheme: scheme)
                    Button(action: search) { Text(translator("admin.filter.submit")) }
                        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                        .opacity(store.canSearch ? 1 : 0.6)
                        .disabled(!store.canSearch)
                        .accessibilityIdentifier("bouton-chercher-famille")
                }
            }
            if store.isNotFound {
                AdminText(
                    text: translator("admin.families.notFound"), scheme: scheme,
                    color: .textSecondary
                )
                .accessibilityIdentifier("famille-introuvable")
            }
            if let record = store.record {
                account(record)
                children(record)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .task { await store.load() }
    }

    private func search() {
        closeKeyboard()
        Task { await store.search() }
    }

    private func account(_ record: FamilyRecord) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(
                    title: record.displayName ?? store.address, translator: translator,
                    scheme: scheme)
                if let date = record.createdAt {
                    AdminNote(
                        text: translator(
                            "admin.families.createdAt",
                            ["date": .text(OverlearnFormat.date(date, locale))]),
                        scheme: scheme)
                }
                AdminText(
                    text: translator(record.consentKey), scheme: scheme, color: .textSecondary)
                AdminText(
                    text: translator(
                        "admin.pair",
                        [
                            "label": .text(translator("admin.families.subscription")),
                            "value": .text(translator(record.statusKey)),
                        ]),
                    scheme: scheme, color: .textSecondary)
                if record.isTestAccount {
                    StatusMessage(
                        key: "admin.families.testAccount", tone: .info, translator: translator,
                        scheme: scheme, identifier: "compte-de-test")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dossier-famille")
    }

    private func children(_ record: FamilyRecord) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(key: "admin.families.children", translator: translator, scheme: scheme)
                AdminNote(text: translator("admin.families.children.limits"), scheme: scheme)
                if record.children.isEmpty {
                    AdminText(
                        text: translator("admin.families.children.none"), scheme: scheme,
                        color: .textSecondary)
                }
                ForEach(Array(record.children.enumerated()), id: \.offset) { _, child in
                    AdminText(
                        text: translator(
                            "admin.pair",
                            [
                                "label": .text(child.firstName),
                                "value": .text(store.level(child.levelCode, locale)),
                            ]),
                        scheme: scheme)
                }
            }
        }
    }
}

/// LE JOURNAL DES ACTIONS — port de `app/admin/journal` : quoi, le détail, qui, quand.
struct JournalView: View {
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme
    @State private var store: JournalStore

    init(gateway: any StaffGateway, translations: TranslationStore) {
        self.translations = translations
        _store = State(initialValue: JournalStore(gateway: gateway))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.journal.title", translator: translator, scheme: scheme,
            identifier: "ecran-journal", introKey: "admin.journal.intro",
            messageTick: store.state.messageTick
        ) {
            ScreenMessages(state: store.state, translator: translator, scheme: scheme) {
                Task { await store.load() }
            }
            if store.state.hasLoaded {
                if store.entries.isEmpty {
                    AdminText(
                        text: translator("admin.journal.empty"), scheme: scheme,
                        color: .textSecondary
                    )
                    .accessibilityIdentifier("liste-vide")
                } else {
                    LazyVStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                        ForEach(store.entries) { row($0) }
                    }
                    ListFooter(
                        shown: store.entries.count, query: store.query, translator: translator,
                        scheme: scheme)
                }
            }
        }
        .refreshable { await store.load() }
        .task { await store.load() }
    }

    private func row(_ entry: AuditEntry) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                VStack(alignment: .leading, spacing: 0) {
                    AdminText(text: translator.action(entry), scheme: scheme)
                    if let subject = entry.subject {
                        AdminNote(text: subject, scheme: scheme)
                    }
                }
                if let detail = entry.detail.map(sentence), !detail.isEmpty {
                    AdminColumn(
                        title: translator("admin.table.detail"), value: detail, scheme: scheme)
                }
                AdminColumn(
                    title: translator("admin.table.who"),
                    value: store.actor(of: entry) ?? translator("admin.journal.system"),
                    scheme: scheme)
                if let date = entry.occurredAt {
                    AdminColumn(
                        title: translator("admin.table.when"),
                        value: OverlearnFormat.dateTime(date, translator.locale), scheme: scheme)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("action-\(entry.id)")
    }

    private func sentence(_ detail: AuditEntry.Detail) -> String {
        switch detail {
        case .change(let from, let to):
            return translator("admin.journal.change", ["from": .text(from), "to": .text(to)])
        case .revision(let number):
            return translator("admin.journal.revision", ["n": .number(Double(number))])
        case .value(let value):
            return value
        }
    }
}

/// L'ÉQUIPE — port de `app/admin/equipe`.
struct TeamView: View {
    let translations: TranslationStore
    let leave: @MainActor () async -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var store: TeamStore

    init(
        userId: String, staff: StaffStore, translations: TranslationStore,
        leave: @escaping @MainActor () async -> Void
    ) {
        self.translations = translations
        self.leave = leave
        _store = State(initialValue: TeamStore(userId: userId, staff: staff))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.team.title", translator: translator, scheme: scheme,
            identifier: "ecran-equipe", introKey: "admin.team.intro",
            messageTick: store.state.messageTick
        ) {
            ScreenMessages(
                state: store.state, formMessageKey: store.form.messageKey, translator: translator,
                scheme: scheme
            ) { Task { await store.load() } }
            AdminNote(text: translator("admin.team.roles.explained"), scheme: scheme)
            if store.hasLastAdmin {
                StatusMessage(
                    key: "admin.team.lastAdmin", tone: .info, translator: translator,
                    scheme: scheme, identifier: "dernier-administrateur")
            }
            if let members = store.members { list(members) }
            if store.state.hasLoaded { invitation }
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { await store.load() }
        .task { await store.load() }
    }

    @ViewBuilder private func list(_ members: [StaffMember]) -> some View {
        if members.isEmpty {
            AdminText(text: translator("admin.team.empty"), scheme: scheme, color: .textSecondary)
        }
        ForEach(members) { member in
            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                    SectionTitle(
                        title: member.name, translator: translator, scheme: scheme)
                    TokenChip(
                        text: translator.role(member.role), scheme: scheme,
                        foreground: OverLearnComponent.chipFg,
                        background: OverLearnComponent.chipBg)
                    if let date = member.joinedAt {
                        AdminNote(
                            text: translator(
                                "admin.team.since",
                                ["date": .text(OverlearnFormat.date(date, translator.locale))]),
                            scheme: scheme)
                    }
                    DeleteButton(
                        titleKey: "admin.team.revoke", message: member.name, blocker: nil,
                        isWorking: store.state.isWorking, translator: translator, scheme: scheme
                    ) {
                        Task { if await store.revoke(member) { await leave() } }
                    }
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("ligne-\(member.id)")
        }
        AdminNote(
            text: translator("admin.table.rows", ["count": .number(Double(members.count))]),
            scheme: scheme, identifier: "pied-de-liste")
    }

    private var invitation: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(key: "admin.team.invite", translator: translator, scheme: scheme)
                if store.hasSite {
                    AdminNote(text: translator("admin.team.invite.explained"), scheme: scheme)
                    Group {
                        StaffField(
                            titleKey: "admin.team.email", field: InvitationForm.email,
                            form: $store.form, translator: translator, scheme: scheme,
                            hint: translator("admin.team.email.hint"), isProse: false,
                            keyboard: .emailAddress)
                        StaffPicker(
                            titleKey: "admin.team.role", field: InvitationForm.role,
                            form: $store.form,
                            options: InvitationForm.roles.map {
                                ($0.rawValue, translator($0.labelKey))
                            },
                            translator: translator, scheme: scheme)
                    }
                    .disabled(store.state.isWorking)
                    Button {
                        closeKeyboard()
                        Task { await store.invite() }
                    } label: {
                        Text(translator("admin.team.invite"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(!store.canInvite)
                    .accessibilityIdentifier("bouton-inviter")
                } else {
                    SiteAddressMissing(translator: translator, scheme: scheme)
                }
            }
        }
    }
}

/// Ce geste passe par le site, et cette construction ne connaît pas son adresse.
struct SiteAddressMissing: View {
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        StatusMessage(
            key: "admin.siteAddress.missing", tone: .info, translator: translator, scheme: scheme,
            identifier: "adresse-du-site-manquante")
    }
}

extension Translator {
    /// Un rôle, ou son code quand cette version ne le connaît pas.
    func role(_ code: String) -> String {
        StaffRole(rawValue: code).map { self($0.labelKey) } ?? code
    }
}
