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
    /// Fabrique le modèle de lecture. Il est fourni par l'écran qui tient la
    /// passerelle, pour la même raison que `ChildStore` l'est : un écran ne
    /// construit pas une passerelle, il reçoit celle de la session.
    let makeReadingStore: () -> ReadingStore?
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
    /// Le profil a disparu depuis que cet appareil l'a choisi : on retourne à
    /// « qui joue ? ». Ce n'est pas une règle, c'est une navigation.
    let childIsGone: () -> Void

    var body: some View {
        Group {
            if showsHelp {
                // L'AIDE PASSE DEVANT TOUT, série comprise : si un enfant la
                // demande au milieu d'un exercice, l'exercice attend.
                ChildHelpView(translations: translations) { showsHelp = false }
            } else if store.stage != nil {
                PracticeView(store: store, translations: translations)
            } else if store.showsChooser {
                PracticeChooserView(store: store, translations: translations)
            } else if let reading {
                /*
                  L'ONGLET « COURS », ET SON LECTEUR.

                  Le modèle de lecture est fabriqué en ENTRANT dans l'onglet et
                  jeté en sortant, comme `ChildStore` l'est pour le mode enfant :
                  une leçon dépubliée dans la journée ne doit pas rester
                  ouvrable parce qu'un écran la gardait en mémoire.
                */
                if let opened = reading.reading {
                    ReadingView(
                        reading: reading, opened: opened, translations: translations,
                        subjectName: subjectName(opened.entry.subjectCode))
                } else {
                    CoursesView(
                        reading: reading, child: store, translations: translations,
                        close: { self.reading = nil })
                }
            } else {
                ChildHomeView(
                    store: store, translations: translations, exitChildMode: exitChildMode,
                    openHelp: { showsHelp = true },
                    openCourses: { reading = makeReadingStore() })
            }
        }
        .onChange(of: store.childIsGone) { _, parti in
            if parti { childIsGone() }
        }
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

 CE QUI N'Y EST PAS ENCORE, et qui est écrit plutôt que subi :
   - l'avatar et sa bulle, les badges, la série de jours : phase I5 (l'avatar est
     dessiné dans le code React, ADR 0020 et 0051) ;
   - « Reprendre une ressource » et l'onglet « Cours » : phase I4 ;
   - le menu de profil du web (six sorties derrière l'avatar) : il tient à
     l'avatar, donc à la phase I5. En attendant, la sortie du mode enfant est
     un bouton au contour, en bas.
 */
struct ChildHomeView: View {
    let store: ChildStore
    let translations: TranslationStore
    let exitChildMode: () -> Void
    let openHelp: () -> Void
    /// Ouvrir l'onglet « Cours ». Le web porte un vrai onglet en bas d'écran ;
    /// iOS n'en a pas encore, et l'entrée est donc un bouton de l'accueil
    /// (parité d'ACCÈS, pas de chrome : voir `docs/ios/parite.md`).
    let openCourses: () -> Void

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

            subjectsRow

            /*
              L'AIDE RESTE SUR L'ÉCRAN, hors de tout menu.

              Une aide qu'il faut d'abord trouver ne sert à personne : c'est le
              seul chemin dont on peut avoir besoin dans l'urgence, et il est
              au même endroit que sur le web. Au contour, comme la sortie :
              l'accent de l'écran appartient à la série du jour.
            */
            /*
              « COURS » : les textes et les leçons de son niveau.

              Au contour, comme l'aide et la sortie : l'accent corail de cet
              écran appartient à la série du jour, et lui seul fait avancer.
            */
            Button(action: openCourses) {
                Text(translator("courses.title"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-cours")

            Button(action: openHelp) {
                Text(translator("help.menu"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-aide")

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
