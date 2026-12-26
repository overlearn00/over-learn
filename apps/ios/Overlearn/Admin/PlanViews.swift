import OverlearnKit
import SwiftUI

/**
 LES FORMULES D'ABONNEMENT — port de `app/admin/formules`.

 La gestion des prix par l'équipe, jamais un achat : ces écrans ne s'atteignent que par le
 menu de l'administration.
 */
struct PlansView: View {
    let translations: TranslationStore
    let go: (AdminRoute) -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var store: PlanListStore

    init(staff: StaffStore, translations: TranslationStore, go: @escaping (AdminRoute) -> Void) {
        self.translations = translations
        self.go = go
        _store = State(initialValue: PlanListStore(staff: staff))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.plans.title", translator: translator, scheme: scheme,
            identifier: "liste-plan", introKey: "admin.plans.intro",
            messageTick: store.state.messageTick
        ) {
            ScreenMessages(state: store.state, translator: translator, scheme: scheme) {
                Task { await store.load() }
            }
            Button { go(.plan(id: nil)) } label: { Text(translator("admin.plans.new")) }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-creer")
            if !store.hasSite { SiteAddressMissing(translator: translator, scheme: scheme) }
            if store.stripe?.isConfigured == false {
                StatusMessage(
                    key: "admin.plans.stripe.off", tone: .info, translator: translator,
                    scheme: scheme, identifier: "stripe-absent")
            }
            if store.state.hasLoaded, store.plans.isEmpty {
                AdminText(
                    text: translator("admin.plans.empty"), scheme: scheme, color: .textSecondary
                )
                .accessibilityIdentifier("liste-vide")
            }
            ForEach(store.plans) { plan in
                PlanRow(
                    plan: plan, store: store, translator: translator, scheme: scheme
                ) { go(.plan(id: plan.id)) }
            }
        }
        .refreshable { await store.load() }
        .task { await store.load() }
    }
}

private struct PlanRow: View {
    let plan: SubscriptionPlan
    let store: PlanListStore
    let translator: Translator
    let scheme: ColorScheme
    let edit: () -> Void

    private var isWorking: Bool { store.state.isWorking }

    var body: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                VStack(alignment: .leading, spacing: 0) {
                    SectionTitle(
                        title: plan.title, translator: translator, scheme: scheme)
                    AdminNote(text: plan.code, scheme: scheme)
                }
                states
                AdminText(
                    text: plan.price(translator.locale).map {
                        translator(plan.interval.priceKey, ["price": .text($0)])
                    } ?? translator("admin.plans.amount.none"), scheme: scheme
                )
                .accessibilityIdentifier("prix-\(plan.id)")
                AdminNote(
                    text: plan.stripePriceId.map {
                        translator("admin.plans.stripe.current", ["price": .text($0)])
                    } ?? translator("admin.plans.stripe.none"), scheme: scheme)
                gestures
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ligne-\(plan.id)")
    }

    /// Chaque état en mots : jamais la couleur seule.
    @ViewBuilder private var states: some View {
        if plan.isActive {
            chip("admin.plans.state.active", .feedbackSuccessFg, .feedbackSuccessBg, "vente")
        } else {
            chip("admin.plans.state.inactive", .textSecondary, .surfaceSunken, "vente")
        }
        if plan.isDemo == true {
            chip("admin.plans.state.demo", .textSecondary, .surfaceSunken, "demo")
        }
        if let stripe = store.stripe {
            if let key = stripe[plan.code].labelKey {
                switch stripe[plan.code] {
                case .synced: chip(key, .feedbackSuccessFg, .feedbackSuccessBg, "stripe")
                case .unsynced: chip(key, .feedbackWarningFg, .feedbackWarningBg, "stripe")
                default: chip(key, .textSecondary, .surfaceSunken, "stripe")
                }
            }
        } else {
            chip("common.loading", .textSecondary, .surfaceSunken, "stripe")
        }
    }

    private func chip(
        _ key: String, _ foreground: OverLearnTheme.ColorToken,
        _ background: OverLearnTheme.ColorToken, _ name: String
    ) -> some View {
        TokenChip(
            text: translator(key), scheme: scheme, foreground: foreground, background: background
        )
        .accessibilityIdentifier("etat-\(name)-\(plan.id)")
    }

    @ViewBuilder private var gestures: some View {
        button("admin.action.edit", "modifier", edit)
        button(plan.isActive ? "admin.plans.deactivate" : "admin.plans.activate", "vendre") {
            Task { await store.setActive(!plan.isActive, plan) }
        }
        // Tant qu'elle n'est pas resynchronisée, son paiement est refusé.
        if store.canResync(plan) {
            button("admin.plans.resync", "resynchroniser") { Task { await store.resync(plan) } }
        }
        if plan.id != store.plans.first?.id {
            button("admin.plans.up", "monter") { Task { await store.move(plan, up: true) } }
        }
        if plan.id != store.plans.last?.id {
            button("admin.plans.down", "descendre") { Task { await store.move(plan, up: false) } }
        }
        // Le motif n'a pas pu être lu : pas de bouton qui promettrait.
        if let blockers = store.blockers {
            DeleteButton(
                message: plan.title, blocker: blockers[plan.id], isWorking: isWorking,
                translator: translator, scheme: scheme
            ) { Task { await store.delete(plan) } }
        }
    }

    private func button(
        _ key: String, _ name: String, _ action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { Text(translator(key)) }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .disabled(isWorking)
            // « Monter » seul ne dit pas quoi à VoiceOver.
            .accessibilityHint(plan.title)
            .accessibilityIdentifier("\(name)-\(plan.id)")
    }
}

/// CRÉER OU CORRIGER UNE FORMULE. Enregistrée, la liste revient et dit ce que Stripe en a
/// fait.
struct PlanEditorView: View {
    let translations: TranslationStore
    let close: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var editor: PlanEditor

    init(
        id: String?, staff: StaffStore, translations: TranslationStore,
        close: @escaping () -> Void
    ) {
        self.translations = translations
        self.close = close
        _editor = State(
            initialValue: PlanEditor(
                id: id, locale: translations.translator.locale, staff: staff))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.plans.new",
            title: editor.plan.map {
                translator("admin.plans.edit", ["name": .text($0.title)])
            },
            translator: translator, scheme: scheme, identifier: "edition-plan",
            messageTick: editor.state.messageTick
        ) {
            ScreenMessages(
                state: editor.state, formMessageKey: editor.form.messageKey,
                translator: translator, scheme: scheme
            ) { Task { await editor.load() } }
            if editor.state.hasLoaded {
                Group { fields }.disabled(editor.state.isWorking)
                Button {
                    closeKeyboard()
                    Task { await editor.save() }
                } label: {
                    Text(translator("admin.plans.save"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .disabled(editor.state.isWorking)
                .accessibilityIdentifier("bouton-enregistrer")
                Button {
                    editor.revert()
                    close()
                } label: {
                    Text(translator("common.cancel"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(editor.state.isWorking)
                .accessibilityIdentifier("bouton-annuler-saisie")
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .task { await editor.load() }
        .onChange(of: editor.isDone) { _, isDone in if isDone { close() } }
    }

    @ViewBuilder private var fields: some View {
        field(
            "admin.plans.field.code", PlanForm.code,
            hint: translator("admin.plans.field.code.hint"), isProse: false)
        field("admin.plans.field.name.fr", PlanForm.name(.fr))
        field("admin.plans.field.name.en", PlanForm.name(.en))
        field(
            "admin.plans.field.features.fr", PlanForm.features(.fr),
            hint: translator("admin.plans.field.features.hint"), lines: 3)
        field("admin.plans.field.features.en", PlanForm.features(.en), lines: 3)
        field(
            "admin.plans.field.amount", PlanForm.amount,
            hint: translator("admin.plans.field.amount.hint"), isProse: false,
            keyboard: .numbersAndPunctuation)
        picker(
            "admin.plans.field.currency", PlanForm.currency,
            [(SubscriptionPlan.currency, SubscriptionPlan.currency)])
        picker(
            "admin.plans.field.interval", PlanForm.interval,
            BillingInterval.allCases.map { ($0.rawValue, translator($0.labelKey)) })
        field(
            "admin.plans.field.trial", PlanForm.trialDays,
            hint: translator("admin.plans.field.trial.hint"), isProse: false,
            keyboard: .numbersAndPunctuation)
        field(
            "admin.plans.field.lookup", PlanForm.lookupKey,
            hint: translator("admin.plans.field.lookup.hint"), isProse: false)
        StaffCheckbox(
            titleKey: "admin.plans.field.active", field: PlanForm.isActive, form: $editor.form,
            translator: translator, scheme: scheme)
    }

    private func field(
        _ titleKey: String, _ name: String, hint: String? = nil, lines: Int = 1,
        isProse: Bool = true, keyboard: UIKeyboardType = .default
    ) -> some View {
        StaffField(
            titleKey: titleKey, field: name, form: $editor.form, translator: translator,
            scheme: scheme, hint: hint, lines: lines, isProse: isProse,
            keyboard: keyboard)
    }

    private func picker(
        _ titleKey: String, _ name: String, _ options: [(value: String, label: String)]
    ) -> some View {
        StaffPicker(
            titleKey: titleKey, field: name, form: $editor.form, options: options,
            translator: translator, scheme: scheme)
    }
}
