import OverlearnKit
import SwiftUI

/**
 LES RÉGLAGES DE L'ENFANT — `/enfant/reglages` du web.

 POURQUOI CET ÉCRAN EXISTE SUR IOS. Le confort de lecture vivait seulement dans
 le lecteur, et le choix du thème seulement dans l'espace parent, derrière le
 code parental. Un enfant qui lit mal en sombre devait donc appeler un adulte
 pour changer les couleurs, ou ouvrir un texte pour grossir la police. Le web ne
 demande ni l'un ni l'autre : ces deux réglages sont sur un écran à lui, et la
 charte dys dit avant tout le reste que le confort de lecture appartient à
 l'enfant.

 CE QUI EST ENREGISTRÉ, ET OÙ. Le confort part en base
 (`set_reading_preferences`), donc il suit l'enfant d'un appareil à l'autre. Le
 thème est un réglage de CET appareil (`ThemeStore`, ADR 0044) : le web le
 garde dans un cookie, pour la même raison — l'écran du salon et le téléphone
 de la grande sœur n'ont pas la même lumière.

 La phrase d'exemple est là pour qu'on voie ce qu'on règle, sans ouvrir un
 texte. Elle vient de `ui_strings` comme tout le reste.
 */
struct ChildSettingsView: View {
    /// Le modèle de lecture, fabriqué pour cet écran : il porte le confort et
    /// c'est lui qui l'enregistre. Sans passerelle, l'écran garde le thème —
    /// qui, lui, ne demande rien à la base.
    let reading: ReadingStore?
    let translations: TranslationStore
    let close: () -> Void

    @Environment(\.colorScheme) private var scheme
    /// Le panneau est posé OUVERT ici : on vient pour régler, il n'y a rien à
    /// déplier. Le lecteur, lui, le replie.
    @State private var expanded = true

    private var translator: Translator { translations.translator }

    var body: some View {
        ChildScaffold(identifier: "ecran-reglages-enfant", messageTick: reading?.messageTick) {
            Button(action: close) {
                Text(translator("common.back"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-retour-accueil")

            Text(translator("child.settings.title"))
                .titleStyle(OverLearnTypography.textTitle, scheme)
                .accessibilityAddTraits(.isHeader)

            ChildProse(
                text: translator("child.settings.intro"), scheme: scheme,
                size: OverLearnTypography.textBodySmall, color: .textSecondary)

            StatusMessage(
                key: reading?.errorKey, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur")

            ThemePickerView(
                translations: translations, title: translator("child.settings.theme"))

            if let reading {
                ComfortPanel(
                    reading: reading, translations: translations, collapsible: false,
                    isExpanded: $expanded)

                // LA PHRASE D'EXEMPLE EST RENDUE AVEC LES RÉGLAGES EN COURS :
                // c'est le seul moyen de juger un interligne sans ouvrir un
                // texte, et c'est ce que fait le web.
                TokenCard(scheme: scheme) {
                    ReadingProse(
                        text: translator("child.settings.sample"),
                        preferences: reading.preferences, scheme: scheme)
                        .accessibilityIdentifier("exemple-de-lecture")
                }
            }
        }
        .task { await reading?.loadPreferences() }
    }
}
