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
    /**
     ON VIENT D'UNE SÉRIE, et l'action principale RAMÈNE à la question.

     `nil` veut dire « on lit pour lire » : le lecteur propose alors d'ouvrir
     les questions du texte. Non `nil`, il ne les ouvre PAS — une seconde série
     laisserait la première en cours et compterait le travail deux fois. C'est
     mot pour mot ce que fait le web (`back ? … : exercises.length > 0 ? …`).
     */
    let backToQuestions: (() -> Void)?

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

        illustration

        if let heading = opened.current?.heading, !heading.isEmpty {
            Text(heading)
                .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                .accessibilityAddTraits(.isHeader)
        }
    }

    // ---------------------------------------------------------- l'illustration

    /**
     L'ILLUSTRATION, QUAND LA BASE EN REND UNE — ET RIEN DANS LES TROIS AUTRES CAS.

     PLACÉE SOUS LE TITRE, comme sur le web : elle annonce le texte, elle ne
     l'interrompt pas. En pleine largeur du lecteur, hauteur libre : aucune
     hauteur n'est écrite ici, c'est la proportion de l'image qui décide. Une
     hauteur fixe recadrerait un dessin dont on ne sait rien, et le rayon est
     celui des cartes (`cardRadius`), pour que l'image appartienne à la page.

     CE QUI EST DIT À VOICEOVER. La description vient de la base et voyage avec
     le chemin : c'est elle qui devient `accessibilityLabel`. Quand elle manque,
     l'image est MASQUÉE au lecteur d'écran plutôt que nommée par son fichier —
     « h1/image-publiee.jpg » n'apprend rien à un enfant, et le faire lire
     serait pire que le silence.

     L'ATTENTE NE DIT RIEN NON PLUS. Pendant le chargement, une zone neutre
     tient la place sans texte et sans promesse ; elle est masquée au lecteur
     d'écran, parce qu'annoncer « image en cours de chargement » à un enfant qui
     écoute un texte le détourne de sa lecture pour un détail qu'il ne contrôle
     pas. Et si le chargement échoue, l'écran retombe sur le rendu de
     « pas d'illustration » : le texte reste lisible, l'image disparaît.
     */
    @ViewBuilder private var illustration: some View {
        switch opened.picture {
        case .shown(let bytes):
            if let image = UIImage(data: bytes) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: OverLearnComponent.cardRadius))
                    .accessibilityIdentifier("illustration-ressource")
                    .modifier(
                        IllustrationDescription(
                            alt: opened.illustration?.isDescribed == true
                                ? opened.illustration?.alt : nil))
            }
        case .loading:
            // UN TOURNIQUET, PAS UN CADRE RÉSERVÉ.
            //
            // Réserver la place de l'image demanderait de connaître sa
            // proportion avant de l'avoir reçue — donc d'inventer un rapport
            // dans le code, ce qu'aucun token ne dit et qu'aucune charte n'a
            // décidé. Le web ne la réserve pas davantage (`height: auto`) :
            // l'image arrive et la page se recompose. Le tourniquet occupe donc
            // une ligne, et disparaît.
            ProgressView()
                .tint(OverLearnTheme.color(.textSecondary, scheme))
                .accessibilityHidden(true)
                .accessibilityIdentifier("illustration-attente")
        case .none, .failed:
            EmptyView()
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
    /// Le panneau de confort, replié : il vit dans `ComfortPanel`, partagé avec
    /// l'écran de réglages de l'enfant. Deux rendus du même réglage finiraient
    /// par proposer deux crans différents.
    @ViewBuilder private var comfort: some View {
        ComfortPanel(
            reading: reading, translations: translations, collapsible: true,
            isExpanded: $showsComfort)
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
        if let backToQuestions {
            // VENU D'UNE SÉRIE : le retour aux questions est offert À CHAQUE
            // PAGE, et pas seulement à la fin. L'enfant relit le passage qui
            // lui manquait, puis revient répondre — lui faire d'abord tourner
            // les pages jusqu'au bout serait le punir d'avoir relu.
            Button(action: backToQuestions) {
                Text(translator("reading.back.to.questions"))
            }
            .buttonStyle(AccentButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-revenir-aux-questions")
            if !opened.isLast {
                Button {
                    Task { await reading.nextPage() }
                } label: {
                    Text(translator("reading.page.next"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(reading.isWorking)
                .accessibilityIdentifier("bouton-page-suivante")
            }
        } else if opened.isLast {
            ChildProse(text: translator("reading.finished"), scheme: scheme)
            if reading.questionCount > 0 {
                Button(action: startQuestions) {
                    Text(translator("reading.to.questions"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .disabled(reading.isWorking)
                .accessibilityIdentifier("bouton-passer-aux-questions")
            }
            /*
              LA SORTIE DE LA LECTURE DIT CE QU'ELLE FAIT (défaut D1 de
              `docs/ios/audit-i4.md`).

              Ce bouton affichait `courses.title`, c'est-à-dire « Cours » : le
              TITRE de l'onglet, et l'étiquette du bouton d'entrée sur
              l'accueil. Au bout d'un texte, le grand bouton corail — celui que
              la charte réserve à ce qui fait avancer — portait donc un nom de
              rubrique, qui ne dit ni qu'on sort ni où l'on va. Et Aïda ne
              pouvait renommer aucun des trois sans renommer les deux autres,
              sans que rien dans l'administration le laisse deviner.

              `common.back` est la clé que le WEB emploie au même endroit
              (`components/reading-screen.tsx`, « l'action principale »), et
              c'est aussi celle que l'en-tête de cet écran porte déjà. Les deux
              clients disent donc le même mot sur le même contrôle, et la
              barrière « lecture-parité » refuse qu'ils divergent à nouveau.

              Une clé propre à cette sortie (par exemple
              `reading.back.to.courses`, sur le modèle de
              `reading.back.to.questions`) reste préférable à terme : elle
              laisserait Aïda écrire « Revenir aux cours ». Elle se décide avec
              elle et s'écrit en base d'abord — ce lot ne l'invente pas, et la
              PR la propose.
            */
            Button {
                reading.closeReader()
            } label: {
                Text(translator("common.back"))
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

/**
 LE DÉTOUR PAR LE TEXTE, PENDANT UNE SÉRIE.

 Un enfant qui répond à une question de compréhension peut vouloir relire le
 texte. Le web lui donne un lien (`practice.reread`) vers le lecteur, avec
 l'adresse de retour ; iOS pose cet écran DEVANT la série, qui ne bouge pas.

 CE QUI EST PROPRE À CET ÉCRAN, et qui justifie qu'il existe : le texte peut
 ne pas s'ouvrir. Il a pu être dépublié depuis que la question a été écrite, ou
 sortir du niveau de l'enfant. L'écran le DIT, avec le retour aux questions à
 côté — au lieu de laisser l'enfant devant une bibliothèque qu'il n'a pas
 demandée, ou devant rien.
 */
struct RereadView: View {
    let reading: ReadingStore
    let translations: TranslationStore
    let subjectName: (String) -> String
    let back: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let opened = reading.reading {
            ReadingView(
                reading: reading, opened: opened, translations: translations,
                subjectName: subjectName(opened.entry.subjectCode),
                // Le pont vers une NOUVELLE série n'existe pas ici : il y en a
                // déjà une en cours.
                startQuestions: {},
                backToQuestions: back)
        } else {
            ChildScaffold(identifier: "ecran-relecture", messageTick: reading.messageTick) {
                StatusMessage(
                    key: reading.errorKey, tone: .error,
                    translator: translations.translator, scheme: scheme,
                    identifier: "message-erreur")

                Button(action: back) {
                    Text(translations.translator("reading.back.to.questions"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-revenir-aux-questions")
            }
        }
    }
}

/**
 CE QUE VOICEOVER DIT D'UNE ILLUSTRATION — OU SON SILENCE.

 Avec une description, l'image est une image : elle porte le trait `.isImage` et
 la description écrite par Aïda, dans la langue d'affichage.

 Sans description, elle est MASQUÉE. C'est le choix important de ce modificateur,
 et il va contre l'instinct : laisser l'image visible au lecteur d'écran ferait
 lire son nom de fichier par VoiceOver, ou un « image » seul qui interrompt la
 lecture sans rien apprendre. Une illustration qu'on ne sait pas décrire est
 décorative malgré elle, et une image décorative se tait.
 */
private struct IllustrationDescription: ViewModifier {
    let alt: String?

    func body(content: Content) -> some View {
        if let alt, !alt.isEmpty {
            content
                .accessibilityElement()
                .accessibilityAddTraits(.isImage)
                .accessibilityLabel(alt)
        } else {
            content.accessibilityHidden(true)
        }
    }
}
