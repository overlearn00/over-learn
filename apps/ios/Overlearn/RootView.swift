import OverlearnKit
import SwiftUI

/**
 LA RACINE : qui est là, et donc quel écran.

 Trois états, et le premier compte : « on ne sait pas encore » n'est pas
 « déconnecté ». Montrer l'écran de connexion avant d'avoir lu le Trousseau
 ferait clignoter l'application à chaque lancement d'un parent déjà connecté.

 CONNECTÉ NE VEUT PAS DIRE « ESPACE PARENT ». À partir de I2, un parent connecté
 est remis à `ParentFlowView`, qui lit `account_state()` et choisit : le
 consentement, le code parental, le premier profil, ou « qui joue ? ». L'ordre
 de ce choix est celui du web, et il est écrit dans `ParentRoute`.
 */
struct RootView: View {
    let session: AccountSession
    let translations: TranslationStore
    /// Le modèle de l'espace parent ne peut pas être fabriqué avant la
    /// connexion : l'identifiant du compte entre dans la charge des drapeaux
    /// d'appareil (ADR 0012).
    let makeParentStore: (OverlearnUser) -> ParentStore?
    /// Le modèle du mode enfant, fabriqué à chaque entrée en mode enfant :
    /// `ParentFlowView` l'appelle quand un profil est choisi, et le jette à la
    /// sortie. La composition décide si une vraie passerelle ou une fausse
    /// répond.
    let makeChildStore: (ChildProfile, OverlearnLocale) -> ChildStore?
    let makeReadingStore: (ChildProfile, OverlearnLocale) -> ReadingStore?
    /// Le modèle de la progression, des badges et de l'avatar, fabriqué avec le
    /// mode enfant : l'accueil en a besoin dès son premier affichage.
    let makeRewardsStore: (ChildProfile, OverlearnLocale) -> RewardsStore?
    /// Le modèle de l'administration (comptes d'équipe).
    let makeStaffStore: () -> StaffStore?
    /**
     CE QUI SE PASSE APRÈS LA RELECTURE DU TROUSSEAU.

     Vide, sauf pendant une recette lancée par `scripts/recette-ios.sh`, qui
     attend une application déjà connectée. `Composition` décide ; cette vue
     ne sait pas lequel des deux mondes elle sert, et c'est voulu — il n'y a
     ici aucune compilation conditionnelle à relire.
     */
    let afterRestore: @MainActor @Sendable (AccountSession) async -> Void

    @Environment(\.colorScheme) private var scheme
    /// Gardé ici et non refabriqué à chaque rendu : c'est un objet observable de
    /// longue vie, et le reconstruire effacerait ce qui est chargé à chaque
    /// changement d'état.
    @State private var store: ParentStore?

    var body: some View {
        Group {
            switch session.state {
            case .unknown:
                LoadingView(translator: translations.translator, scheme: scheme)
            case .signedOut:
                SignedOutView(session: session, translations: translations)
            case .signedIn(let user):
                if let store, store.accountId == user.id {
                    ParentFlowView(
                        user: user, session: session, translations: translations,
                        store: store, makeChildStore: makeChildStore,
                        makeReadingStore: makeReadingStore,
                        makeRewardsStore: makeRewardsStore,
                        makeStaffStore: makeStaffStore)
                } else {
                    LoadingView(translator: translations.translator, scheme: scheme)
                }
            }
        }
        .pageBackground(scheme)
        // `.task` et non un drapeau « est-ce que j'ai déjà chargé ? » : il part
        // à l'affichage et s'annule quand la vue disparaît (ADR 0049).
        // Les deux chargements partent ENSEMBLE : relire le Trousseau et
        // relire les textes ne dépendent pas l'un de l'autre, et les
        // enchaîner doublerait l'attente d'un réseau lent.
        .task {
            async let restored: Void = session.restore()
            async let refreshed: Void = translations.refresh()
            _ = await (restored, refreshed)
            // APRÈS la relecture, et jamais à sa place : une session valide
            // dans le Trousseau doit rester celle qui sert. Vide en dehors
            // d'une recette, et absente du binaire Release.
            await afterRestore(session)
        }
        // Le modèle suit le compte : un changement de compte sur le même
        // appareil doit en fabriquer un AUTRE, sinon les drapeaux du précédent
        // serviraient au suivant.
        .onChange(of: session.user?.id, initial: true) { _, _ in
            guard let user = session.user else {
                store = nil
                return
            }
            if store?.accountId != user.id { store = makeParentStore(user) }
        }
        .animation(.easeInOut(duration: OverLearnMotion.durationNormal), value: session.state)
    }
}

struct LoadingView: View {
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        VStack(spacing: OverLearnSpace.stackSm) {
            ProgressView()
            Text(translator("common.loading"))
                .font(.overlearnBody(OverLearnTypography.textBody))
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("ecran-chargement")
    }
}
