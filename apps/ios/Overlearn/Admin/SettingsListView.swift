import OverlearnKit
import SwiftUI

/**
 LES RÉGLAGES DU PRODUIT — port de `app/admin/reglages`.

 L'écran ne connaît aucun réglage : la base décrit chaque champ, ses bornes et son groupe.
 Chacun s'enregistre seul, et son message se lit sous lui.
 */
struct SettingsListView: View {
    let translations: TranslationStore
    let open: (AdminEntry) -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var store: ProductSettingsStore

    init(
        staff: StaffStore, translations: TranslationStore, open: @escaping (AdminEntry) -> Void
    ) {
        self.translations = translations
        self.open = open
        _store = State(initialValue: ProductSettingsStore(staff: staff))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.settings.title", translator: translator, scheme: scheme,
            identifier: "ecran-reglages", introKey: "admin.settings.intro",
            messageTick: store.state.messageTick, messageAnchor: store.touched
        ) {
            if store.touched == nil { messages }
            ForEach(store.groups) { group in
                TokenCard(scheme: scheme) {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stackLg) {
                        SectionTitle(
                            title: translator.ifWritten("admin.settings.group.\(group.id)")
                                ?? group.id,
                            translator: translator, scheme: scheme)
                        ForEach(group.settings) { row($0) }
                    }
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .refreshable { await store.load() }
        .task { await store.load() }
    }

    private var messages: some View {
        ScreenMessages(
            state: store.state, formMessageKey: store.form.messageKey, translator: translator,
            scheme: scheme
        ) { Task { await store.load() } }
    }

    private func row(_ setting: ProductSetting) -> some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
            AdminText(text: setting.key, scheme: scheme)
                .accessibilityAddTraits(.isHeader)
            if let description = setting.description, !description.isEmpty {
                AdminNote(text: description, scheme: scheme)
            }
            if store.touched == setting.key { messages }
            if setting.isEditable {
                field(setting).disabled(store.state.isWorking)
                let canSave = store.form.isDirty(setting.key) && !store.state.isWorking
                Button {
                    closeKeyboard()
                    Task { await store.save(setting) }
                } label: {
                    Text(translator("common.save"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .opacity(canSave ? 1 : 0.6)
                .disabled(!canSave)
                .accessibilityHint(setting.key)
                .accessibilityIdentifier("enregistrer-\(setting.key)")
            } else {
                shown(setting)
            }
        }
        .id(setting.key)
        // « Texte affiché » se répète : le nom du réglage dit duquel il s'agit.
        .accessibilityElement(children: .contain)
        .accessibilityLabel(setting.key)
        .accessibilityIdentifier("reglage-\(setting.key)")
    }

    // ------------------------------------------------------------- les champs

    @ViewBuilder private func field(_ setting: ProductSetting) -> some View {
        switch setting.kind {
        case .flag:
            let isOn = store.form.isChecked(setting.key)
            StaffCheckbox(
                titleKey: isOn ? "admin.settings.bool.on" : "admin.settings.bool.off",
                field: setting.key, form: $store.form, translator: translator, scheme: scheme)
        case .choice:
            StaffPicker(
                titleKey: "admin.strings.value", field: setting.key, form: $store.form,
                options: setting.options.map { ($0, $0) }, translator: translator, scheme: scheme)
        case .roles:
            roles(setting)
        case .email:
            StaffField(
                titleKey: "common.email", field: setting.key, form: $store.form,
                translator: translator, scheme: scheme,
                hint: translator("admin.settings.email.hint"), isProse: false,
                keyboard: .emailAddress)
        default:
            StaffField(
                titleKey: "admin.strings.value", field: setting.key, form: $store.form,
                translator: translator, scheme: scheme, hint: bounds(setting), isProse: false,
                keyboard: setting.kind == .integer ? .numbersAndPunctuation : .default)
        }
    }

    private func bounds(_ setting: ProductSetting) -> String? {
        guard let minimum = setting.minimum, let maximum = setting.maximum else { return nil }
        return translator(
            "admin.settings.bounds",
            ["min": .number(Double(minimum)), "max": .number(Double(maximum))])
    }

    @ViewBuilder private func roles(_ setting: ProductSetting) -> some View {
        AdminNote(text: translator("admin.settings.role.adminLocked"), scheme: scheme)
        ForEach(setting.offeredRoles, id: \.self) { role in
            TokenCheckbox(
                title: translator.ifWritten("admin.settings.role.\(role)")
                    ?? translator.role(role),
                isOn: Binding(
                    get: { ProductSetting.roles(store.form[setting.key]).contains(role) },
                    set: {
                        store.form[setting.key] = ProductSetting.toggling(
                            role, $0, in: store.form[setting.key])
                    }),
                translator: translator, scheme: scheme,
                identifier: "case-\(setting.key)-\(role)")
        }
    }

    /// Une valeur qui ne se change pas ici, et pourquoi.
    @ViewBuilder private func shown(_ setting: ProductSetting) -> some View {
        AdminText(
            text: setting.kind == .media && setting.shown.isEmpty
                ? translator("admin.site.hero.none") : setting.shown,
            scheme: scheme)
        if setting.isReadOnly {
            AdminNote(text: translator("admin.settings.readonly"), scheme: scheme)
        } else if setting.kind == .media {
            // Une image se choisit là où on les voit.
            AdminLink(
                title: translator("admin.nav.site"), entry: .site, scheme: scheme,
                identifier: "lien-site", open: open)
        }
    }
}
