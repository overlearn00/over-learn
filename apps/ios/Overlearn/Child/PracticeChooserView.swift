import OverlearnKit
import SwiftUI

/**
 CHOISIR UNE MATIÈRE, OU PASSER LE TEST DE POSITIONNEMENT.

 L'écran ne décide rien : il montre ce que `exercises` a rendu pour le NIVEAU
 de l'enfant, matière par matière. Une matière sans exercice publié est
 affichée quand même, avec sa phrase — la cacher laisserait croire que
 l'anglais n'existe pas dans le produit, et la laisser touchable mènerait à une
 série vide (règle reprise de `apps/web/app/enfant/entrainement/page.tsx`).

 LE TEST DE POSITIONNEMENT EST ICI, ET NULLE PART AILLEURS. Les exercices de
 type `positioning` ont existé en base, publiés et invisibles, parce qu'aucun
 écran ne les proposait. Il est proposé dès qu'il en existe un pour ce niveau,
 toutes matières confondues : un positionnement par matière serait trois tests
 d'affilée pour un enfant qui vient d'arriver.

 L'ACCÈS FERMÉ NE MONTRE NI PRIX NI BOUTON D'ACHAT. Un enfant n'a rien à
 acheter : on lui dit ce qui est en pause, que sa progression ne bouge pas, et
 qu'un adulte doit s'en occuper.
 */
struct PracticeChooserView: View {
    let store: ChildStore
    let translations: TranslationStore
    /// Accès fermé, il reste ce que l'enfant a construit : sa progression et ses
    /// badges, proposés par le mur comme sur le web.
    let openProgress: () -> Void
    let openBadges: () -> Void

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    var body: some View {
        ChildScaffold(identifier: "ecran-choix-matiere", messageTick: store.messageTick) {
            Text(translator("practice.title"))
                .titleStyle(OverLearnTypography.textTitle, scheme)
                .accessibilityAddTraits(.isHeader)

            Text(
                translator(
                    "child.home.level", ["level": .text(store.child.levelName(locale))])
            )
            .font(.overlearnBody(OverLearnTypography.textBodySmall))
            .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))

            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur")

            if store.accessIsClosed {
                // Le mur d'accès REMPLACE la liste : proposer des séries qu'on
                // ne peut pas commencer serait une promesse en l'air.
                PaywallCard(
                    translator: translator, scheme: scheme, openProgress: openProgress,
                    openBadges: openBadges)
            } else if let chooser = store.chooser {
                offers(chooser)
            } else {
                ChildProse(
                    text: translator("common.loading"), scheme: scheme,
                    size: OverLearnTypography.textBodySmall, color: .textSecondary)
            }

            Button {
                store.closeChooser()
            } label: {
                Text(translator("common.back"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-retour-accueil")
        }
    }

    @ViewBuilder private func offers(_ chooser: PracticeChooser) -> some View {
        ChildProse(text: translator("practice.choose.subject"), scheme: scheme)

        /*
          LE TEST DE POSITIONNEMENT, QUAND IL EXISTE POUR CE NIVEAU.

          Il porte l'accent corail parce qu'il n'est proposé qu'une fois, à
          l'arrivée, et qu'il est alors la chose à faire. Les matières, elles,
          restent au contour : un seul accent par écran.
        */
        if chooser.placementAvailable {
            OutlineCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                    Text(translator("practice.placement.title"))
                        .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                        .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                        .accessibilityAddTraits(.isHeader)
                    ChildProse(
                        text: translator("practice.placement.intro"), scheme: scheme,
                        size: OverLearnTypography.textBodySmall, color: .textSecondary)
                    Button {
                        Task { await store.startSeries(kind: .placement, subjectCode: nil) }
                    } label: {
                        Text(translator("practice.placement.start"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(store.isWorking)
                    .accessibilityIdentifier("bouton-commencer-positionnement")
                }
            }
        }

        ForEach(chooser.offers) { offer in
            OutlineCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                    Text(offer.subject.name(locale))
                        .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                        .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                        .accessibilityAddTraits(.isHeader)

                    if offer.isPlayable {
                        Button {
                            Task {
                                await store.startSeries(
                                    kind: .practice, subjectCode: offer.subject.code)
                            }
                        } label: {
                            Text(translator("practice.start"))
                        }
                        /*
                          AU CONTOUR, ET JAMAIS EN CORAIL — y compris quand il
                          n'y a qu'une matière. Trois boutons pleins côte à côte
                          ne disent plus où aller, et la charte ne laisse qu'un
                          accent par écran. Sur cet écran, il est au test de
                          positionnement quand il existe ; sinon l'écran n'en
                          porte aucun, et c'est le cas du web.
                        */
                        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                        .disabled(store.isWorking)
                        .accessibilityIdentifier("bouton-commencer-\(offer.subject.code)")
                    } else {
                        // LA MATIÈRE EST LÀ, ET ELLE EST VIDE. On le dit, parce
                        // qu'un enfant qui ne voit rien conclut que c'est cassé.
                        ChildProse(
                            text: translator("practice.empty"), scheme: scheme,
                            size: OverLearnTypography.textBodySmall, color: .textSecondary)
                            .accessibilityIdentifier("matiere-vide-\(offer.subject.code)")
                    }
                }
            }
        }
    }
}

/**
 LE MUR D'ACCÈS, VERSION ENFANT.

 Pas de prix, pas de bouton d'achat, pas de lien vers la facturation : un enfant
 n'a rien à acheter, et lui montrer un tarif serait lui faire porter une
 décision d'adulte. On lui dit ce qui est en pause, ce qui ne bouge pas, et à
 qui en parler. C'est mot pour mot `apps/web/components/paywall.tsx`.
 */
struct PaywallCard: View {
    let translator: Translator
    let scheme: ColorScheme
    let openProgress: () -> Void
    let openBadges: () -> Void

    var body: some View {
        OutlineCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                Text(translator("paywall.title"))
                    .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    .accessibilityAddTraits(.isHeader)
                ChildProse(text: translator("paywall.body"), scheme: scheme)
                ChildProse(text: translator("paywall.ask.parent"), scheme: scheme)
                    .accessibilityIdentifier("mur-acces")
                Button(action: openProgress) { Text(translator("progress.title")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("mur-progression")
                Button(action: openBadges) { Text(translator("badges.title")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("mur-badges")
            }
        }
    }
}
