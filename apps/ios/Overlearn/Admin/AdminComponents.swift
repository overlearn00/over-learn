import OverlearnKit
import SwiftUI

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

/**
 UN LIEN VERS UNE ENTRÉE DU MENU, OU L'AVEU QU'ELLE N'EST PAS LÀ.

 Tant que l'entrée n'est pas dans `AdminEntry.available`, ce n'est pas un bouton
 grisé mais du texte : rien à toucher, et VoiceOver lit la raison avec le nom.
 */
struct AdminLink: View {
    let title: String
    let entry: AdminEntry
    let translator: Translator
    let scheme: ColorScheme
    /// Le geste qui fait avancer l'écran. Un seul par écran.
    var isAccent = false
    let identifier: String
    let open: (AdminEntry) -> Void

    var body: some View {
        if entry.isAvailable {
            Button { open(entry) } label: { Text(title) }
                .buttonStyle(
                    isAccent
                        ? AnyButtonStyle(AccentButtonStyle(scheme: scheme))
                        : AnyButtonStyle(SecondaryButtonStyle(scheme: scheme))
                )
                .accessibilityIdentifier(identifier)
        } else {
            VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                AdminText(text: title, scheme: scheme)
                NotYetNote(translator: translator, scheme: scheme)
            }
            .frame(minHeight: OverLearnSize.touchTarget)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(identifier)
        }
    }
}

struct NotYetNote: View {
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        AdminText(
            text: translator("admin.nav.notYet"), scheme: scheme, color: .textMuted,
            size: OverLearnTypography.textMeta)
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
        VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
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

/// Un champ de formulaire et son reproche, lu avec lui.
struct StaffField: View {
    let titleKey: String
    let field: String
    let form: Binding<StaffForm>
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
            TokenField(
                titleKey: titleKey,
                text: Binding(
                    get: { form.wrappedValue[field] }, set: { form.wrappedValue[field] = $0 }),
                translator: translator, scheme: scheme, capitalisation: .sentences, identifier: "champ-\(field)")
            if let errorKey = form.wrappedValue.fieldErrors[field] {
                AdminText(
                    text: translator(errorKey), scheme: scheme, color: .feedbackErrorFg,
                    size: OverLearnTypography.textBodySmall
                )
                .accessibilityIdentifier("reproche-\(field)")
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
