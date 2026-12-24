import OverlearnKit
import SwiftUI

/**
 LE MODE ENFANT — QUATRE SURFACES, ET LE MODÈLE QUI DIT LAQUELLE.

 L'aide, le lecteur d'exercice, le choix d'une matière, l'accueil — dans cet
 ordre de priorité. Trois de ces quatre surfaces sont lues sur le MODÈLE
 (`stage`, `showsChooser`) et non sur un drapeau de vue : un drapeau local
 pourrait dire « on est dans une série » alors que le modèle n'en a plus, et
 c'est exactement le genre d'écart qui fait apparaître un écran vide. La
 quatrième, l'aide, est le cas inverse et il est expliqué plus bas.

 SORTIR DU MODE ENFANT PASSE PAR LE CODE PARENTAL, et c'est l'appelant
 (`ParentFlowView`) qui tient cette porte : la sortie n'est pas une navigation
 de cet écran, c'est un changement de surface de l'application (ADR 0050).
 */
struct ChildModeView: View {
    let store: ChildStore
    let translations: TranslationStore
    let exitChildMode: () -> Void
    /// Changer d'enfant : la porte du code d'abord, « Qui joue ? » ensuite.
    let switchChild: () -> Void
    /// Fabrique le modèle de lecture. Il est fourni par l'écran qui tient la
    /// passerelle, pour la même raison que `ChildStore` l'est : un écran ne
    /// construit pas une passerelle, il reçoit celle de la session.
    let makeReadingStore: () -> ReadingStore?
    /// Le modèle de la progression, des badges et de l'avatar. `nil` si la
    /// composition n'a pas de passerelle : l'accueil se passe alors de sa
    /// colonne de côté, et garde son exercice du jour.
    let rewards: RewardsStore?
    /**
     L'AIDE EST OUVERTE, OU ELLE NE L'EST PAS — et c'est le seul état de vue
     de tout le mode enfant.

     Il est ici, et pas dans `ChildStore`, parce que cet écran ne lit rien :
     il doit s'ouvrir même quand le modèle est en erreur ou l'appareil hors
     ligne. Un enfant qui cherche un numéro ne doit pas dépendre d'un appel
     réseau qui vient d'échouer.
     */
    @State private var showsHelp = false
    /// Le modèle de lecture, `nil` hors de l'onglet « Cours ». Il n'est pas
    /// dans `ChildStore` pour la même raison que l'aide : la lecture est une
    /// surface à part, avec ses propres lectures, et l'entraînement n'a pas à
    /// porter son état.
    @State private var reading: ReadingStore?
    /**
     LE DÉTOUR PAR LE TEXTE, PENDANT UNE SÉRIE — et pourquoi il a son propre
     modèle.

     « Relire le texte » ouvre un lecteur DEVANT la série. S'il partageait
     l'état de l'onglet « Cours », un texte introuvable (dépublié depuis que la
     question existe) laisserait la bibliothèque ouverte par-dessus la série :
     l'enfant perdrait sa question pour une raison qui ne le regarde pas.
     Séparé, l'échec reste ce qu'il est — un refus que CET écran annonce, avec
     le retour aux questions à côté.
     */
    @State private var rereading: ReadingStore?
    /// Les réglages de l'enfant (thème et confort de lecture). Comme l'aide,
    /// c'est un état de VUE : l'écran ne conclut rien, il règle.
    @State private var settings: ReadingStore??
    /**
     LES TROIS SURFACES DES RÉCOMPENSES, et pourquoi elles sont ici.

     Progression, badges, avatar : elles ne lisent rien que l'accueil n'ait
     déjà, elles ne décident rien, et elles ne survivent pas à une sortie. Comme
     l'aide, ce sont des états de VUE — le modèle `RewardsStore`, lui, est
     partagé, et c'est ce qui évite de relire les badges à chaque passage.
     */
    @State private var surface: RewardSurface?

    private enum RewardSurface: Equatable {
        case progress
        case badges
        case avatar
    }
    /// Le clavier est à l'écran : la barre d'onglets lui laisse la place, la
    /// question et sa réponse doivent rester visibles ensemble.
    @State private var keyboardIsShown = false

    /// Le profil a disparu depuis que cet appareil l'a choisi : on retourne à
    /// « qui joue ? ». Ce n'est pas une règle, c'est une navigation.
    let childIsGone: () -> Void

    var body: some View {
        Group {
            if showsHelp {
                // L'AIDE PASSE DEVANT TOUT, série comprise : si un enfant la
                // demande au milieu d'un exercice, l'exercice attend.
                ChildHelpView(translations: translations) { showsHelp = false }
            } else if let rewards, let surface {
                // Les écrans de récompense passent AVANT la série : on n'y
                // entre que depuis l'accueil, donc aucune série n'est ouverte,
                // et l'ordre ne fait que rendre cette impossibilité explicite.
                switch surface {
                case .progress:
                    ChildProgressView(
                        rewards: rewards, subjects: store.subjects,
                        translations: translations,
                        close: { self.surface = nil },
                        practice: {
                            self.surface = nil
                            Task { await store.openChooser() }
                        })
                case .badges:
                    BadgesView(rewards: rewards, translations: translations) {
                        self.surface = nil
                    }
                case .avatar:
                    AvatarEditorView(rewards: rewards, translations: translations) {
                        self.surface = nil
                    }
                }
            } else if let settings {
                ChildSettingsView(
                    reading: settings, translations: translations,
                    close: { self.settings = nil })
            } else if let rereading {
                RereadView(
                    reading: rereading, translations: translations,
                    subjectName: { subjectName($0) },
                    back: { self.rereading = nil })
            } else if let reading, let opened = reading.reading {
                /*
                  LE LECTEUR PASSE DEVANT LA SÉRIE, et c'est voulu.

                  Il s'ouvre depuis deux endroits : l'onglet « Cours », et le
                  bouton « Relire le texte » d'une question. Dans le second cas
                  la série n'est pas close — elle attend dans `ChildStore` — et
                  le lecteur se pose DEVANT elle. Refermer le lecteur, par le
                  « Retour » du haut ou par « Revenir aux questions », rend la
                  question telle qu'elle était.
                */
                ReadingView(
                    reading: reading, opened: opened, translations: translations,
                    subjectName: subjectName(opened.entry.subjectCode),
                    startQuestions: {
                        /*
                          LE PONT ENTRE LA LECTURE ET L'ENTRAÎNEMENT.

                          La série est rattachée au TEXTE (`p_text_id`) : c'est
                          ce qui fait que les questions posées sont celles de ce
                          texte, et que l'enfant peut le relire pendant la
                          série. Le lecteur se referme d'abord — sinon la série
                          s'ouvrirait derrière lui, et le retour tomberait sur
                          une page de texte au milieu d'un exercice.
                        */
                        let entry = opened.entry
                        reading.closeReader()
                        self.reading = nil
                        Task {
                            await store.startSeries(
                                kind: .practice, subjectCode: entry.subjectCode,
                                textId: entry.resourceId)
                        }
                    },
                    // Depuis l'onglet « Cours », on ne revient à aucune
                    // question : il n'y en a pas d'ouverte.
                    backToQuestions: nil)
            } else if store.stage != nil {
                PracticeView(
                    store: store, translations: translations,
                    reread: { slug in
                        guard let readingStore = makeReadingStore() else { return }
                        rereading = readingStore
                        Task { await readingStore.openText(slug: slug) }
                    })
            } else if store.showsChooser {
                PracticeChooserView(
                    store: store, translations: translations,
                    openProgress: { openRewards(.progress) },
                    openBadges: { openRewards(.badges) })
            } else if let reading {
                /*
                  L'ONGLET « COURS », ET SON LECTEUR.

                  Le modèle de lecture est fabriqué en ENTRANT dans l'onglet et
                  jeté en sortant, comme `ChildStore` l'est pour le mode enfant :
                  une leçon dépubliée dans la journée ne doit pas rester
                  ouvrable parce qu'un écran la gardait en mémoire.
                */
                CoursesView(
                    reading: reading, child: store, translations: translations,
                    openProgress: { openRewards(.progress) },
                    openBadges: { openRewards(.badges) },
                    close: { self.reading = nil })
            } else {
                ChildHomeView(
                    store: store, rewards: rewards, translations: translations,
                    exitChildMode: exitChildMode, switchChild: switchChild,
                    openHelp: { showsHelp = true },
                    openResume: { entry in
                        // Reprendre OUVRE LE LECTEUR directement, sans passer
                        // par la bibliothèque : la page de reprise est celle
                        // que la base a enregistrée (`last_page`), et c'est
                        // `open(_:)` qui la relit — l'accueil ne la transporte
                        // pas.
                        guard let store = makeReadingStore() else { return }
                        reading = store
                        Task { await store.open(entry) }
                    },
                    openBadges: { surface = .badges },
                    openAvatar: { surface = .avatar },
                    openSettings: { settings = .some(makeReadingStore()) })
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let currentTab, !keyboardIsShown {
                ChildTabBar(
                    current: currentTab, translator: translations.translator,
                    isEnabled: tabIsEnabled, select: select)
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: UIResponder.keyboardWillShowNotification)
        ) { _ in keyboardIsShown = true }
        .onReceive(
            NotificationCenter.default.publisher(
                for: UIResponder.keyboardWillHideNotification)
        ) { _ in keyboardIsShown = false }
        .onChange(of: store.childIsGone) { _, parti in
            if parti { childIsGone() }
        }
        .onChange(of: rewards?.childIsGone ?? false) { _, parti in
            // Le profil peut aussi disparaître pendant qu'on regarde ses
            // badges : OL010 veut dire la même chose là qu'ailleurs, et la
            // suite est la même — « qui joue ? », pas un message d'erreur.
            if parti { childIsGone() }
        }
    }

    /// L'onglet de la surface affichée, comme chaque page du web nomme le sien.
    /// `nil` pour le lecteur : le web n'y pose pas de barre non plus.
    private var currentTab: ChildTab? {
        if showsHelp { return .home }
        if let surface { return surface == .progress ? .progress : .home }
        if settings != nil { return .home }
        if rereading != nil || reading?.reading != nil { return nil }
        if store.stage != nil || store.showsChooser { return .exercises }
        return reading == nil ? .home : .courses
    }

    /// Une réponse en cours d'envoi se laisse finir ; et le choix des matières
    /// attend la fin de la lecture en cours, sinon il resterait vide.
    private func tabIsEnabled(_ tab: ChildTab) -> Bool {
        guard store.isWorking else { return true }
        return store.stage == nil && tab != .exercises
    }

    /// Un onglet ferme ce qui est ouvert, puis ouvre sa page.
    private func select(_ tab: ChildTab) {
        guard tab != currentTab || showsHelp || surface != nil || settings != nil
            || store.stage != nil
        else { return }
        showsHelp = false
        surface = nil
        settings = nil
        reading = nil
        if tab == .home {
            // Même geste que « Retour à l'accueil » : la série se termine, et
            // l'accueil se relit après elle.
            Task { await store.returnHome() }
            return
        }
        store.leaveSeries()
        switch tab {
        case .home: break
        case .exercises: Task { await store.openChooser() }
        case .courses: reading = makeReadingStore()
        case .progress: if rewards != nil { surface = .progress }
        }
    }

    private func openRewards(_ wanted: RewardSurface) {
        store.closeChooser()
        reading = nil
        surface = wanted
    }

    /// Le nom de la matière d'une ressource, par son code. Les matières sont
    /// déjà lues par l'accueil : les redemander ici doublerait un appel pour
    /// afficher le même mot.
    private func subjectName(_ code: String) -> String {
        store.subjects.first { $0.code == code }?.name(translations.translator.locale) ?? ""
    }
}

/**
 L'ACCUEIL DE L'ÉLÈVE — ce que la phase I3 en livre.

 L'EXERCICE DU JOUR EST EN PREMIER, et c'est une correction que le web a déjà
 faite (revue de la phase D) : sur un téléphone, l'avatar, la série et les
 badges occupaient le premier écran, et « Exercice du jour » arrivait après —
 l'élève devait faire défiler pour trouver la seule chose qu'il vient faire.

 UNE SEULE SALUTATION, celle qui porte le prénom. « Bonjour » puis « Salut
 Lina » disaient deux fois la même chose, à deux tailles.

 UNE SEULE COULEUR D'ACCENT : le corail n'habille que le bouton qui commence la
 série. La sortie du mode enfant est au contour — sur l'écran d'un enfant, rien
 ne doit attirer l'œil vers la sortie.

 L'AVATAR, SA BULLE, LA SÉRIE ET LES BADGES SONT APRÈS L'EXERCICE DU JOUR, et
 c'est la même correction : sur un téléphone, le web les range APRÈS le contenu
 (`ol-child-rail` vient après la colonne principale, et ne se range à droite
 qu'au-delà de 1024 px). L'ordre du document porte donc une décision
 d'accessibilité, et la reproduire sur iPhone veut dire : d'abord ce que l'élève
 vient faire.

 CE QUI N'Y EST PAS ENCORE, et qui est écrit plutôt que subi :
   - « Reprendre une ressource » sur l'accueil : l'onglet « Cours » le porte
     (`resume_reading` n'est pas encore lu par l'accueil) ;
   - le menu de profil du web (six sorties derrière l'avatar) : sur iOS, les
     sorties sont des boutons de l'accueil, et un menu caché derrière un dessin
     serait moins trouvable, pas plus ;
   - la réponse à la bulle (`record_avatar_reply`) : le web ne l'affiche pas
     non plus, et un bouton sans destinataire ne se justifie sur aucune des
     deux plateformes.
 */
struct ChildHomeView: View {
    let store: ChildStore
    /// Les récompenses, s'il y a une passerelle. `nil` ne vide pas l'accueil :
    /// l'exercice du jour reste, et c'est lui qu'on vient chercher.
    let rewards: RewardsStore?
    let translations: TranslationStore
    let exitChildMode: () -> Void
    let switchChild: () -> Void
    let openHelp: () -> Void
    /// Reprendre une lecture commencée. L'entrée vient de `resume_reading` :
    /// l'écran ne choisit pas laquelle, il montre celles que la base rend.
    let openResume: (LibraryEntry) -> Void
    let openBadges: () -> Void
    let openAvatar: () -> Void
    /// Les réglages : thème et confort de lecture, sans code parental. C'est
    /// l'écran `/enfant/reglages` du web.
    let openSettings: () -> Void

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    var body: some View {
        ChildScaffold(identifier: "ecran-accueil-enfant", messageTick: store.messageTick) {
            // ------------------------------------------------- la salutation
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                Text(
                    translator("child.home.greeting", ["name": .text(store.child.firstName)])
                )
                .titleStyle(OverLearnTypography.textTitle, scheme)
                .accessibilityAddTraits(.isHeader)

                Text(
                    translator(
                        "child.home.level", ["level": .text(store.child.levelName(locale))])
                )
                .font(.overlearnBody(OverLearnTypography.textBody))
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
            }

            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur",
                // Voir CoursesView : proposé seulement quand l'accueil n'a pas
                // pu être chargé faute de réseau.
                retry: store.homeFailedOffline
                    ? { Task { await store.loadHome() } } : nil)
            StatusMessage(
                key: store.infoKey, tone: .info, translator: translator, scheme: scheme,
                identifier: "message-info")

            dailyCard

            subjectsRow

            avatarPanel

            streakChip

            badgeRail

            /*
              L'AIDE RESTE SUR L'ÉCRAN, hors de tout menu.

              Une aide qu'il faut d'abord trouver ne sert à personne : c'est le
              seul chemin dont on peut avoir besoin dans l'urgence, et il est
              au même endroit que sur le web. Au contour, comme la sortie :
              l'accent de l'écran appartient à la série du jour.
            */
            /*
              « REPRENDRE » — les lectures commencées et non finies.

              C'est la section que le web pose sous l'exercice du jour, et elle
              vient de `resume_reading` : ni la liste, ni son ordre, ni son
              nombre ne sont décidés ici. Vide, elle le DIT au lieu de
              disparaître — une section qui s'efface laisse croire qu'on a rêvé
              la lecture d'hier.
            */
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                SectionTitle(
                    key: "child.home.resume", translator: translator, scheme: scheme)

                if store.resume.isEmpty {
                    Text(translator("child.home.resume.empty"))
                        .font(.overlearnBody(OverLearnTypography.textBodySmall))
                        .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("reprendre-vide")
                } else {
                    ForEach(store.resume) { entry in
                        Button {
                            openResume(entry)
                        } label: {
                            ResourceCard(
                                entry: entry, subjectName: store.subjectName(entry.subjectCode),
                                translator: translator, scheme: scheme)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("reprendre-\(entry.slug)")
                    }
                }
            }

            Button(action: openAvatar) {
                Text(translator("avatar.menu"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-avatar")

            Button(action: openSettings) {
                Text(translator("child.settings.menu"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-reglages-enfant")

            Button(action: openHelp) {
                Text(translator("help.menu"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-aide")

            // Montré même avec un seul profil, comme sur le site et Android.
            Button(action: switchChild) {
                Text(translator("child.switch"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-changer-enfant")

            // SORTIR DU MODE ENFANT : secondaire, et en bas.
            Button(action: exitChildMode) {
                Text(translator("child.home.exit"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-sortir-mode-enfant")
        }
        .task {
            // Deux chargements, et ils sont INDÉPENDANTS : l'exercice du jour
            // est tout ou rien (sans lui, pas de carte), tandis qu'un badge non
            // lu laisse seulement une colonne incomplète. Les lancer ensemble
            // évite d'attendre l'un pour voir l'autre.
            async let accueil: Void = store.loadHome()
            async let recompenses: Void = rewards?.loadAvatarAndBadges() ?? ()
            _ = await (accueil, recompenses)
        }
    }

    /**
     L'AVATAR ET SA BULLE.

     Le message est CHOISI PAR LA BASE (`avatar_message_today`) : celui du jour
     de la famille, sinon un message neutre. L'écran affiche, il ne décide pas —
     « Bravo ! Tu viens de gagner un badge » ne reste donc plus affiché le
     lendemain, et c'est exactement le défaut que la fonction a corrigé.

     Toucher l'avatar ouvre l'éditeur : c'est le geste du web (l'avatar y est le
     bouton du menu de profil), et c'est celui qu'un enfant essaie en premier.
     Le bouton « Mon avatar » reste plus bas, parce qu'un dessin cliquable sans
     libellé ne s'annonce pas.
     */
    @ViewBuilder private var avatarPanel: some View {
        if let rewards {
            Button(action: openAvatar) {
                HStack(alignment: .top, spacing: OverLearnSpace.stackSm) {
                    AvatarPortrait(
                        choice: rewards.avatarChoice, shapes: rewards.avatarShapes,
                        size: .large)

                    Text(
                        translator(
                            rewards.avatarMessage.key,
                            rewards.avatarMessage.params.mapValues { .text($0) })
                    )
                    .font(.overlearnBody(OverLearnTypography.textBody))
                    .foregroundStyle(
                        OverLearnTheme.color(OverLearnComponent.bubbleFg, scheme)
                    )
                    .overlearnLeading(
                        OverLearnTypography.leadingBody, size: OverLearnTypography.textBody)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(OverLearnSpace.stackSm)
                    .background(
                        RoundedRectangle(cornerRadius: OverLearnComponent.bubbleRadius)
                            .fill(
                                OverLearnTheme.color(OverLearnComponent.bubbleBg, scheme))
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            // Le dessin est décoratif ; ce qui est annoncé, c'est le message et
            // le fait que toucher ouvre l'éditeur.
            .accessibilityElement(children: .combine)
            .accessibilityLabel(
                translator(
                    rewards.avatarMessage.key,
                    rewards.avatarMessage.params.mapValues { .text($0) }))
            .accessibilityHint(translator("avatar.menu"))
            .accessibilityIdentifier("panneau-avatar")
        }
    }

    /// La série de jours. La pastille n'apparaît QUE s'il y en a une : « Série :
    /// 0 jour » n'encourage personne, et l'or est réservé aux réussites.
    @ViewBuilder private var streakChip: some View {
        if let jours = rewards?.streak, jours > 0 {
            Text(translator("child.home.streak", ["days": .number(Double(jours))]))
                .font(
                    .overlearnBody(
                        OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
                )
                .foregroundStyle(OverLearnTheme.color(OverLearnComponent.celebrateFg, scheme))
                .padding(.vertical, OverLearnComponent.chipPaddingBlock)
                .padding(.horizontal, OverLearnComponent.chipPaddingInline)
                .background(
                    Capsule()
                        .fill(OverLearnTheme.color(OverLearnComponent.celebrateBg, scheme))
                )
                .accessibilityIdentifier("pastille-serie")
        }
    }

    /**
     LE RAIL DES BADGES, ET LE CHEMIN VERS TOUS LES AUTRES.

     LES TROIS PREMIERS DE LA LISTE RANGÉE, comme le rail du web : les gagnés
     d'abord (la carte annonçait « À gagner » alors que « Premier pas » venait
     d'être gagné), puis ceux qui restent, chacun avec son état en mots. Ne
     montrer que les gagnés cacherait l'objectif, et c'est l'objectif qui fait
     travailler.

     `badges.rail.none` sert quand la base ne publie AUCUN badge — ce que dit
     son texte, et rien d'autre.
     */
    @ViewBuilder private var badgeRail: some View {
        if let rewards, rewards.badgesWereRead {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Eyebrow(key: "badges.menu", translator: translator, scheme: scheme)

                if rewards.badges.isEmpty {
                    ChildProse(
                        text: translator("badges.rail.none"), scheme: scheme,
                        size: OverLearnTypography.textBodySmall, color: .textSecondary)
                } else {
                    ForEach(rewards.badges.prefix(3)) { badge in
                        BadgeChip(badge: badge, translator: translator)
                    }
                }

                Button(action: openBadges) {
                    Text(translator("badges.see.all"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-badges")
            }
        }
    }

    /**
     L'EXERCICE DU JOUR — trois états, et ils ne disent pas la même chose.

     Il y a une série à faire, elle est déjà faite (on en propose une autre), ou
     rien n'est publié pour ce niveau. L'état « fait » existe parce qu'il
     manquait : l'accueil reproposait « Commencer » comme si la série du jour
     n'avait pas eu lieu, et l'élève qui venait de finir n'avait aucun retour.

     Les trois états viennent de `daily_exercise` — `available` et `done_today`
     —, jamais d'un calcul local : « aujourd'hui » est le jour de la FAMILLE,
     dans son fuseau et sur l'heure applicative.
     */
    @ViewBuilder private var dailyCard: some View {
        OutlineCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Eyebrow(key: "child.home.daily", translator: translator, scheme: scheme)

                if let daily = store.daily {
                    if daily.available {
                        if daily.doneToday {
                            doneChip
                            Text(translator("child.home.daily.another"))
                                .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                                .accessibilityAddTraits(.isHeader)
                            ChildProse(
                                text: translator(
                                    "child.home.daily.another.meta",
                                    ["subject": .text(store.subjectName(daily.subjectCode))]),
                                scheme: scheme,
                                size: OverLearnTypography.textBodySmall,
                                color: .textSecondary)
                        } else {
                            Text(
                                translator(
                                    "child.home.daily.title",
                                    ["subject": .text(store.subjectName(daily.subjectCode))])
                            )
                            .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                            .accessibilityAddTraits(.isHeader)
                            // LE PLURIEL EST DANS LE TEXTE (`{count, plural, …}`),
                            // résolu par le traducteur avec la règle de la
                            // langue : l'écran ne choisit plus entre deux clés.
                            ChildProse(
                                text: translator(
                                    "child.home.daily.meta",
                                    [
                                        "count": .number(Double(daily.itemCount ?? 0)),
                                        "minutes": .number(Double(daily.minutes ?? 0)),
                                    ]),
                                scheme: scheme,
                                size: OverLearnTypography.textBodySmall,
                                color: .textSecondary)
                        }

                        // LE SEUL APLAT CORAIL DE L'ÉCRAN. Une fois la série du
                        // jour faite, il dit la même chose que l'écran de fin :
                        // « Faire une autre série ». « Recommencer » laisserait
                        // croire qu'on refait la même.
                        Button {
                            Task {
                                await store.startSeries(
                                    kind: .practice, subjectCode: daily.subjectCode)
                            }
                        } label: {
                            Text(
                                translator(
                                    daily.doneToday
                                        ? "practice.done.next" : "practice.start"))
                        }
                        .buttonStyle(AccentButtonStyle(scheme: scheme))
                        .disabled(store.isWorking)
                        .accessibilityIdentifier("bouton-commencer")
                    } else {
                        if daily.doneToday { doneChip }
                        ChildProse(
                            text: translator("child.home.daily.empty"), scheme: scheme,
                            size: OverLearnTypography.textBodySmall, color: .textSecondary)
                    }
                } else {
                    // Pas encore lu : on attend, et on le dit. Une carte vide
                    // ressemble à une panne.
                    ChildProse(
                        text: translator("common.loading"), scheme: scheme,
                        size: OverLearnTypography.textBodySmall, color: .textSecondary)
                }
            }
        }
        /*
          PAS D'IDENTIFIANT SUR LA CARTE, ET CE N'EST PAS UN OUBLI.

          `accessibilityIdentifier` posé sur un conteneur SwiftUI ne nomme pas
          le conteneur : il DESCEND sur chacun de ses descendants et écrase le
          leur. Observé le 09/12/2026 sur cet écran — le bouton « Commencer »
          s'appelait `carte-exercice-du-jour`, et plus aucun test ne le
          trouvait. La coquille (`ChildScaffold`) peut en porter un, parce
          qu'elle enveloppe un `ScrollView`, qui est lui-même un élément ; une
          carte, non.

          Ce qui doit être nommé pour les tests est donc nommé sur une FEUILLE :
          le bouton, la pastille. La carte se reconnaît par eux.
        */
    }

    /**
     MES MATIÈRES — trois raccourcis, et le même écran derrière.

     Toucher « Français » ouvre le choix de matière DÉJÀ filtré : l'enfant qui
     vient de choisir sa matière ne doit pas la rechoisir. C'est ce que fait le
     web avec `?matiere=`, et c'est la seule raison d'être de ces pastilles.

     Elles sont au contour, comme sur le web : l'accent de l'écran est au bouton
     qui commence la série du jour. La couleur par matière de la maquette
     (`subject-tone`) n'est pas encore dans les tokens exportés vers Swift —
     elle viendra avec la décision d'Aïda, et la pastille écrit son nom de toute
     façon, parce qu'une couleur ne dit rien seule.
     */
    @ViewBuilder private var subjectsRow: some View {
        if !store.subjects.isEmpty {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Eyebrow(key: "child.home.subjects", translator: translator, scheme: scheme)

                ForEach(store.subjects) { subject in
                    Button {
                        Task { await store.openChooser(subjectCode: subject.code) }
                    } label: {
                        Text(subject.shortName(locale))
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .disabled(store.isWorking)
                    .accessibilityIdentifier("matiere-\(subject.code)")
                }
            }
        }
    }

    /// « Fait aujourd'hui ». Une pastille de token, sans icône : les icônes du
    /// produit sont au format décidé par l'ADR 0051 et ne sont pas embarquées —
    /// la phrase suffit, et elle est lisible par VoiceOver.
    private var doneChip: some View {
        Text(translator("child.home.daily.done"))
            .font(
                .overlearnBody(
                    OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
            )
            .foregroundStyle(OverLearnTheme.color(OverLearnComponent.chipFg, scheme))
            .padding(.vertical, OverLearnComponent.chipPaddingBlock)
            .padding(.horizontal, OverLearnComponent.chipPaddingInline)
            .background(
                Capsule().fill(OverLearnTheme.color(OverLearnComponent.chipBg, scheme))
            )
            .accessibilityIdentifier("pastille-deja-fait")
    }
}
