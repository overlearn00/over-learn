import OverlearnKit
import SwiftUI

/**
 LA RACINE : qui est là, et donc quel écran.

 Trois états, et le premier compte : « on ne sait pas encore » n'est pas
 « déconnecté ». Montrer l'écran de connexion avant d'avoir lu le Trousseau
 ferait clignoter l'application à chaque lancement d'un parent déjà connecté.
 */
struct RootView: View {
    let session: AccountSession
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Group {
            switch session.state {
            case .unknown:
                LoadingView(translator: translations.translator, scheme: scheme)
            case .signedOut:
                SignInView(session: session, translations: translations)
            case .signedIn(let user):
                SignedInView(user: user, session: session, translations: translations)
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
