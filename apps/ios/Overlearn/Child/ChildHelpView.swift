import OverlearnKit
import SwiftUI

/**
 LA CARTE D'AIDE.

 Atteignable à tout moment depuis le mode enfant, sans condition. Elle ne
 déclenche rien, n'alerte personne et ne journalise pas qui l'ouvre : aucune
 tentative n'est enregistrée, aucune notification n'est créée. C'est le pendant
 assumé d'une décision écrite : l'application ne détecte pas la détresse d'un
 enfant, parce que détecter sans personne pour lire serait une promesse qu'on
 ne tient pas. Alors on ne promet rien, et on donne les numéros de ceux dont
 c'est le métier.

 ELLE NE LIT RIEN ET NE DÉPEND D'AUCUN APPEL RÉSEAU. C'est pour cela qu'elle
 n'est pas tenue par `ChildStore` : un écran d'aide doit s'ouvrir même quand
 `daily_exercise` a échoué, même hors ligne, même si le modèle est en erreur.
 Le seul état est « est-elle ouverte », et il vit dans la vue qui l'ouvre.

 AUCUNE PORTE PARENTALE DEVANT LES NUMÉROS. Le web n'en met pas
 (`apps/web/app/enfant/aide/page.tsx`), et cet écran tient le même
 comportement : demander un code à un enfant qui veut appeler le 119 serait lui
 opposer l'adulte dont il cherche peut-être à parler. Les numéros sont les
 numéros publics français de l'aide à l'enfance, pas des liens sortants vers du
 contenu arbitraire.

 L'ORDRE EST UNE DÉCISION : l'enfance en danger d'abord, la prévention du
 suicide ensuite, les urgences médicales en dernier. Les trois cartes sont
 écrites l'une après l'autre plutôt que produites par une boucle, pour que cet
 ordre se lise dans le code et qu'aucune clé ne soit fabriquée à l'exécution.
 */
struct ChildHelpView: View {
    let translations: TranslationStore
    let close: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.openURL) private var openURL

    private var translator: Translator { translations.translator }

    var body: some View {
        ChildScaffold(identifier: "ecran-aide") {
            Text(translator("help.title"))
                .titleStyle(OverLearnTypography.textTitle, scheme)
                .accessibilityAddTraits(.isHeader)

            OutlineCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                    ChildProse(text: translator("help.intro"), scheme: scheme)

                    helpLine(
                        number: translator("help.line.119.number"),
                        what: translator("help.line.119.what"),
                        identifier: "numero-119")
                    helpLine(
                        number: translator("help.line.3114.number"),
                        what: translator("help.line.3114.what"),
                        identifier: "numero-3114")
                    helpLine(
                        number: translator("help.line.15.number"),
                        what: translator("help.line.15.what"),
                        identifier: "numero-15")
                }
            }

            ChildProse(
                text: translator("help.note"), scheme: scheme,
                size: OverLearnTypography.textBodySmall, color: .textSecondary)

            Button(action: close) {
                Text(translator("common.back"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-retour-accueil")
        }
    }

    /**
     UN NUMÉRO APPELABLE EN UN GESTE.

     Sur un téléphone — l'appareil pour lequel cet écran est dessiné — un numéro
     écrit en texte oblige à le retenir, à quitter l'application, à ouvrir le
     clavier et à le retaper. Au moment où un enfant ouvre cette carte, c'est
     trois occasions d'abandonner.

     Le numéro et sa description sont deux clés distinctes : `tel:` ne supporte
     ni espace ni tiret, et le libellé doit rester lisible et traduisible. Une
     seule chaîne découpée par un `split` ferait dépendre un numéro d'urgence de
     la ponctuation d'une traduction.

     L'appel part par `openURL`, donc par le système : l'application compose,
     elle n'appelle pas toute seule, et iOS montre sa propre confirmation. Si
     l'appareil ne sait pas téléphoner (un iPad, le simulateur), le bouton reste
     affiché avec le numéro lisible — c'est la seule chose qui compte alors.
     */
    @ViewBuilder private func helpLine(number: String, what: String, identifier: String)
        -> some View
    {
        Button {
            // Un numéro d'urgence ne contient que des chiffres. Si la
            // traduction en met d'autres, on ne compose pas un numéro
            // approximatif : la carte garde le texte, qui reste lisible.
            if let url = URL(string: "tel:\(number)"), number.allSatisfy(\.isNumber) {
                openURL(url)
            }
        } label: {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                Text(number)
                    .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                Text(what)
                    .font(.overlearnBody(OverLearnTypography.textBodySmall))
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
        // Le lecteur d'écran annonce le numéro ET ce qu'il est : « 119 » seul
        // ne dit pas qui décroche.
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }
}
