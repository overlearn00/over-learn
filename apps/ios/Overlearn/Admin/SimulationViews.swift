import OverlearnKit
import SwiftUI

/**
 LES OUTILS DE SIMULATION — port de `app/admin/simulation`.

 Ils ne touchent que des comptes de test, et c'est la base qui le garantit. Fermés, l'écran
 ne montre que la phrase qui le dit.
 */
struct SimulationView: View {
    let translations: TranslationStore
    let go: (AdminRoute) -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var store: SimulationStore

    init(staff: StaffStore, translations: TranslationStore, go: @escaping (AdminRoute) -> Void) {
        self.translations = translations
        self.go = go
        _store = State(initialValue: SimulationStore(staff: staff))
    }

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translator.locale }

    var body: some View {
        PageScaffold(
            titleKey: "admin.simulation.title", translator: translator, scheme: scheme,
            identifier: "ecran-simulation", messageTick: store.state.messageTick,
            messageAnchor: store.touched
        ) {
            if store.touched == nil { messages }
            if let tools = store.tools {
                if tools.isOpen {
                    StatusMessage(
                        key: "admin.simulation.intro", tone: .info, translator: translator,
                        scheme: scheme)
                    creation
                    demo
                    if store.families.isEmpty {
                        AdminText(
                            text: translator("admin.simulation.none"), scheme: scheme,
                            color: .textSecondary
                        )
                        .accessibilityIdentifier("liste-vide")
                    }
                    ForEach(store.families) { card($0) }
                } else {
                    StatusMessage(
                        key: "admin.simulation.closed", tone: .info, translator: translator,
                        scheme: scheme, identifier: "simulation-fermee")
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { await store.load() }
        .task { await store.load() }
    }

    private var messages: some View {
        ScreenMessages(
            state: store.state, formMessageKey: store.offsets.messageKey, translator: translator,
            scheme: scheme
        ) { Task { await store.load() } }
    }

    private var creation: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(
                    key: "admin.simulation.create.title", translator: translator, scheme: scheme)
                AdminNote(text: translator("admin.simulation.create.intro"), scheme: scheme)
                if store.hasSite {
                    Button { go(.testFamily) } label: {
                        Text(translator("admin.simulation.create.title"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("bouton-creer")
                } else {
                    SiteAddressMissing(translator: translator, scheme: scheme)
                }
            }
        }
    }

    private var demo: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(
                    key: "admin.simulation.demo.title", translator: translator, scheme: scheme)
                AdminNote(text: translator("admin.simulation.demo.intro"), scheme: scheme)
                DangerConfirmation(
                    titleKey: "admin.simulation.demo.delete",
                    message: translator("admin.simulation.demo.intro"),
                    isEnabled: !store.state.isWorking, identifier: "bouton-supprimer-demo",
                    translator: translator, scheme: scheme
                ) { Task { await store.deleteDemo() } }
            }
        }
    }

    // ---------------------------------------------------- une famille de test

    private func card(_ family: TestFamily) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(title: family.name, translator: translator, scheme: scheme)
                if store.touched == family.id { messages }
                // Les deux dates viennent de la base, jamais de ce téléphone.
                if let date = family.realNow { moment("admin.simulation.realNow", date) }
                if let date = family.simulatedNow { moment("admin.simulation.simulatedNow", date) }
                AdminColumn(
                    title: translator("admin.simulation.offset"),
                    value: translator(
                        "admin.simulation.offset.days",
                        ["n": .number(TestOffset.rounded(family.offsetSeconds))]),
                    scheme: scheme)
                clock(family)
                ForEach(family.children) { child in
                    Button { go(.testChild(id: child.id)) } label: {
                        VStack(spacing: 0) {
                            Text(
                                translator(
                                    "admin.simulation.viewChild", ["name": .text(child.firstName)]))
                            Text(store.level(child.levelCode, locale))
                                .font(.overlearnBody(OverLearnTypography.textMeta))
                        }
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("voir-\(child.id)")
                }
                AdminNote(text: translator("admin.simulation.reset.hint"), scheme: scheme)
                DangerConfirmation(
                    titleKey: "admin.simulation.reset",
                    message: "\(family.name)\n\n\(translator("admin.simulation.reset.hint"))",
                    isEnabled: !store.state.isWorking, identifier: "remettre-a-zero-\(family.id)",
                    translator: translator, scheme: scheme
                ) { Task { await store.reset(family) } }
            }
        }
        .id(family.id)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ligne-\(family.id)")
    }

    private func moment(_ titleKey: String, _ date: Date) -> some View {
        AdminColumn(
            title: translator(titleKey), value: OverlearnFormat.dateTime(date, locale),
            scheme: scheme)
    }

    @ViewBuilder private func clock(_ family: TestFamily) -> some View {
        let isWorking = store.state.isWorking
        StaffField(
            titleKey: "admin.simulation.days",
            title: "\(translator("admin.simulation.days")) · \(family.name)", field: family.id,
            form: $store.offsets, translator: translator, scheme: scheme,
            hint: translator("admin.simulation.days.hint"), isProse: false,
            keyboard: .numbersAndPunctuation
        )
        .disabled(isWorking)
        Button {
            closeKeyboard()
            Task { await store.setTime(family) }
        } label: {
            Text(translator("admin.simulation.days.submit"))
        }
        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
        .disabled(isWorking)
        .accessibilityIdentifier("deplacer-heure-\(family.id)")
        Button {
            closeKeyboard()
            Task { await store.returnToRealTime(family) }
        } label: {
            Text(translator("admin.simulation.realTime"))
        }
        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
        .disabled(isWorking)
        .accessibilityIdentifier("heure-reelle-\(family.id)")
    }
}

/**
 CRÉER UNE FAMILLE DE TEST.

 LE MOT DE PASSE ET LE CODE PARENTAL NE VIVENT QUE DANS LES DEUX CHAMPS DE CETTE VUE. Ils
 s'effacent dès que la demande a une réponse, quelle qu'elle soit, et quand l'écran se
 ferme.
 */
struct TestFamilyView: View {
    let translations: TranslationStore
    let close: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var editor: TestFamilyEditor
    @State private var password = ""
    @State private var pin = ""

    init(staff: StaffStore, translations: TranslationStore, close: @escaping () -> Void) {
        self.translations = translations
        self.close = close
        _editor = State(initialValue: TestFamilyEditor(staff: staff))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.simulation.create.title", translator: translator, scheme: scheme,
            identifier: "edition-famille-de-test", introKey: "admin.simulation.create.intro",
            messageTick: editor.state.messageTick
        ) {
            ScreenMessages(
                state: editor.state, formMessageKey: editor.form.messageKey,
                translator: translator, scheme: scheme
            ) { Task { await editor.load() } }
            if editor.state.hasLoaded {
                Group {
                    account
                    ForEach(1...editor.rows, id: \.self) { child($0) }
                }
                .disabled(editor.state.isWorking)
                Button(action: create) { Text(translator("admin.simulation.create.submit")) }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(editor.state.isWorking)
                    .accessibilityIdentifier("bouton-enregistrer")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .task { await editor.load() }
        .onChange(of: editor.isDone) { _, isDone in if isDone { close() } }
        .onDisappear(perform: forget)
    }

    private func create() {
        closeKeyboard()
        Task { if await editor.create(password: password, pin: pin) { forget() } }
    }

    private func forget() {
        password = ""
        pin = ""
    }

    @ViewBuilder private var account: some View {
        StaffField(
            titleKey: "admin.simulation.create.name", field: TestFamilyForm.name,
            form: $editor.form, translator: translator, scheme: scheme, isProse: false)
        StaffField(
            titleKey: "admin.simulation.create.email", field: TestFamilyForm.email,
            form: $editor.form, translator: translator, scheme: scheme,
            hint: translator(
                "admin.simulation.domains",
                ["domains": .text(OverlearnFormat.list(editor.domains, translator.locale))]),
            isProse: false, keyboard: .emailAddress)
        secret(
            "admin.simulation.create.password", $password, TestFamilyForm.password,
            hint: translator("admin.simulation.create.password.hint"))
        secret(
            "admin.simulation.create.pin", $pin, TestFamilyForm.pin,
            hint: translator("admin.simulation.create.pin.hint"), keyboard: .numberPad)
    }

    /// Ni enregistrement ni remplissage proposés : ce compte n'est pas celui de la personne.
    private func secret(
        _ titleKey: String, _ text: Binding<String>, _ field: String, hint: String,
        keyboard: UIKeyboardType = .default
    ) -> some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
            TokenField(
                titleKey: titleKey, text: text, translator: translator, scheme: scheme,
                isSecure: true, keyboard: keyboard, identifier: "champ-\(field)")
            AdminText(
                text: hint, scheme: scheme, color: .textSecondary,
                size: OverLearnTypography.textMeta)
            FieldReproach(field: field, form: editor.form, translator: translator, scheme: scheme)
        }
    }

    @ViewBuilder private func child(_ rank: Int) -> some View {
        let vars: MessageVars = ["n": .text(String(rank))]
        StaffField(
            titleKey: "admin.simulation.create.childName", titleVars: vars,
            field: TestFamilyForm.childName(rank), form: $editor.form, translator: translator,
            scheme: scheme, hint: rank == 1 ? nil : translator("admin.simulation.create.childHint"),
            isProse: false)
        StaffPicker(
            titleKey: "admin.simulation.create.childLevel", titleVars: vars,
            field: TestFamilyForm.childLevel(rank), form: $editor.form,
            options: editor.levels.map { ($0.id, $0.title(translator.locale)) },
            translator: translator, scheme: scheme)
    }
}

/// CE QUE VOIT UN ENFANT DE TEST. Lecture seule : personne ne joue à sa place.
struct TestChildScreen: View {
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme
    @State private var store: TestChildStore

    init(id: String, gateway: any StaffGateway, translations: TranslationStore) {
        self.translations = translations
        _store = State(initialValue: TestChildStore(id: id, gateway: gateway))
    }

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translator.locale }

    var body: some View {
        PageScaffold(
            titleKey: "admin.simulation.title",
            title: store.view.map {
                translator("admin.simulation.child.title", ["name": .text($0.firstName)])
            },
            translator: translator, scheme: scheme, identifier: "vue-de-l-enfant",
            messageTick: store.state.messageTick
        ) {
            ScreenMessages(state: store.state, translator: translator, scheme: scheme) {
                Task { await store.load() }
            }
            if let view = store.view {
                StatusMessage(
                    key: "admin.simulation.child.readOnly", tone: .info, translator: translator,
                    scheme: scheme, identifier: "lecture-seule")
                counters(view)
                avatar(view)
                badges(view)
            }
        }
        .refreshable { await store.load() }
        .task { await store.load() }
    }

    private func counters(_ view: TestChildView) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                if let date = view.simulatedNow {
                    AdminColumn(
                        title: translator("admin.simulation.simulatedNow"),
                        value: OverlearnFormat.dateTime(date, locale), scheme: scheme)
                }
                number("admin.simulation.child.answered", view.answered)
                number("admin.simulation.child.correct", view.correct)
                number("admin.simulation.child.days", view.distinctDays)
            }
        }
    }

    private func number(_ titleKey: String, _ value: Int) -> some View {
        AdminColumn(
            title: translator(titleKey), value: OverlearnFormat.number(Double(value), locale),
            scheme: scheme)
    }

    /// Le même dessin que chez l'enfant : c'est lui qu'on vient vérifier.
    private func avatar(_ view: TestChildView) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(
                    key: "admin.simulation.child.avatar", translator: translator, scheme: scheme)
                AvatarPortrait(choice: view.avatar, shapes: store.shapes, size: .large)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func badges(_ view: TestChildView) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(
                    key: "admin.simulation.child.badges", translator: translator, scheme: scheme)
                if view.badges.isEmpty {
                    AdminText(
                        text: translator("admin.simulation.child.noBadge"), scheme: scheme,
                        color: .textSecondary)
                }
                ForEach(view.badges) { badge in
                    VStack(alignment: .leading, spacing: 0) {
                        AdminText(text: badge.code, scheme: scheme)
                        if let date = badge.awardedAt {
                            AdminNote(text: OverlearnFormat.dateTime(date, locale), scheme: scheme)
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }
}
