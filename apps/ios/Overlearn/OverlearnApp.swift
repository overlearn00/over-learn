import OverlearnKit
import SwiftUI

/**
 LE POINT D'ENTRÉE.

 Trois choses s'y passent, et rien de plus :
   1. les polices embarquées sont enregistrées auprès du système ;
   2. la configuration est lue depuis l'`Info.plist` (donc depuis l'`xcconfig`) ;
   3. les objets observables de longue vie sont créés et mis dans
      l'environnement — la session, le traducteur, le réglage de thème
      (ADR 0049).

 Aucune règle métier ici, ni ailleurs dans ce dossier : l'application appelle,
 Postgres décide.
 */
@main
struct OverlearnApp: App {
    @State private var composition: Composition

    init() {
        // Avant toute vue : une police non enregistrée ferait retomber
        // silencieusement SwiftUI sur la police système.
        OverlearnFonts.register()
        composition = Composition()
    }

    var body: some Scene {
        WindowGroup {
            switch composition.state {
            case .ready(let session, let translations):
                RootView(
                    session: session, translations: translations,
                    makeParentStore: composition.makeParentStore,
                    makeChildStore: composition.makeChildStore,
                    makeReadingStore: composition.makeReadingStore,
                    makeRewardsStore: composition.makeRewardsStore,
                    makeStaffStore: composition.makeStaffStore,
                    afterRestore: composition.afterRestore
                )
                .environment(composition.theme)
                .environment(composition.site)
                // Le réglage « Automatique » laisse `nil` passer, et c'est
                // le système qui décide — on ne devine jamais son état.
                .preferredColorScheme(composition.theme.setting.preferredColorScheme)
            case .misconfigured(let problem):
                ConfigurationProblemView(problem: problem)
            }
        }
    }
}

/// Le montage de l'application. Séparé de `App` pour une raison simple : une
/// configuration absente est un cas à AFFICHER, pas un plantage au démarrage.
@MainActor
@Observable
final class Composition {
    enum State {
        case ready(AccountSession, TranslationStore)
        case misconfigured(String)
    }

    let theme = ThemeStore()
    /// Les lectures sans compte : réglages publics, langues, textes légaux.
    let site: PublicStore
    let state: State
    /// Conservées pour fabriquer le modèle de l'espace parent, qui a besoin de
    /// l'identifiant du compte — connu seulement après la connexion.
    private let auth: (any AuthGateway)?
    private let parent: (any ParentGateway)?
    /// La passerelle de l'entraînement (phase I3). Séparée de celle du parent
    /// pour que les écrans d'un enfant n'aient pas l'objet qui sait demander
    /// l'état du compte, la liste des profils ou l'état du code parental.
    private let child: (any ChildGateway)?
    /// La passerelle de l'administration. Elle porte le jeton du compte connecté,
    /// comme les deux autres : aucune clé de service n'entre dans l'application.
    private let staff: (any StaffGateway)?
    private let media: (any MediaStorage)?
    private let siteURL: URL?
    /// Les trois gestes de l'équipe qui exigent une clé que seul le site a. `nil` sans
    /// adresse de site : leurs boutons disparaissent.
    private let siteCalls: (any SiteGateway)?
    private let flags: DeviceFlags
    /**
     CE QUI SE PASSE APRÈS LA RELECTURE DU TROUSSEAU, et presque toujours rien.

     Vide dans tous les cas sauf un : une recette lancée par
     `scripts/recette-ios.sh`, qui pose trois variables d'environnement et
     attend une application DÉJÀ CONNECTÉE (chemin A de
     `docs/ios/recette-compte-ephemere.md`).

     POURQUOI UNE FERMETURE ET NON UN `#if` DANS `RootView` : en Release, la
     fonction qui décide n'existe même pas dans le binaire, et la vue n'a
     pourtant aucune compilation conditionnelle à porter. Un seul endroit
     distingue les deux mondes, et c'est l'`init` ci-dessous.
     */
    let afterRestore: @MainActor @Sendable (AccountSession) async -> Void

    init() {
        #if DEBUG
            // LA SUITE DE PARCOURS, SANS BASE JOIGNABLE (voir ADR 0061).
            //
            // XCUITest ne peut pas atteindre un projet Supabase : la porte du
            // code parental et la confirmation de suppression ne seraient donc
            // vérifiées par aucun test, alors que ce sont exactement les deux
            // écrans où une erreur coûte cher. Un montage de test, DEBUG
            // seulement, les rend jouables.
            if TestBackend.isRequested {
                let auth = TestBackend.auth
                let parent = TestBackend.parent
                self.auth = auth
                self.parent = parent
                self.child = TestBackend.child
                self.staff = TestBackend.staff
                self.media = TestBackend.media
                self.siteURL = URL(string: "https://site.exemple.test")
                self.siteCalls = TestBackend.siteCalls
                self.site = PublicStore(gateway: TestBackend.site)
                // Trousseau remplacé par de la mémoire : une suite ne doit pas
                // laisser de traces sur le poste, et deux exécutions
                // successives doivent partir du même état.
                self.flags = DeviceFlags(
                    storage: InMemoryDeviceFlagStorage(), clock: TestBackend.clock)
                // Pas de connexion automatique ici : ce montage ne parle à
                // aucune base, et XCUITest joue la connexion lui-même.
                self.afterRestore = { _ in }
                state = .ready(
                    AccountSession(gateway: auth),
                    TranslationStore(gateway: TestBackend.strings)
                )
                return
            }
        #endif

        do {
            let config = try OverlearnConfig.fromBundle()
            let auth = SupabaseAuthGateway(config: config)
            self.auth = auth
            self.parent = SupabaseParentGateway(config: config, tokens: auth)
            self.child = SupabaseChildGateway(config: config, tokens: auth)
            self.staff = SupabaseStaffGateway(config: config, tokens: auth)
            self.media = SupabaseMediaStorage(config: config, tokens: auth)
            self.siteURL = config.siteURL
            self.siteCalls = SiteCalls(siteURL: config.siteURL, tokens: auth)
            self.site = PublicStore(gateway: SupabasePublicGateway(config: config))
            self.flags = DeviceFlags()
            #if DEBUG
                self.afterRestore = RecetteAutoSignIn.step(config: config)
            #else
                self.afterRestore = { _ in }
            #endif
            state = .ready(
                AccountSession(gateway: auth),
                TranslationStore(gateway: SupabaseUIStringsGateway(config: config))
            )
        } catch {
            self.auth = nil
            self.parent = nil
            self.child = nil
            self.staff = nil
            self.media = nil
            self.siteURL = nil
            self.siteCalls = nil
            self.site = PublicStore(gateway: NoPublicGateway())
            self.flags = DeviceFlags()
            // Sans configuration, il n'y a pas d'hôte à comparer, donc aucune
            // recette possible : l'écran affiché est celui du réglage manquant.
            self.afterRestore = { _ in }
            state = .misconfigured(String(describing: error))
        }
    }

    /**
     LE MODÈLE DU MODE ENFANT, fabriqué À CHAQUE ENTRÉE en mode enfant.

     Un par entrée, et non un par compte : rien de ce qu'il tient ne doit
     survivre à une sortie. C'est la règle `force-dynamic` des pages famille du
     web, portée telle quelle — l'exercice du jour d'hier ne traîne pas sur
     l'accueil de ce matin, et une question dépubliée dans la journée ne
     réapparaît pas.

     LA LANGUE EST CELLE DU COMPTE, et elle est déjà appliquée quand un profil
     est choisi : `ParentFlowView` la pose dès que `account_state()` répond, et
     le choix du profil vient après. Elle sert ici à choisir la langue du
     CONTENU d'un exercice (consigne, réponses, explication), qui est un JSONB
     par langue en base — le tout ou rien du web, jamais un mélange.
     */
    func makeChildStore(for child: ChildProfile, locale: OverlearnLocale) -> ChildStore? {
        guard let gateway = self.child else { return nil }
        return ChildStore(gateway: gateway, child: child, locale: locale)
    }

    /**
     Le modèle de lecture, sur LA MÊME passerelle que l'entraînement.

     Une seule passerelle enfant pour les deux surfaces : c'est la même session,
     le même jeton relu avant chaque requête, et la même barrière de conception —
     un écran d'enfant n'a pas l'objet qui sait demander l'état du compte.
     */
    func makeReadingStore(for child: ChildProfile, locale: OverlearnLocale) -> ReadingStore? {
        guard let gateway = self.child else { return nil }
        return ReadingStore(gateway: gateway, child: child, locale: locale)
    }

    /**
     Le modèle de la progression, des badges et de l'avatar — même passerelle.

     Il est fabriqué AVEC le mode enfant et non à l'entrée d'un écran, à la
     différence de la lecture : l'accueil en a besoin tout de suite (l'avatar,
     sa bulle, les badges gagnés), et le refabriquer à chaque aller-retour
     relirait les badges pour afficher les mêmes.
     */
    func makeRewardsStore(for child: ChildProfile, locale: OverlearnLocale) -> RewardsStore? {
        guard let gateway = self.child else { return nil }
        return RewardsStore(gateway: gateway, child: child, locale: locale)
    }

    /// Le modèle de l'administration, fabriqué à chaque visite et jeté avec elle.
    func makeStaffStore() -> StaffStore? {
        guard let staff, let auth else { return nil }
        guard let child else {
            return StaffStore(
                gateway: staff, auth: auth, siteURL: siteURL, site: siteCalls, storage: media)
        }
        return StaffStore(
            gateway: staff, auth: auth, siteURL: siteURL, site: siteCalls, storage: media
        ) { path in
            try await child.illustrationBytes(path: path)
        }
    }

    /// Le modèle de l'espace parent, fabriqué une fois par compte connecté :
    /// l'identifiant du compte entre dans la charge des drapeaux d'appareil
    /// (ADR 0012), donc il ne peut pas être connu avant la connexion.
    func makeParentStore(for user: OverlearnUser) -> ParentStore? {
        guard let parent, let auth else { return nil }
        return ParentStore(
            gateway: parent, auth: auth, accountId: user.id, flags: flags)
    }
}

/// Sans configuration, il n'y a personne à interroger. L'écran affiché est celui
/// du réglage manquant, et aucune de ces lectures n'est appelée.
private struct NoPublicGateway: PublicGateway {
    func siteSettings() async throws -> SiteSettings { SiteSettings() }
    func subjects() async throws -> [Subject] { [] }
    func languages() async throws -> [AppLanguage] { [] }
    func legalPage(_ type: LegalDocumentType) async throws -> LegalPage? { nil }
}

/**
 L'écran des réglages manquants.

 SEUL ENDROIT DE L'APPLICATION OÙ UN TEXTE EST ÉCRIT EN DUR, et il faut dire
 pourquoi : ce message ne peut apparaître que dans une compilation dont
 l'`xcconfig` est incomplet, c'est-à-dire sur le poste d'un développeur. Il ne
 part jamais chez une famille — une application livrée sans adresse de base ne
 passerait pas la première ouverture. Le faire venir de `ui_strings` serait
 d'ailleurs circulaire : les textes se chargent justement avec cette
 configuration.
 */
struct ConfigurationProblemView: View {
    let problem: String
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
            Text(verbatim: "Configuration incomplète")
                .font(.overlearnTitle(OverLearnTypography.textTitle))
            Text(verbatim: problem)
                .font(.overlearnBody(OverLearnTypography.textBody))
            Text(verbatim: "apps/ios/Config/Overlearn.xcconfig")
                .font(.overlearn(OverLearnTypography.fontMono, OverLearnTypography.textBodySmall))
        }
        .padding(OverLearnSpace.pageGutter)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(OverLearnTheme.color(OverLearnComponent.heroBg, scheme))
        .foregroundStyle(OverLearnTheme.color(OverLearnComponent.heroFg, scheme))
    }
}
