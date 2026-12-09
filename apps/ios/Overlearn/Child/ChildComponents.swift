import OverlearnKit
import SwiftUI

/**
 LES COMPOSANTS DU MODE ENFANT (phase I3).

 Mêmes règles que `Components.swift`, et pour les mêmes raisons : pas une
 couleur, pas une taille, pas un espacement écrit ici — tout vient de la couche
 composant des tokens. Ce qui change, c'est à QUI l'écran parle : un enfant de
 huit ans. Les cibles sont plus grandes, le vocabulaire de gestion disparaît, et
 l'accent corail n'habille que le bouton qui fait avancer.
 */

/// Le petit intitulé au-dessus d'une carte (« Exercice du jour »). Lexend, pas
/// Fraunces : ce n'est pas un titre, c'est une étiquette.
struct Eyebrow: View {
    let key: String
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        Text(translator(key))
            .font(
                .overlearnBody(
                    OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
            )
            .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/**
 UNE CARTE AU CONTOUR, et non un aplat.

 C'est la carte de l'exercice du jour : elle doit se distinguer du fond sans
 prendre l'accent, qui est réservé au bouton à l'intérieur. Un aplat corail sur
 la carte ET sur son bouton ferait deux accents sur le même écran.
 */
struct OutlineCard<Content: View>: View {
    let scheme: ColorScheme
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.vertical, OverLearnComponent.cardPaddingBlock)
            .padding(.horizontal, OverLearnComponent.cardPaddingInline)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius)
                    .fill(OverLearnTheme.color(OverLearnComponent.cardBg, scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius)
                    .strokeBorder(
                        OverLearnTheme.color(OverLearnComponent.outlineCardBorder, scheme),
                        lineWidth: OverLearnComponent.outlineCardWidth)
            )
    }
}

/**
 LA BARRE D'AVANCEMENT D'UNE SÉRIE.

 L'avancement se VOIT, il ne se compte pas : « Question 2 sur 5 » reste là pour
 le lecteur d'écran et pour qui préfère les chiffres, mais une barre dit en un
 coup d'œil combien il reste — ce qui est la question que se pose un enfant au
 milieu d'une série.

 Elle est `accessibilityHidden` : le compteur juste au-dessus dit la même chose
 en mots, et VoiceOver annoncerait deux fois la même information.
 */
struct ProgressTrack: View {
    /// Entre 0 et 1. Le calcul est dans `PracticeSeries.progress`, pas ici.
    let progress: Double
    let scheme: ColorScheme

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(OverLearnTheme.color(OverLearnComponent.trackBg, scheme))
                Capsule()
                    .fill(OverLearnTheme.color(OverLearnComponent.trackFill, scheme))
                    .frame(width: geometry.size.width * max(0, min(1, progress)))
            }
        }
        .frame(height: OverLearnComponent.trackHeight)
        .accessibilityHidden(true)
    }
}

/**
 LA MARQUE D'UNE RÉPONSE CHOISIE, DESSINÉE et non empruntée.

 Pourquoi pas un symbole du système (`Image(systemName:)`) : les icônes du
 produit sont celles de la charte, et l'ADR 0051 a tranché leur format — du PDF
 vectoriel, pas encore embarqué. Prendre un glyphe d'iOS en attendant ferait
 entrer dans l'application une forme que personne n'a choisie, et qui change
 d'une version d'iOS à l'autre. Deux cercles de tokens suffisent, et ils
 grandissent avec le texte.
 */
private struct AnswerMark: View {
    let chosen: Bool
    let scheme: ColorScheme

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(
                    OverLearnTheme.color(chosen ? .borderStrong : .borderDefault, scheme),
                    lineWidth: OverLearnShape.borderControl)
            if chosen {
                Circle()
                    .fill(OverLearnTheme.color(.brandPrimary, scheme))
                    .padding(OverLearnSpace.inlineXs)
            }
        }
        .frame(width: OverLearnSize.icon, height: OverLearnSize.icon)
        .accessibilityHidden(true)
    }
}

/**
 LES RÉPONSES, EN GRANDES CARTES À COCHER.

 Pourquoi pas un `Picker` : les réponses d'un exercice ne sont pas un réglage.
 Elles sont le contenu de l'écran, elles peuvent faire deux lignes, et elles
 doivent être touchables en entier — un enfant ne vise pas un petit rond.

 UN SEUL GROUPE POUR VoiceOver : chaque carte s'annonce comme un bouton à
 bascule avec son libellé et son état, et le titre du groupe
 (« Choisis une réponse ») est posé une fois.

 LA COULEUR NE DIT RIEN SEULE. La carte choisie porte un contour épais ET une
 marque : un enfant qui distingue mal les couleurs voit la marque.
 */
struct AnswerCards: View {
    let choices: [ExerciseChoice]
    @Binding var selection: String
    let legendKey: String
    let translator: Translator
    let scheme: ColorScheme
    /// Faux pendant qu'une réponse est en vol, et après : une réponse validée
    /// ne se change plus.
    let isEnabled: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
            Text(translator(legendKey))
                .font(.overlearnBody(OverLearnTypography.textBody))
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))

            ForEach(choices) { choice in
                let chosen = selection == choice.id
                Button {
                    selection = choice.id
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: OverLearnSpace.inlineMd) {
                        AnswerMark(chosen: chosen, scheme: scheme)
                        Text(choice.label)
                            .font(.overlearnBody(OverLearnTypography.textBody))
                            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                            .overlearnLeading(
                                OverLearnTypography.leadingBody,
                                size: OverLearnTypography.textBody)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(.vertical, OverLearnSpace.stackXs)
                    .padding(.horizontal, OverLearnSpace.inlineMd)
                    .frame(minHeight: OverLearnSize.touchTarget)
                    .background(
                        RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius)
                            .fill(
                                OverLearnTheme.color(
                                    chosen
                                        ? OverLearnComponent.bandTintBg
                                        : OverLearnComponent.cardBg, scheme))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius)
                            .strokeBorder(
                                OverLearnTheme.color(
                                    chosen ? .borderStrong : .borderSubtle, scheme),
                                lineWidth: chosen
                                    ? OverLearnShape.borderControl
                                    : OverLearnShape.borderHairline)
                    )
                }
                .buttonStyle(.plain)
                .disabled(!isEnabled)
                .accessibilityAddTraits(chosen ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("reponse-\(choice.id)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(translator(legendKey))
    }
}

/**
 LE PANNEAU DE RETOUR SUR LA RÉPONSE.

 Il porte la couleur d'état sur son FOND, et non sur un seul filet : c'est le
 moment de l'écran où l'enfant cherche d'abord « est-ce que c'est bon ? », avant
 même de lire. Mais JAMAIS la couleur seule — la phrase le dit (« Bien vu ! »,
 « Pas tout à fait… »).

 L'avatar du web n'est pas là : il est dessiné dans le code React (ADR 0020) et
 sa géométrie n'est pas portée — c'est la phase I5. L'écart est assumé et noté
 dans le rapport de la phase I3.
 */
struct FeedbackPanel<Content: View>: View {
    let isSuccess: Bool
    let scheme: ColorScheme
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(.vertical, OverLearnComponent.cardPaddingBlock)
            .padding(.horizontal, OverLearnComponent.cardPaddingInline)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius)
                    .fill(
                        OverLearnTheme.color(
                            isSuccess ? .feedbackSuccessBg : .feedbackErrorBg, scheme))
            )
    }
}

/// La phrase d'un exercice : consigne, explication, bonne réponse. Interligne de
/// lecture, et jamais de justification (règle dys de la charte).
struct ChildProse: View {
    let text: String
    let scheme: ColorScheme
    var size: OverLearnTextSize = OverLearnTypography.textBody
    var color: OverLearnTheme.ColorToken = .textPrimary

    var body: some View {
        Text(text)
            .font(.overlearnBody(size))
            .foregroundStyle(OverLearnTheme.color(color, scheme))
            .overlearnLeading(OverLearnTypography.leadingBody, size: size)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/**
 LA COQUILLE D'UN ÉCRAN D'ENFANT.

 Elle diffère de `PageScaffold` sur deux points, et les deux sont voulus :
 la largeur bornée est `childMeasure` (plus étroite : moins de mots par ligne,
 règle dys), et le titre n'est pas imposé — l'accueil commence par une
 salutation qui porte un prénom, pas par un titre d'écran.

 Elle remonte jusqu'au message quand un message est posé, exactement comme
 `PageScaffold` : les boutons sont en bas, les bannières en haut.
 */
struct ChildScaffold<Content: View>: View {
    let identifier: String
    var messageTick: Int?
    @ViewBuilder var content: Content

    private static var hautDePage: String { "haut-de-page-enfant" }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackLg) {
                    Color.clear
                        .frame(height: 0)
                        .id(Self.hautDePage)
                        .accessibilityHidden(true)
                    content
                }
                .padding(OverLearnSpace.pageGutter)
                .padding(.top, OverLearnSpace.pageTop)
                .frame(maxWidth: OverLearnComponent.childMeasure)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: messageTick) { _, nouveau in
                guard nouveau != nil else { return }
                withAnimation(.easeOut(duration: OverLearnMotion.durationFast)) {
                    proxy.scrollTo(Self.hautDePage, anchor: .top)
                }
            }
        }
        .accessibilityIdentifier(identifier)
    }
}
