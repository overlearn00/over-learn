import OverlearnKit
import SwiftUI

/**
 TOUT CE QUE LIT UN VISITEUR, PAR PAGE — port de `app/admin/site`.

 Aucun bouton corail : l'écran mène ailleurs, il ne fait rien avancer lui-même.
 */
struct SiteView: View {
    let role: StaffRole
    let siteURL: URL?
    let thumbnails: Thumbnails
    let translations: TranslationStore
    let open: (AdminEntry) -> Void
    let edit: (AdminRoute) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL
    @State private var site: SiteStore
    /// La page dépliée : une à la fois, et elle le reste au retour d'un texte.
    @State private var unfolded: SiteGroup?

    init(
        role: StaffRole, staff: StaffStore, translations: TranslationStore,
        open: @escaping (AdminEntry) -> Void, edit: @escaping (AdminRoute) -> Void
    ) {
        self.role = role
        self.siteURL = staff.siteURL
        self.thumbnails = staff.thumbnails
        self.translations = translations
        self.open = open
        self.edit = edit
        _site = State(initialValue: SiteStore(gateway: staff.gateway))
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.site.title", translator: translator, scheme: scheme,
            identifier: "ecran-site", introKey: "admin.site.intro",
            messageTick: site.state.messageTick
        ) {
            ScreenMessages(state: site.state, translator: translator, scheme: scheme) {
                Task { await site.load() }
            }
            if let siteURL {
                Button { openURL(siteURL) } label: { Text(translator("admin.site.view")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("bouton-voir-le-site")
            }
            EditLanguagePicker(
                selection: $site.language, isEmpty: false, translator: translator, scheme: scheme)
            if site.state.hasLoaded {
                hero
                questions
                plans
                ForEach(SiteGroup.allCases) { group($0) }
            }
        }
        .refreshable { await site.load() }
        .task(id: site.language) { await site.load() }
    }

    // ---------------------------------------------------------------- bandeau

    /// Un choix pour un administrateur, une lecture pour un éditeur.
    private var hero: some View {
        let none = translator("admin.site.hero.none")
        let choices = SiteHero.choices(site.images, current: site.hero)
        return card("admin.site.hero.title") {
            detail(translator("admin.site.hero.intro"))
            if SiteHero.canChoose(role) {
                MediaPicker(
                    titleKey: "admin.site.hero.title",
                    selection: Binding(
                        get: { site.chosenHero ?? site.hero }, set: { site.chosenHero = $0 }),
                    none: none, images: choices, thumbnails: thumbnails,
                    translator: translator, scheme: scheme,
                    hint: translator("admin.site.hero.needsPublished"), identifier: "choix-bandeau"
                )
                .disabled(site.state.isWorking)
                Button { Task { await site.saveHero() } } label: {
                    Text(translator("common.save"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .opacity(site.chosenHero == nil ? 0.6 : 1)
                .disabled(site.chosenHero == nil || site.state.isWorking)
                .accessibilityIdentifier("bouton-enregistrer-bandeau")
            } else {
                detail(translator("admin.site.hero.needsPublished"))
                let chosen = choices.first { $0.id == site.hero }
                if let chosen {
                    Thumbnail(
                        path: chosen.path, paths: choices.map(\.path), thumbnails: thumbnails,
                        translator: translator, scheme: scheme)
                }
                AdminText(
                    text: site.hero.isEmpty
                        ? none : chosen?.name(translator.locale) ?? site.hero,
                    scheme: scheme
                )
                .accessibilityIdentifier("bandeau-actuel")
            }
        }
    }

    // ----------------------------------------------------- questions et tarifs

    private var questions: some View {
        card("admin.site.faq.title") {
            detail(
                site.publishedQuestions.map {
                    translator("admin.site.faq.count", ["count": .number(Double($0))])
                } ?? translator("admin.home.kpi.unavailable"))
            link(.faq)
        }
    }

    private var plans: some View {
        card("admin.site.plans.title") {
            detail(translator("admin.site.plans.intro"))
            if AdminEntry.plans.isVisible(to: role) { link(.plans) }
        }
    }

    private func link(_ entry: AdminEntry) -> some View {
        AdminLink(
            title: translator("admin.site.open"), entry: entry, translator: translator,
            scheme: scheme, identifier: "lien-\(entry.rawValue)", open: open
        )
        // « Ouvrir » seul ne dit pas quoi à VoiceOver.
        .accessibilityHint(translator(entry.labelKey))
    }

    // ----------------------------------------------------------------- textes

    @ViewBuilder private func group(_ group: SiteGroup) -> some View {
        let texts = group.texts(site.texts)
        let isUnfolded = unfolded == group
        let count = translator("admin.site.strings", ["count": .number(Double(texts.count))])
        Button { unfolded = isUnfolded ? nil : group } label: {
            HStack(spacing: OverLearnSpace.inlineSm) {
                Text("\(translator(group.labelKey)) · \(count)")
                    .frame(maxWidth: .infinity, alignment: .leading)
                MenuMark(scheme: scheme)
                    .rotationEffect(.degrees(isUnfolded ? 180 : 0))
            }
        }
        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
        .accessibilityAddTraits(isUnfolded ? .isSelected : [])
        .accessibilityIdentifier("groupe-\(group.rawValue)")
        if isUnfolded {
            LazyVStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                ForEach(texts) { text in
                    InterfaceTextCard(text: text, translator: translator, scheme: scheme) {
                        edit(.interfaceText(text.key, site.language))
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- briques

    private func card<Content: View>(
        _ titleKey: String, @ViewBuilder _ content: () -> Content
    ) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(key: titleKey, translator: translator, scheme: scheme)
                content()
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func detail(_ text: String) -> some View {
        AdminText(
            text: text, scheme: scheme, color: .textSecondary,
            size: OverLearnTypography.textBodySmall)
    }
}
