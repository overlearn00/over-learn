import OverlearnKit
import SwiftUI

/**
 LIRE UNE RESSOURCE — la maquette d'Aïda, écran 2.

 UN SEUL ÉCRAN POUR LES DEUX TYPES. Un texte thématique et une leçon se lisent
 de la même façon : des pages, une barre d'outils, une action pour avancer. Deux
 écrans auraient voulu dire deux fois chaque correction d'accessibilité.

 LE DÉCOUPAGE VIENT DE LA BASE (`resource_pages`), et le numéro de page est
 enregistré : « page 2 sur 3 » désigne le même passage sur les trois clients.

 UN SEUL ACCENT PAR ÉCRAN, et la maquette dit lequel : le corail habille le
 bouton qui fait avancer — « Page suivante », et « Retour aux cours » sur la
 dernière page. « Écouter », A−, A+ et « Police dys » restent au contour :
 tourner la page et écouter sont des gestes de LECTURE, pas des destinations.

 LA VOIX NE SORT PAS DE L'APPAREIL (`SpeechReader`). Quand aucune voix
 française n'est installée, on le DIT au lieu de laisser un bouton muet.
 */
struct ReadingView: View {
    let reading: ReadingStore
    let opened: ReadingStore.OpenResource
    let translations: TranslationStore
    let subjectName: String
    /**
     PASSER AUX QUESTIONS — l'action remonte, parce que la série n'est pas ici.

     Une série vit dans `ChildStore` : c'est lui qui l'ouvre, qui la lit et qui
     la clôt. Ce lecteur ne fait donc que DEMANDER, et c'est volontaire — un
     écran de lecture qui saurait ouvrir une série aurait deux modèles pour un
     geste, et le second finirait par ne plus être d'accord avec le premier.
     */
    let startQuestions: () -> Void

    @Environment(\.colorScheme) private var scheme
    /// Le sens de lecture, lu ICI parce qu'une mise en page personnalisée ne
    /// peut pas le lire elle-même (voir `WrappingRow`).
    @Environment(\.layoutDirection) private var direction
    /// Le lecteur de voix vit avec l'écran : il s'arrête en le quittant, et
    /// aucune phrase ne continue dans le dos de l'enfant.
    @State private var speech: SpeechReader?
    /// Le panneau de confort est replié par défaut : l'enfant vient lire, pas
    /// régler. Il s'ouvre d'un geste et reste ouvert le temps de la page.
    @State private var showsComfort = false

    private var translator: Translator { translations.translator }
    private var preferences: ReadingPreferences { reading.preferences }

    /// La taille du texte de lecture : le token de corps, au confort de
    /// l'enfant. Jamais une valeur écrite ici.
    private var bodySize: OverLearnTextSize {
        OverLearnTypography.textBody.scaled(by: preferences.size)
    }

    private var words: [ReadingWord] {
        readingWords(opened.current?.body ?? "")
    }

    var body: some View {
        ChildScaffold(identifier: "ecran-lecture", messageTick: reading.messageTick) {
            header
            StatusMessage(
                key: reading.errorKey, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur")
            toolbar
            comfort
            panel
            hint
            pager
            action
        }
        .task {
            // La voix est préparée une fois, dans la langue d'AFFICHAGE : un
            // texte français lu par une voix anglaise est méconnaissable.
            if speech == nil { speech = SpeechReader(locale: translator.locale) }
        }
        .onDisappear { speech?.stop() }
        .onChange(of: opened.page) { _, _ in
            // Tourner la page ARRÊTE la voix : sinon elle continue de lire la
            // page précédente, sous un texte qui a changé.
            speech?.stop()
        }
    }

    // ------------------------------------------------------------- l'en-tête

    @ViewBuilder private var header: some View {
        Button {
            reading.closeReader()
        } label: {
            Text(translator("common.back"))
        }
        .buttonStyle(SecondaryButtonStyle(scheme: scheme))
        .accessibilityIdentifier("bouton-retour-cours")

        Text(
            translator(
                "reading.page.counter",
                [
                    "current": .number(Double(opened.page)),
                    "total": .number(Double(opened.total)),
                ])
        )
        .font(.overlearnBody(OverLearnTypography.textBodySmall))
        .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
        .accessibilityIdentifier("compteur-page")

        // Les pastilles d'étiquette : matière, type, et la section d'une leçon
        // quand il y en a une. Elles DISENT ce qu'on lit, elles ne décorent pas.
        WrappingRow(spacing: OverLearnSpace.inlineSm, direction: direction) {
            tag(subjectName)
            tag(translator(opened.entry.resourceType.labelKey))
            if let kind = opened.current?.kind {
                tag(translator("lesson.kind.\(kind)"))
            }
        }

        Text(opened.entry.title)
            .titleStyle(OverLearnTypography.textTitle, scheme)
            .accessibilityAddTraits(.isHeader)

        if let heading = opened.current?.heading, !heading.isEmpty {
            Text(heading)
                .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                .accessibilityAddTraits(.isHeader)
        }
    }

    // ------------------------------------------------------- la barre d'outils

    @ViewBuilder private var toolbar: some View {
        WrappingRow(spacing: OverLearnSpace.inlineSm, direction: direction) {
            if speech?.isAvailable == false {
                // Une phrase, pas un bouton gris : l'enfant sait pourquoi il
                // n'entend rien, et il n'essaie pas trois fois.
                Text(translator("speech.unavailable"))
                    .font(.overlearnBody(OverLearnTypography.textBodySmall))
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                    .accessibilityIdentifier("voix-indisponible")
            } else {
                Button {
                    guard let speech else { return }
                    if speech.speaking == nil {
                        speech.readPage(
                            opened.current?.body ?? "", words: words,
                            rate: preferences.rate)
                    } else {
                        speech.stop()
                    }
                } label: {
                    Text(
                        speech?.speaking == nil
                            ? translator("speech.listen") : translator("speech.stop"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-ecouter")
            }

            Button {
                Task { await reading.smaller() }
            } label: {
                Text(translator("reading.size.smaller"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            // Le libellé visible est « A− » : VoiceOver, lui, doit entendre une
            // phrase.
            .accessibilityLabel(translator("reading.size.smaller.label"))
            .accessibilityIdentifier("bouton-texte-plus-petit")

            Button {
                Task { await reading.bigger() }
            } label: {
                Text(translator("reading.size.bigger"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityLabel(translator("reading.size.bigger.label"))
            .accessibilityIdentifier("bouton-texte-plus-grand")

            Button {
                Task { await reading.toggleDysFont() }
            } label: {
                // Le bouton ANNONCE ce qu'il va faire : « Police dys » quand on
                // ne l'a pas, « Police normale » quand on l'a. Un bouton qui
                // n'annonce pas son effet se touche une fois, puis plus jamais.
                Text(
                    preferences.font == ReadingPreferences.dysFont
                        ? translator("reading.font.dys.off") : translator("reading.font.dys"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-police-dys")
        }
    }

    // --------------------------------------------------- le panneau de texte

    /**
     LE TEXTE, MOT PAR MOT — et un seul arrêt pour les lecteurs d'écran.

     Chaque mot est touchable (toucher un mot le fait lire), mais le PANNEAU
     entier est un seul élément d'accessibilité qui porte la page en une phrase :
     sans cela, VoiceOver annoncerait cent cinquante boutons avant d'atteindre
     « Page suivante », et l'écran serait inutilisable au doigt comme au clavier.
     C'est la même décision que le `roving tabindex` du web, adaptée à iOS.
     */
    @ViewBuilder private var panel: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
            WrappingRow(spacing: 0, direction: direction) {
                ForEach(words) { word in
                    piece(word)
                }
            }
            .overlearnLeading(preferences.line, size: bodySize)
        }
        .padding(OverLearnComponent.panelPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: OverLearnComponent.panelRadius)
                .fill(OverLearnTheme.color(OverLearnComponent.panelBg, scheme))
        )
        // Le panneau se lit d'un bloc, avec son nom : « Texte à lire ».
        .accessibilityElement(children: .combine)
        .accessibilityLabel(translator("reading.panel"))
        .accessibilityValue(opened.current?.body ?? "")
        .accessibilityIdentifier("panneau-texte")
    }

    /**
     UN MORCEAU DE LA PAGE : un mot qui se touche, ou le blanc qui le suit.

     Découpé en vue à part pour une raison prosaïque mais réelle : écrite d'un
     seul tenant dans le panneau, l'expression dépassait ce que le compilateur
     Swift accepte de vérifier (« unable to type-check this expression in
     reasonable time »), et la compilation échouait.
     */
    @ViewBuilder private func piece(_ word: ReadingWord) -> some View {
        if word.isBreak {
            // LE BLANC ENTRE DEUX PARAGRAPHES, et rien d'autre : le texte du
            // morceau (« \n\n ») n'est pas rendu, sinon la rangée l'étale sur
            // la fin de la ligne et colle les deux paragraphes.
            Color.clear
                .frame(width: 0, height: OverLearnSpace.stackSm)
                .wrappingRowBreak()
                .accessibilityHidden(true)
        } else if word.isWord {
            Button {
                speech?.readWord(word, rate: preferences.rate)
            } label: {
                Text(word.text)
                    .font(.overlearn(preferences.font.family, bodySize))
                    .overlearnTracking(preferences.letter, size: bodySize)
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    .background(highlight(word))
            }
            .buttonStyle(.plain)
        } else {
            Text(word.text)
                .font(.overlearn(preferences.font.family, bodySize))
        }
    }

    /// Le mot que la voix prononce est SURLIGNÉ : suivre une voix à l'oreille
    /// seule demande exactement ce qu'un lecteur dys n'a pas.
    @ViewBuilder private func highlight(_ word: ReadingWord) -> some View {
        // Hors surlignage, rien n'est peint : `Color.clear` n'est pas un token
        // de la charte, et il n'y a pas de couleur « transparente » à inventer.
        if speech?.spokenWord == word.rank {
            RoundedRectangle(cornerRadius: OverLearnShape.radiusSmall)
                .fill(OverLearnTheme.color(OverLearnComponent.chipBg, scheme))
        }
    }

    /// Une pastille d'étiquette : elle DIT ce qu'on lit (la matière, le type, la
    /// section d'une leçon), et ne se touche pas. `Eyebrow` ne convient pas
    /// ici : elle prend toute la largeur, et la maquette en montre trois côte à
    /// côte.
    @ViewBuilder private func tag(_ text: String) -> some View {
        Text(text)
            .font(
                .overlearnBody(
                    OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
            )
            .foregroundStyle(OverLearnTheme.color(OverLearnComponent.chipFg, scheme))
            .padding(.vertical, OverLearnComponent.chipPaddingBlock)
            .padding(.horizontal, OverLearnComponent.chipPaddingInline)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.chipRadius)
                    .fill(OverLearnTheme.color(OverLearnComponent.chipBg, scheme))
            )
    }

    /**
     LE PANNEAU DE CONFORT, replié par défaut.

     La barre d'outils porte les deux gestes du milieu d'une lecture (la taille
     et la police) ; l'interligne, l'espacement des lettres et la vitesse de la
     voix sont des réglages qu'on fait une fois. Les mettre tous dans la barre
     aurait donné huit boutons au-dessus du texte — sur le web, ils vivent dans
     un écran de réglages à part (`/enfant/reglages`), et sur iOS ils sont ici,
     derrière un dépli, pour ne pas ajouter un écran à traverser.

     TOUT EST ENREGISTRÉ SUR LE PROFIL : l'enfant retrouve son confort sur
     l'ordinateur familial, et son frère garde le sien.
     */
    @ViewBuilder private var comfort: some View {
        DisclosureGroup(isExpanded: $showsComfort) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                stepper(
                    labelKey: "reading.line.height", identifier: "interligne",
                    canLower: preferences.line > ReadingComfort.line.lowerBound,
                    canRaise: preferences.line < ReadingComfort.line.upperBound
                ) { direction in
                    await reading.stepLine(direction)
                }
                stepper(
                    labelKey: "reading.letter.spacing", identifier: "espacement",
                    canLower: preferences.letter > ReadingComfort.letter.lowerBound,
                    canRaise: preferences.letter < ReadingComfort.letter.upperBound
                ) { direction in
                    await reading.stepLetter(direction)
                }
                stepper(
                    labelKey: "speech.rate", identifier: "vitesse",
                    canLower: preferences.rate > ReadingComfort.rate.lowerBound,
                    canRaise: preferences.rate < ReadingComfort.rate.upperBound
                ) { direction in
                    await reading.stepRate(direction)
                }

                // La police au long, et non le seul bouton « dys » de la barre :
                // les trois sont proposées, et aucune n'est présentée comme un
                // remède (ADR 0034).
                Text(translator("reading.font"))
                    .font(.overlearnBody(OverLearnTypography.textBodySmall))
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                WrappingRow(spacing: OverLearnSpace.inlineSm, direction: direction) {
                    ForEach(ReadingFont.allCases, id: \.rawValue) { font in
                        Button {
                            Task { await reading.apply(preferences.with(font: font)) }
                        } label: {
                            Text(translator(font.labelKey))
                                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                                .padding(.vertical, OverLearnComponent.chipPaddingBlock)
                                .padding(.horizontal, OverLearnComponent.chipPaddingInline)
                                .frame(minHeight: OverLearnSize.touchTarget)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(
                            OverLearnTheme.color(
                                preferences.font == font
                                    ? OverLearnComponent.chipFg : .textSecondary, scheme)
                        )
                        .background(police(font))
                        .accessibilityAddTraits(
                            preferences.font == font ? [.isButton, .isSelected] : .isButton)
                        .accessibilityIdentifier("police-\(font.rawValue)")
                    }
                }
            }
            .padding(.top, OverLearnSpace.stackSm)
        } label: {
            Text(translator("reading.settings"))
                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                .frame(minHeight: OverLearnSize.touchTarget)
        }
        .accessibilityIdentifier("confort-de-lecture")
    }

    @ViewBuilder private func police(_ font: ReadingFont) -> some View {
        if preferences.font == font {
            RoundedRectangle(cornerRadius: OverLearnComponent.chipRadius)
                .fill(OverLearnTheme.color(OverLearnComponent.chipBg, scheme))
        }
    }

    /**
     UN RÉGLAGE, DEUX BOUTONS, ET SON NOM À CÔTÉ.

     Pas de curseur : un curseur se manque au doigt, et la charte dys demande
     des cibles de 44 points. Le bouton qui ne peut plus rien faire est
     DÉSACTIVÉ plutôt que silencieux — un bouton qui ne répond pas se touche
     trois fois.
     */
    @ViewBuilder private func stepper(
        labelKey: String, identifier: String, canLower: Bool, canRaise: Bool,
        _ action: @escaping (Double) async -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
            Text(translator(labelKey))
                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
            WrappingRow(spacing: OverLearnSpace.inlineSm, direction: direction) {
                Button {
                    Task { await action(-1) }
                } label: {
                    Text(translator("reading.size.smaller"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(!canLower)
                .accessibilityLabel(translator("reading.size.smaller.label"))
                .accessibilityIdentifier("bouton-\(identifier)-moins")

                Button {
                    Task { await action(1) }
                } label: {
                    Text(translator("reading.size.bigger"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(!canRaise)
                .accessibilityLabel(translator("reading.size.bigger.label"))
                .accessibilityIdentifier("bouton-\(identifier)-plus")
            }
        }
    }

    @ViewBuilder private var hint: some View {
        ChildProse(
            text: translator("reading.word.hint"), scheme: scheme,
            size: OverLearnTypography.textBodySmall, color: .textSecondary)
    }

    // ------------------------------------------------------------- tourner

    @ViewBuilder private var pager: some View {
        ProgressTrack(progress: Double(opened.page) / Double(opened.total), scheme: scheme)

        WrappingRow(spacing: OverLearnSpace.inlineSm, direction: direction) {
            Button {
                Task { await reading.previousPage() }
            } label: {
                Text(translator("reading.page.previous"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .disabled(opened.isFirst || reading.isWorking)
            .accessibilityIdentifier("bouton-page-precedente")
        }
    }

    /**
     L'ACTION QUI FAIT AVANCER, ET IL N'Y EN A QU'UNE.

     Tant qu'il reste une page : « Page suivante ». Sur la dernière, deux cas,
     et l'accent suit celui qui fait avancer :

     - le texte porte des questions → « Passer aux questions » prend l'accent,
       et « Retour aux cours » passe au contour. C'est le pont entre le lecteur
       et l'entraînement : un enfant qui finit une leçon doit avoir quelque part
       où aller ;
     - il n'en porte pas (une leçon, ou un texte sans question publiée) →
       « Retour aux cours » garde l'accent, et aucun bouton ne promet des
       questions qui n'existent pas.

     LE COMPTE VIENT DE LA BASE (`ReadingStore.questionCount`), pas d'une
     supposition sur le type de ressource.
     */
    @ViewBuilder private var action: some View {
        if opened.isLast {
            ChildProse(text: translator("reading.finished"), scheme: scheme)
            if reading.questionCount > 0 {
                Button(action: startQuestions) {
                    Text(translator("reading.to.questions"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .disabled(reading.isWorking)
                .accessibilityIdentifier("bouton-passer-aux-questions")
            }
            Button {
                reading.closeReader()
            } label: {
                Text(translator("courses.title"))
            }
            .buttonStyle(
                reading.questionCount > 0
                    ? AnyButtonStyle(SecondaryButtonStyle(scheme: scheme))
                    : AnyButtonStyle(AccentButtonStyle(scheme: scheme))
            )
            .accessibilityIdentifier("bouton-fin-lecture")
        } else {
            Button {
                Task { await reading.nextPage() }
            } label: {
                Text(translator("reading.page.next"))
            }
            .buttonStyle(AccentButtonStyle(scheme: scheme))
            .disabled(reading.isWorking)
            .accessibilityIdentifier("bouton-page-suivante")
        }
    }
}
