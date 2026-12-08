import OverlearnKit
import SwiftUI

/**
 « QUI JOUE ? » — ET L'ÉCRAN S'ADRESSE À L'ENFANT.

 Pas de bouton de déconnexion, pas de vocabulaire de gestion, pas de compteur de
 profils : un enfant de huit ans lit cet écran. L'accès à l'espace parent y
 figure quand même, et il est FERMÉ PAR LE CODE — un lien visible et une porte
 fermée valent mieux qu'un lien caché, qu'un enfant trouvera de toute façon.

 La lecture passe par `children_for_device()`, une seule requête, dont le filtre
 `parent_id = auth.uid()` est dans le corps de la fonction. Ce n'est pas un
 détail d'implémentation : `children` porte une seconde politique de lecture
 (`children_select_staff`) qui laisse `admin` et `support` lire TOUS les enfants
 du produit. Un compte à la fois famille et équipe — celui d'Ibrahima, celui
 d'Aïda — y aurait vu les prénoms des enfants de toutes les familles. La RLS ne
 suffit pas pour cette lecture, et c'est pour cela que la fonction existe
 (ADR 0055).
 */
struct ChildPickerView: View {
    let store: ParentStore
    let translations: TranslationStore
    let enterChildMode: () -> Void
    let openParentArea: () -> Void

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    var body: some View {
        PageScaffold(
            titleKey: "children.picker.title", translator: translator, scheme: scheme,
            identifier: "ecran-qui-joue", introKey: "children.picker.intro",
            messageTick: store.messageTick
        ) {
            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme)
            StatusMessage(
                key: store.noticeKey, tone: .success, translator: translator, scheme: scheme,
                identifier: "message-succes")

            // DE GRANDES CARTES, PAS DES BOUTONS BORDÉS. L'écran s'adresse à
            // un enfant : le rond de l'avatar, le prénom en grand, le niveau
            // dessous, et toute la carte touchable. L'identifiant par profil
            // reste le même — la suite doit toucher CELUI qu'elle vise.
            VStack(spacing: OverLearnSpace.stackSm) {
                ForEach(store.children) { child in
                    ChildPickerCard(
                        child: child, translator: translator, locale: locale,
                        scheme: scheme, isWorking: store.isWorking
                    ) {
                        Task {
                            if await store.selectChild(id: child.id) { enterChildMode() }
                        }
                    }
                }
            }

            // L'ESPACE PARENT, DERRIÈRE LA PORTE DU CODE. Secondaire, et non
            // corail : sur cet écran, ce qui fait avancer est le choix d'un
            // prénom, pas la sortie vers l'administration de la famille.
            Button(action: openParentArea) {
                Text(translator("nav.parentArea"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-espace-parent")
        }
        .task { await store.loadChildren() }
    }
}

/**
 LE MODE ENFANT, RÉDUIT À CE QUE LA PHASE I2 PROMET.

 Les exercices, les séries, la lecture et la progression sont les phases I3 à
 I5. Cet écran existe pour une raison précise et unique : prouver que l'entrée
 en mode enfant REFERME l'espace parent, et que la sortie repasse par le code.
 C'est la règle de produit de l'ADR 0050, et elle n'est démontrable que par un
 écran où l'on arrive.

 Le texte d'attente vient de `ui_strings` (`child.home.placeholder`), comme
 tous les autres : il était déjà là pour le web.
 */
struct ChildModeView: View {
    let store: ParentStore
    let translations: TranslationStore
    let exitChildMode: () -> Void

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    private var child: ChildProfile? {
        store.children.first { $0.id == store.activeChildId }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackLg) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                    Text(
                        translator(
                            "child.home.greeting", ["name": .text(child?.firstName ?? "")])
                    )
                    .titleStyle(OverLearnTypography.textTitle, scheme)
                    .accessibilityAddTraits(.isHeader)

                    if let child {
                        Text(
                            translator(
                                "child.home.level", ["level": .text(child.levelName(locale))])
                        )
                        .font(.overlearnBody(OverLearnTypography.textBody))
                        .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                    }
                }

                TokenCard(scheme: scheme) {
                    Text(translator("child.home.placeholder"))
                        .font(.overlearnBody(OverLearnTypography.textBody))
                        .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                        .overlearnLeading(
                            OverLearnTypography.leadingBody,
                            size: OverLearnTypography.textBody)
                }

                // SORTIR DU MODE ENFANT PASSE PAR LE CODE. Secondaire : sur
                // l'écran d'un enfant, rien ne doit attirer l'œil vers la
                // sortie.
                Button(action: exitChildMode) {
                    Text(translator("child.home.exit"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-sortir-mode-enfant")
            }
            .padding(OverLearnSpace.pageGutter)
            .padding(.top, OverLearnSpace.pageTop)
            .frame(maxWidth: OverLearnComponent.childMeasure)
            .frame(maxWidth: .infinity)
        }
        .accessibilityIdentifier("ecran-mode-enfant")
        .task { await store.loadChildren() }
    }
}
