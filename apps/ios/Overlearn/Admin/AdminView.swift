import OverlearnKit
import SwiftUI

/**
 LE CÔTÉ ÉQUIPE DE L'APPLICATION (ADR 0092).

 Deux états, choisis par `ParentRoute` : la porte du second facteur, puis
 l'administration. Le modèle vit ICI, au-dessus des deux : « second facteur
 retiré » doit se lire sur l'écran qui suit le retrait.
 */
struct StaffFlowView: View {
    /// `nil` : la session n'a pas présenté de second facteur.
    let verifiedRole: StaffRole?
    let user: OverlearnUser
    let session: AccountSession
    let translations: TranslationStore
    let store: ParentStore
    let makeStaffStore: () -> StaffStore?
    let openFamily: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var staff: StaffStore?

    var body: some View {
        Group {
            if let staff {
                if let verifiedRole {
                    AdminView(
                        role: verifiedRole, user: user, session: session,
                        translations: translations, store: store, staff: staff,
                        openFamily: openFamily)
                } else {
                    gate(staff)
                }
            } else {
                LoadingView(translator: translations.translator, scheme: scheme)
            }
        }
        .onAppear { if staff == nil { staff = makeStaffStore() } }
    }

    private func gate(_ staff: StaffStore) -> some View {
        SecondFactorView(
            store: staff.secondFactor, role: store.account?.staff, noticeKey: staff.noticeKey,
            translations: translations
        ) {
            staff.announce("admin.mfa.verified")
            await store.loadRoute()
            // La base ne voit pas (encore) la session vérifiée : l'écran se
            // relit, au lieu de rester sur son indicateur d'attente.
            if store.route.verifiedRole == nil { await staff.secondFactor.load() }
        } removed: {
            await store.loadRoute()
        }
        .safeAreaInset(edge: .bottom) {
            // Les deux sorties du site : l'espace parent, et la déconnexion. Un
            // téléphone perdu ne doit pas enfermer un parent sur cet écran.
            VStack(spacing: OverLearnSpace.stackXs) {
                StaffExits(
                    session: session, translator: translations.translator, scheme: scheme,
                    store: store, openFamily: openFamily)
            }
            .padding(OverLearnSpace.pageGutter)
            .frame(maxWidth: OverLearnComponent.formMeasure)
            .frame(maxWidth: .infinity)
            .background(OverLearnTheme.color(OverLearnComponent.bubbleBg, scheme))
        }
    }
}

/// « Espace parent » et « Se déconnecter » : le menu de compte du site.
struct StaffExits: View {
    let session: AccountSession
    let translator: Translator
    let scheme: ColorScheme
    let store: ParentStore
    let openFamily: () -> Void

    var body: some View {
        Button(action: openFamily) {
            NavigationLabel(key: "nav.parentArea", icone: "home", translator: translator)
        }
        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
        .accessibilityIdentifier("bouton-espace-parent")
        Button {
            Task { await store.signOut(session) }
        } label: {
            NavigationLabel(key: "common.signOut", icone: "signOut", translator: translator)
        }
        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
        .disabled(session.isWorking)
        .accessibilityIdentifier("bouton-deconnexion")
    }
}

/**
 LA COQUILLE : le menu à côté de l'écran sur iPad, derrière lui sur iPhone.

 `NavigationSplitView` fait les deux avec un seul code. Sur iPhone on arrive sur
 l'écran, pas sur le menu, et le bouton de retour y mène.
 */
struct AdminView: View {
    let role: StaffRole
    let user: OverlearnUser
    let session: AccountSession
    let translations: TranslationStore
    let store: ParentStore
    let staff: StaffStore
    let openFamily: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var entry: AdminEntry
    @State private var column: NavigationSplitViewColumn = .detail

    init(
        role: StaffRole, user: OverlearnUser, session: AccountSession,
        translations: TranslationStore, store: ParentStore, staff: StaffStore,
        openFamily: @escaping () -> Void
    ) {
        self.role = role
        self.user = user
        self.session = session
        self.translations = translations
        self.store = store
        self.staff = staff
        self.openFamily = openFamily
        _entry = State(initialValue: AdminMenuGroup.landing(for: role))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        NavigationSplitView(preferredCompactColumn: $column) {
            AdminMenuView(
                role: role, email: user.email, current: entry, session: session, store: store,
                translator: translator, scheme: scheme, openFamily: openFamily, open: open
            )
            .pageBackground(scheme)
            .navigationTitle(translator("admin.title"))
            .navigationBarTitleDisplayMode(.inline)
        } detail: {
            NavigationStack {
                destination
                    .pageBackground(scheme)
            }
        }
        .tint(OverLearnTheme.color(.textLink, scheme))
    }

    /// CE QU'UN LOT SUIVANT AJOUTE : un cas ici, et son entrée dans
    /// `AdminEntry.available`.
    @ViewBuilder private var destination: some View {
        switch entry {
        case .home:
            DashboardView(role: role, staff: staff, translations: translations, open: open)
        case .security:
            SecondFactorView(
                store: staff.secondFactor, role: role, noticeKey: staff.noticeKey,
                translations: translations
            ) {
                // Comme le site : une clé confirmée ramène à l'accueil.
                open(AdminMenuGroup.landing(for: role))
                staff.announce("admin.mfa.verified")
                await staff.secondFactor.load()
            } removed: {
                staff.announce("admin.mfa.removed")
                // Si la clé retirée avait ouvert cette session, la base répond
                // `aal1`, et l'aiguillage ramène à la porte.
                await store.loadRoute()
            }
        default:
            PageScaffold(
                titleKey: entry.labelKey, translator: translator, scheme: scheme,
                identifier: "ecran-pas-encore", introKey: "admin.nav.notYet"
            ) { EmptyView() }
        }
    }

    private func open(_ next: AdminEntry) {
        guard next.isAvailable, next.isVisible(to: role) else { return }
        if next != entry { staff.announce(nil) }
        entry = next
        column = .detail
    }
}

/// Le menu : qui l'on est, les groupes, et les deux sorties.
private struct AdminMenuView: View {
    let role: StaffRole
    let email: String?
    let current: AdminEntry
    let session: AccountSession
    let store: ParentStore
    let translator: Translator
    let scheme: ColorScheme
    let openFamily: () -> Void
    let open: (AdminEntry) -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackLg) {
                identity
                ForEach(AdminMenuGroup.visible(to: role)) { group in
                    VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                        AdminText(
                            text: translator(group.labelKey), scheme: scheme,
                            color: .textSecondary, size: OverLearnTypography.textLabel
                        )
                        .accessibilityAddTraits(.isHeader)
                        ForEach(group.entries) { row($0) }
                    }
                }
                VStack(spacing: OverLearnSpace.stackSm) {
                    StaffExits(
                        session: session, translator: translator, scheme: scheme, store: store,
                        openFamily: openFamily)
                }
            }
            .padding(OverLearnSpace.pageGutter)
        }
        .accessibilityIdentifier("menu-administration")
    }

    private var identity: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                if let email {
                    AdminText(
                        text: email, scheme: scheme, color: .textSecondary,
                        size: OverLearnTypography.textBodySmall)
                }
                AdminText(
                    text: translator("admin.role.label"), scheme: scheme, color: .textSecondary,
                    size: OverLearnTypography.textLabel)
                TokenChip(
                    text: translator(role.labelKey), scheme: scheme,
                    foreground: OverLearnComponent.chipFg, background: OverLearnComponent.chipBg
                )
                .accessibilityIdentifier("role-equipe")
                // Ce menu ne s'ouvre qu'en `aal2` : la pastille dit sur quoi
                // repose l'accès, elle n'alerte pas.
                TokenChip(
                    text: translator("admin.mfa.active.title"), scheme: scheme,
                    foreground: .feedbackSuccessFg, background: .feedbackSuccessBg
                )
                .accessibilityIdentifier("etat-second-facteur")
            }
        }
    }

    @ViewBuilder private func row(_ entry: AdminEntry) -> some View {
        let isCurrent = entry == current
        if entry.isAvailable {
            Button { open(entry) } label: { label(entry, isCurrent: isCurrent) }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isCurrent ? .isSelected : [])
                .accessibilityIdentifier("menu-\(entry.rawValue)")
        } else {
            label(entry, isCurrent: false)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("menu-\(entry.rawValue)")
        }
    }

    private func label(_ entry: AdminEntry, isCurrent: Bool) -> some View {
        HStack(spacing: OverLearnSpace.inlineSm) {
            Image(entry.icon)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: OverLearnSize.icon, height: OverLearnSize.icon)
                .foregroundStyle(
                    OverLearnTheme.color(entry.isAvailable ? .textPrimary : .textMuted, scheme)
                )
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                AdminText(
                    text: translator(entry.labelKey), scheme: scheme,
                    color: entry.isAvailable ? .textPrimary : .textMuted)
                if !entry.isAvailable {
                    NotYetNote(translator: translator, scheme: scheme)
                }
            }
        }
        .padding(.horizontal, OverLearnSpace.inlineSm)
        .frame(maxWidth: .infinity, minHeight: OverLearnSize.touchTarget, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: OverLearnShape.radiusControl)
                .fill(OverLearnTheme.color(isCurrent ? .surfaceBrandSubtle : .surfacePage, scheme))
        )
        .contentShape(Rectangle())
    }
}
