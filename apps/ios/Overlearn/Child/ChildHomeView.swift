import OverlearnKit
import SwiftUI

/**
 LE MODE ENFANT — DEUX SURFACES, ET UN SEUL MODÈLE QUI DIT LAQUELLE.

 L'accueil, et le lecteur d'exercice. Le choix n'est pas un drapeau de vue : il
 est lu sur `store.stage`, qui vaut `nil` tant qu'aucune série n'est ouverte.
 Un drapeau local pourrait dire « on est dans une série » alors que le modèle
 n'en a plus, et c'est exactement le genre d'écart qui fait apparaître un écran
 vide.

 SORTIR DU MODE ENFANT PASSE PAR LE CODE PARENTAL, et c'est l'appelant
 (`ParentFlowView`) qui tient cette porte : la sortie n'est pas une navigation
 de cet écran, c'est un changement de surface de l'application (ADR 0050).
 */
struct ChildModeView: View {
    let store: ChildStore
    let translations: TranslationStore
    let exitChildMode: () -> Void
    /// Le profil a disparu depuis que cet appareil l'a choisi : on retourne à
    /// « qui joue ? ». Ce n'est pas une règle, c'est une navigation.
    let childIsGone: () -> Void

    var body: some View {
        Group {
            if store.stage == nil {
                ChildHomeView(
                    store: store, translations: translations, exitChildMode: exitChildMode)
            } else {
                PracticeView(store: store, translations: translations)
            }
        }
        .onChange(of: store.childIsGone) { _, parti in
            if parti { childIsGone() }
        }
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

 CE QUI N'Y EST PAS ENCORE, et qui est écrit plutôt que subi :
   - l'avatar et sa bulle, les badges, la série de jours : phase I5 (l'avatar est
     dessiné dans le code React, ADR 0020 et 0051) ;
   - « Reprendre une ressource » et l'onglet « Cours » : phase I4 ;
   - « Mes matières », et l'écran de choix de matière avec le mur d'accès : lot
     suivant de la phase I3, avec l'écran vers lequel ces boutons mènent. Les
     poser ici avant leur destination ferait trois boutons qui ne font rien.
 */
struct ChildHomeView: View {
    let store: ChildStore
    let translations: TranslationStore
    let exitChildMode: () -> Void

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
                identifier: "message-erreur")
            StatusMessage(
                key: store.infoKey, tone: .info, translator: translator, scheme: scheme,
                identifier: "message-info")

            dailyCard

            // SORTIR DU MODE ENFANT : secondaire, et en bas.
            Button(action: exitChildMode) {
                Text(translator("child.home.exit"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-sortir-mode-enfant")
        }
        .task { await store.loadHome() }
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
