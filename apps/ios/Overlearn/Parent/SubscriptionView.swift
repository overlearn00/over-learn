import OverlearnKit
import SwiftUI

/**
 L'ABONNEMENT, EN LECTURE SEULE — ET C'EST UNE DÉCISION, PAS UN MANQUE.

 AUCUN BOUTON D'ACHAT, AUCUN PRIX, AUCUN StoreKit. Trois raisons, dans cet
 ordre :

   1. le plan le dit : I2 livre « le statut d'abonnement en lecture seule », et
      l'achat est la phase I8 ;
   2. un abonnement vendu dans une application iOS passe par StoreKit, pas par
      Stripe Checkout. Porter le bouton du web consisterait à ouvrir un
      navigateur vers un paiement pour un contenu consommé dans
      l'application — ce que la règle 3.1.1 d'Apple interdit, et c'est un motif
      de refus, pas une zone grise ;
   3. les prix ne sont pas décidés (`site.pricing.provisional` le dit déjà sur
      le web). Afficher un montant provisoire dans une application soumise à
      revue serait afficher un prix qu'on ne tiendra pas.

 L'écran lit donc `access_state()`, dit ce qu'il voit, et s'arrête là. Les
 formules (`plans`) ne sont même pas lues : ce qui n'est pas chargé ne peut pas
 être affiché par distraction, et un montant qui apparaîtrait par mégarde dans
 une capture d'écran de revue coûterait une soumission.

 LES DATES VIENNENT DE LA BASE et sont mises en forme par `Intl` (ici
 `OverlearnFormat`), jamais écrites à la main. Aucune n'est calculée :
 `trial_ends_at` est rendu par `access_state` pour cette raison précise — « sans
 la recalculer côté client ».
 */
struct SubscriptionView: View {
    let store: ParentStore
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    var body: some View {
        PageScaffold(
            titleKey: "billing.title", translator: translator, scheme: scheme,
            identifier: "ecran-abonnement", introKey: nil,
            messageTick: store.messageTick
        ) {
            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme)

            if let access = store.access {
                TokenCard(scheme: scheme) {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                        // LE MOT DIT L'ÉTAT, pas seulement la couleur : un
                        // parent qui ne distingue pas le vert du rouge lit la
                        // même chose que les autres.
                        Text(translator(access.statusKey))
                            .font(
                                .overlearnBody(
                                    OverLearnTypography.textBody,
                                    OverLearnTypography.weightMedium)
                            )
                            .foregroundStyle(OverLearnTheme.color(tone(access), scheme))
                            .padding(.vertical, OverLearnComponent.chipPaddingBlock)
                            .padding(.horizontal, OverLearnComponent.chipPaddingInline)
                            .background(
                                RoundedRectangle(cornerRadius: OverLearnComponent.chipRadius)
                                    .fill(
                                        OverLearnTheme.color(
                                            OverLearnComponent.chipBg, scheme))
                            )
                            .accessibilityIdentifier("etat-abonnement")

                        if let trialEnd = access.trialEndsAt {
                            Text(
                                translator(
                                    "billing.trial.until",
                                    ["date": .text(OverlearnFormat.date(trialEnd, locale))])
                            )
                            .font(.overlearnBody(OverLearnTypography.textBody))
                            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                        }

                        if let periodEnd = access.currentPeriodEnd {
                            Text(
                                translator(
                                    access.status == "canceled"
                                        ? "billing.period.end.canceled" : "billing.period.end",
                                    ["date": .text(OverlearnFormat.date(periodEnd, locale))])
                            )
                            .font(.overlearnBody(OverLearnTypography.textBody))
                            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                        }

                        Text(
                            translator(
                                "billing.children.covered",
                                ["count": .number(Double(access.maxChildren))])
                        )
                        .font(.overlearnBody(OverLearnTypography.textMeta))
                        .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                    }
                }
            }

            // POURQUOI IL N'Y A PAS DE BOUTON. Le dire est la seule façon de ne
            // pas laisser un parent chercher. La clé manque encore dans
            // `ui_strings` : elle est demandée ici et listée dans
            // `docs/ios/i2-cles-manquantes.md`.
            StatusMessage(
                key: "billing.ios.readOnly", tone: .info, translator: translator,
                scheme: scheme, identifier: "message-lecture-seule")
        }
        .task { await store.loadAccess() }
    }

    /// Le ton suit l'état que la base a déjà tranché : c'est de la présentation,
    /// pas une règle de plus.
    private func tone(_ access: AccessState) -> OverLearnTheme.ColorToken {
        switch access.status {
        case "active", "trialing": return .feedbackSuccessFg
        case "past_due", "incomplete": return .feedbackWarningFg
        default: return .textSecondary
        }
    }
}
