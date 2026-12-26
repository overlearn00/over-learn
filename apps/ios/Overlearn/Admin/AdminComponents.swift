import OverlearnKit
import SwiftUI
import UIKit

/**
 LES BRIQUES D'ÉCRAN DE L'ADMINISTRATION (ADR 0092).

 Port de `components/admin-nav.tsx`, `admin-table.tsx` et des formulaires du
 site. Leur mode d'emploi est dans `docs/admin-natif-briques.md` ; les données et
 les règles d'affichage sont dans `OverlearnKit/Staff`.
 */

/// Un paragraphe de texte courant, dans la couleur demandée.
struct AdminText: View {
    let text: String
    let scheme: ColorScheme
    var color: OverLearnTheme.ColorToken = .textPrimary
    var size: OverLearnTextSize = OverLearnTypography.textBody

    var body: some View {
        Text(text)
            .font(.overlearnBody(size))
            .foregroundStyle(OverLearnTheme.color(color, scheme))
            .overlearnLeading(OverLearnTypography.leadingBody, size: size)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// L'étiquette d'un statut. Mêmes tons que `StatusPill` : le texte porte le
/// sens, la couleur ne fait que l'accompagner.
struct StatusTag: View {
    let status: ContentStatus
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        let (foreground, background) = tones
        TokenChip(
            text: translator(status.labelKey), scheme: scheme, foreground: foreground,
            background: background
        )
        .accessibilityIdentifier("statut-\(status.rawValue)")
    }

    private var tones: (OverLearnTheme.ColorToken, OverLearnTheme.ColorToken) {
        switch status {
        case .published: return (.feedbackSuccessFg, .feedbackSuccessBg)
        case .review: return (.feedbackWarningFg, .feedbackWarningBg)
        case .archived: return (.textSecondary, .surfaceSunken)
        case .draft: return (.feedbackInfoFg, .feedbackInfoBg)
        }
    }
}

/// Un lien vers une entrée du menu.
struct AdminLink: View {
    let title: String
    let entry: AdminEntry
    let scheme: ColorScheme
    /// Le geste qui fait avancer l'écran. Un seul par écran.
    var isAccent = false
    let identifier: String
    let open: (AdminEntry) -> Void

    var body: some View {
        Button { open(entry) } label: { Text(title) }
            .buttonStyle(
                isAccent
                    ? AnyButtonStyle(AccentButtonStyle(scheme: scheme))
                    : AnyButtonStyle(SecondaryButtonStyle(scheme: scheme))
            )
            .accessibilityIdentifier(identifier)
    }
}

/// Une phrase d'aide ou un détail, plus discret que le texte courant.
struct AdminNote: View {
    let text: String
    let scheme: ColorScheme
    var identifier: String?

    var body: some View {
        AdminText(
            text: text, scheme: scheme, color: .textSecondary,
            size: OverLearnTypography.textBodySmall
        )
        .accessibilityIdentifier(identifier ?? "")
    }
}

extension Translator {
    /// Une action que cette version ne connaît pas reste une phrase, jamais une clé.
    func action(_ entry: AuditEntry) -> String {
        ifWritten(entry.actionKey) ?? self("admin.journal.action.unknown")
    }
}

/**
 LES BOUTONS DE STATUT D'UN CONTENU (A2 à A5).

 Le motif de refus vient de la base, pas d'une copie de la règle : quand il
 existe, le bouton « Publier » est inactif et la raison est écrite dessous.
 */
struct TransitionButtons: View {
    let status: ContentStatus
    let role: StaffRole
    let settings: WorkflowSettings
    /// `content_publish_check` : le motif, ou `nil` si rien n'empêche.
    let publishBlocker: String?
    let isWorking: Bool
    let translator: Translator
    let scheme: ColorScheme
    let change: (ContentStatus) -> Void

    @State private var toConfirm: TransitionAction?

    private var actions: [TransitionAction] {
        settings.transitions(from: status, role: role).map {
            TransitionAction(from: status, to: $0)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
            ForEach(actions, id: \.target) { action in
                button(action)
            }
            if let publishBlocker, actions.contains(where: { $0.target == .published }) {
                AdminText(
                    text: translator("admin.blocked", ["reason": .text(publishBlocker)]),
                    scheme: scheme, color: .textSecondary,
                    size: OverLearnTypography.textBodySmall
                )
                .accessibilityIdentifier("motif-non-publiable")
            }
        }
        .confirmDestructive(
            item: $toConfirm, translator: translator,
            title: { translator($0.labelKey) }, message: nil
        ) { change($0.target) }
    }

    @ViewBuilder private func button(_ action: TransitionAction) -> some View {
        let blocked = action.target == .published && publishBlocker != nil
        Button {
            if action.isDestructive { toConfirm = action } else { change(action.target) }
        } label: {
            Text(translator(action.labelKey))
        }
        .buttonStyle(
            action.isDestructive
                ? AnyButtonStyle(DangerButtonStyle(scheme: scheme))
                : AnyButtonStyle(SecondaryButtonStyle(scheme: scheme))
        )
        .opacity(blocked ? 0.6 : 1)
        .disabled(isWorking || blocked)
        .accessibilityIdentifier("statut-vers-\(action.target.rawValue)")
    }
}

extension View {
    /**
     CONFIRMER UN GESTE QUI RETIRE QUELQUE CHOSE.

     Une `alert` et non une `confirmationDialog`, pour la raison écrite dans
     `SettingsViews` : sur iOS 26, la seconde ne montre pas son bouton
     d'annulation. Le bouton de la boîte reprend le texte du geste.
     */
    func confirmDestructive<Item>(
        item: Binding<Item?>, translator: Translator, title: @escaping (Item) -> String,
        message: String?, confirm: @escaping (Item) -> Void
    ) -> some View {
        alert(
            item.wrappedValue.map(title) ?? "",
            isPresented: Binding(
                get: { item.wrappedValue != nil },
                set: { if !$0 { item.wrappedValue = nil } }),
            presenting: item.wrappedValue
        ) { value in
            Button(title(value), role: .destructive) { confirm(value) }
                .accessibilityIdentifier("confirmer-geste")
            Button(translator("common.cancel"), role: .cancel) {}
                .accessibilityIdentifier("annuler-geste")
        } message: { _ in
            if let message { Text(message) }
        }
    }
}

/// Le choix de la langue d'édition, et ce qu'il faut savoir de celle-ci.
struct EditLanguagePicker: View {
    let selection: Binding<EditLanguage>
    /// La langue choisie est-elle vide pour ce contenu ?
    let isEmpty: Bool
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        TokenPicker(
            titleKey: "admin.lang.legend",
            selection: Binding(
                get: { selection.wrappedValue.rawValue },
                set: { selection.wrappedValue = EditLanguage(rawValue: $0) ?? .fr }),
            options: EditLanguage.allCases.map { ($0.rawValue, translator($0.labelKey)) },
            translator: translator, scheme: scheme, hint: hint, identifier: "choix-langue-edition")
    }

    private var hint: String? {
        if selection.wrappedValue.isRequired { return translator("admin.lang.frRequired") }
        return isEmpty ? translator("admin.lang.missing") : nil
    }
}

/// Un champ de formulaire, son aide et son reproche.
struct StaffField: View {
    let titleKey: String
    /// Une étiquette composée de deux textes, déjà traduite.
    var title: String?
    var titleVars: MessageVars?
    let field: String
    let form: Binding<StaffForm>
    let translator: Translator
    let scheme: ColorScheme
    /// La phrase d'aide, déjà traduite.
    var hint: String?
    var lines = 1
    /// Faux pour un identifiant : ni majuscule automatique, ni correcteur.
    var isProse = true
    var keyboard: UIKeyboardType = .default

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
            TokenField(
                titleKey: titleKey, title: title, titleVars: titleVars, text: form.field(field),
                translator: translator, scheme: scheme, keyboard: keyboard,
                capitalisation: isProse ? .sentences : .never, lines: lines, corrects: isProse,
                identifier: "champ-\(field)")
            if let hint {
                AdminText(
                    text: hint, scheme: scheme, color: .textSecondary,
                    size: OverLearnTypography.textMeta)
            }
            FieldReproach(field: field, form: form.wrappedValue, translator: translator, scheme: scheme)
        }
    }
}

/// Une liste déroulante de formulaire, son aide et son reproche.
struct StaffPicker: View {
    let titleKey: String
    var titleVars: MessageVars?
    let field: String
    let form: Binding<StaffForm>
    let options: [(value: String, label: String)]
    let translator: Translator
    let scheme: ColorScheme
    var hint: String?

    /// Une valeur absente des options (matière fermée depuis, texte au-delà du
    /// plafond) reste choisie et visible, au lieu d'une ligne blanche.
    private var known: [(value: String, label: String)] {
        let chosen = form.wrappedValue[field]
        guard !chosen.isEmpty, !options.contains(where: { $0.value == chosen }) else {
            return options
        }
        return options + [(chosen, chosen)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
            TokenPicker(
                titleKey: titleKey, titleVars: titleVars, selection: form.field(field),
                options: known, translator: translator, scheme: scheme, hint: hint,
                identifier: "choix-\(field)")
            FieldReproach(field: field, form: form.wrappedValue, translator: translator, scheme: scheme)
        }
    }
}

/// Une case à cocher de formulaire, et son aide.
struct StaffCheckbox: View {
    let titleKey: String
    let field: String
    let form: Binding<StaffForm>
    let translator: Translator
    let scheme: ColorScheme
    var hint: String?

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
            TokenCheckbox(
                titleKey: titleKey,
                isOn: Binding(
                    get: { form.wrappedValue.isChecked(field) },
                    set: { form.wrappedValue[field] = ReferenceField.checked($0) }),
                translator: translator, scheme: scheme, identifier: "case-\(field)")
            if let hint {
                AdminText(
                    text: hint, scheme: scheme, color: .textSecondary,
                    size: OverLearnTypography.textMeta)
            }
        }
    }
}

/// Une colonne des tableaux du site : son nom, et sa valeur.
struct AdminColumn: View {
    let title: String
    let value: String
    let scheme: ColorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AdminText(
                text: title, scheme: scheme, color: .textSecondary,
                size: OverLearnTypography.textMeta)
            AdminText(text: value, scheme: scheme, size: OverLearnTypography.textBodySmall)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Le succès, puis l'échec, en haut de chaque écran du lot A3.
struct ScreenMessages: View {
    let state: ScreenState
    /// Le reproche du formulaire passe avant l'échec de l'écran.
    var formMessageKey: String?
    let translator: Translator
    let scheme: ColorScheme
    let retry: () -> Void

    var body: some View {
        StatusMessage(
            key: state.noticeKey, vars: state.noticeVars,
            tone: state.isCaution ? .warning : .success, translator: translator, scheme: scheme,
            identifier: "message-succes")
        StatusMessage(
            key: formMessageKey ?? state.failure?.key, tone: .error, translator: translator,
            scheme: scheme, identifier: "message-erreur",
            retry: formMessageKey == nil && (state.failure?.isOffline == true || !state.hasLoaded)
                ? retry : nil)
        if !state.hasLoaded, state.failure == nil {
            ProgressView()
                .frame(maxWidth: .infinity)
                .accessibilityLabel(translator("common.loading"))
        }
    }
}

/// La saisie se ferme AVANT d'enregistrer. Un champ resté actif reprenait la main
/// une fois l'enregistrement fini, et ramenait la page à lui : « enregistré » se
/// disait en haut, hors de vue.
@MainActor
func closeKeyboard() {
    UIApplication.shared.sendAction(
        #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

struct FieldReproach: View {
    let field: String
    let form: StaffForm
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        if let errorKey = form.fieldErrors[field] {
            AdminText(
                text: translator(errorKey), scheme: scheme, color: .feedbackErrorFg,
                size: OverLearnTypography.textBodySmall
            )
            .accessibilityIdentifier("reproche-\(field)")
        }
    }
}

extension Binding where Value == StaffForm {
    /// Un champ du formulaire, pour les briques qui éditent une chaîne.
    @MainActor func field(_ name: String) -> Binding<String> {
        Binding<String>(
            get: { wrappedValue[name] },
            set: { if $0 != wrappedValue[name] { wrappedValue[name] = $0 } })
    }
}

/**
 LA DATE DE MISE EN LIGNE, à l'heure du COMPTE.

 Une case et un sélecteur, parce que « pas de date » est une vraie réponse : le
 sélecteur du système n'a pas d'état vide. L'aide nomme le fuseau.
 */
struct PublishAtField: View {
    let form: Binding<StaffForm>
    let timeZone: String
    let translator: Translator
    let scheme: ColorScheme

    private var typed: Binding<String> { form.field(PublishAt.field) }

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
            TokenCheckbox(
                titleKey: "admin.content.publishAt",
                isOn: Binding(
                    get: { !typed.wrappedValue.isEmpty },
                    // Le point de départ du sélecteur, que la personne règle.
                    set: {
                        typed.wrappedValue =
                            $0 ? PublishAt.typed(from: Date(), timeZone: timeZone) : ""
                    }),
                translator: translator, scheme: scheme, identifier: "case-date-de-mise-en-ligne")
            if !typed.wrappedValue.isEmpty {
                DatePicker(
                    translator("admin.content.publishAt"),
                    selection: Binding(
                        get: {
                            PublishAt.date(from: typed.wrappedValue, timeZone: timeZone) ?? Date()
                        },
                        set: { typed.wrappedValue = PublishAt.typed(from: $0, timeZone: timeZone) })
                )
                .labelsHidden()
                .frame(minHeight: OverLearnSize.touchTarget)
                .environment(\.timeZone, PublishAt.calendar(timeZone).timeZone)
                .environment(\.calendar, PublishAt.calendar(timeZone))
                .environment(\.locale, translator.locale.foundation)
                .accessibilityIdentifier("date-de-mise-en-ligne")
            }
            AdminText(
                text: translator("admin.content.publishAt.hint", ["zone": .text(timeZone)]),
                scheme: scheme, color: .textSecondary, size: OverLearnTypography.textMeta)
        }
    }
}

/// Un geste irréversible : le bouton, puis la confirmation qui dit sur quoi il porte.
struct DangerConfirmation: View {
    let titleKey: String
    /// Ce qu'il faut savoir avant de confirmer, déjà traduit.
    var message: String?
    let isEnabled: Bool
    let identifier: String
    let translator: Translator
    let scheme: ColorScheme
    let confirm: () -> Void

    @State private var toConfirm: Bool?

    var body: some View {
        Button { toConfirm = true } label: { Text(translator(titleKey)) }
            .buttonStyle(DangerButtonStyle(scheme: scheme))
            .disabled(!isEnabled)
            .accessibilityIdentifier(identifier)
            .confirmDestructive(
                item: $toConfirm, translator: translator,
                title: { _ in translator(titleKey) }, message: message
            ) { _ in confirm() }
    }
}

/// Supprimer, ou la raison pour laquelle la base refuserait.
struct DeleteButton: View {
    var titleKey = "admin.action.delete"
    /// Ce qu'il faut savoir avant de confirmer, déjà traduit.
    var message: String?
    let blocker: String?
    let isWorking: Bool
    let translator: Translator
    let scheme: ColorScheme
    let delete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
            DangerConfirmation(
                titleKey: titleKey, message: message, isEnabled: !isWorking && blocker == nil,
                identifier: "bouton-supprimer", translator: translator, scheme: scheme,
                confirm: delete)
            if let blocker {
                AdminText(
                    text: translator("admin.delete.blocked", ["reason": .text(blocker)]),
                    scheme: scheme, color: .textSecondary,
                    size: OverLearnTypography.textBodySmall
                )
                .accessibilityIdentifier("motif-non-supprimable")
            }
        }
    }
}

/// Le pied d'une liste : combien de lignes, et si le plafond en cache d'autres.
struct ListFooter: View {
    let shown: Int
    let query: AdminListQuery
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        AdminText(
            text: query.isTruncated(shown: shown)
                ? translator("admin.table.truncated", ["shown": .number(Double(shown))])
                : translator("admin.table.rows", ["count": .number(Double(shown))]),
            scheme: scheme, color: .textSecondary, size: OverLearnTypography.textMeta
        )
        .accessibilityIdentifier("pied-de-liste")
    }
}

/// Un filtre par matière ou par niveau, « Tous » compris.
struct CodeFilter: View {
    let titleKey: String
    let selection: Binding<String?>
    let options: [(value: String, label: String)]
    let translator: Translator
    let scheme: ColorScheme
    let identifier: String

    var body: some View {
        TokenPicker(
            titleKey: titleKey,
            selection: Binding(
                get: { selection.wrappedValue ?? "" },
                set: { selection.wrappedValue = $0.isEmpty ? nil : $0 }),
            options: [("", translator("admin.filter.any"))] + options,
            translator: translator, scheme: scheme, identifier: identifier)
    }
}

/// Le filtre de statut des listes, « Tous » compris.
struct StatusFilter: View {
    let filters: Binding<ContentFilters>
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        TokenPicker(
            titleKey: "admin.filter.status",
            selection: Binding(
                get: { filters.wrappedValue.status?.rawValue ?? "" },
                set: { filters.wrappedValue.status = ContentStatus(rawValue: $0) }),
            options: [("", translator("admin.filter.any"))]
                + ContentStatus.allCases.map { ($0.rawValue, translator($0.labelKey)) },
            translator: translator, scheme: scheme, identifier: "filtre-statut")
    }
}
