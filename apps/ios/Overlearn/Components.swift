import OverlearnKit
import SwiftUI

/**
 LES COMPOSANTS, HABILLÉS PAR LA COUCHE COMPOSANT DES TOKENS.

 Aucune couleur, aucune taille, aucun espacement n'est écrit ici : tout vient
 d'`OverLearnComponent`, qui pointe vers la couche semantic, qui pointe vers les
 primitives (ADR 0003). C'est la seule raison pour laquelle Aïda peut changer le
 corail sans qu'on relise un écran.

 Les règles dys de la charte sont tenues ici, une fois pour toutes : cible
 tactile de 44 points, interligne de 1,6 à 1,9, ni italique, ni capitales, ni
 texte justifié.
 */

/// Le bouton qui FAIT AVANCER. Corail, et un seul par écran : c'est la règle
/// « un seul accent par écran » de la charte.
struct AccentButtonStyle: ButtonStyle {
    let scheme: ColorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.overlearnBody(OverLearnTypography.textBody, OverLearnTypography.weightMedium))
            .foregroundStyle(OverLearnTheme.color(OverLearnComponent.buttonAccentFg, scheme))
            .padding(.vertical, OverLearnComponent.buttonPaddingBlock)
            .padding(.horizontal, OverLearnComponent.buttonPaddingInline)
            .frame(maxWidth: .infinity, minHeight: OverLearnComponent.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.buttonRadius)
                    .fill(
                        OverLearnTheme.color(
                            configuration.isPressed
                                ? OverLearnComponent.buttonAccentBgHover
                                : OverLearnComponent.buttonAccentBg,
                            scheme))
            )
            .opacity(isEnabled ? 1 : 0.6)
            .animation(.easeOut(duration: OverLearnMotion.durationFast), value: configuration.isPressed)
    }
}

/**
 UN STYLE DE BOUTON EFFACÉ — pour en choisir un à l'exécution.

 SwiftUI veut un type de style connu à la compilation. Or un écran a parfois
 besoin de choisir : à la fin d'une lecture, « Retour aux cours » prend l'accent
 quand il n'y a pas de questions, et le contour quand « Passer aux questions »
 le prend. Deux boutons superposés sous un `if` diraient la même chose, mais
 l'un des deux perdrait son identifiant de test à chaque bascule.

 Cette enveloppe ne porte AUCUNE valeur : les deux styles qu'elle transporte
 restent ceux des tokens.
 */
struct AnyButtonStyle: ButtonStyle {
    private let build: (Configuration) -> AnyView

    init<S: ButtonStyle>(_ style: S) {
        build = { configuration in AnyView(style.makeBody(configuration: configuration)) }
    }

    func makeBody(configuration: Configuration) -> some View {
        build(configuration)
    }
}

/// Le bouton qui n'avance pas : contour, jamais corail.
struct SecondaryButtonStyle: ButtonStyle {
    let scheme: ColorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .secondaryButtonLook(scheme)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

extension View {
    /// L'habit de ce bouton, pour un `Menu` : lui ne prend pas de `ButtonStyle`.
    func secondaryButtonLook(_ scheme: ColorScheme) -> some View {
        self
            .font(.overlearnBody(OverLearnTypography.textBody, OverLearnTypography.weightMedium))
            .foregroundStyle(OverLearnTheme.color(OverLearnComponent.buttonSecondaryFg, scheme))
            .padding(.vertical, OverLearnComponent.buttonPaddingBlock)
            .padding(.horizontal, OverLearnComponent.buttonPaddingInline)
            .frame(maxWidth: .infinity, minHeight: OverLearnComponent.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.buttonRadius)
                    .fill(OverLearnTheme.color(OverLearnComponent.buttonSecondaryBg, scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: OverLearnComponent.buttonRadius)
                    .strokeBorder(
                        OverLearnTheme.color(OverLearnComponent.buttonSecondaryBorder, scheme),
                        lineWidth: OverLearnShape.borderControl)
            )
    }
}

/**
 CE QU'iOS DOIT CROIRE DU CHAMP — et le défaut n'est pas « rien de précisé ».

 Un `SecureField` dont `textContentType` vaut `nil` est, pour iOS, un champ de
 mot de passe : le système propose de l'ENREGISTRER dans le trousseau, puis de
 le REMPLIR d'un seul geste la fois suivante. Appliqué au code parental, cela
 détruit le verrou — l'enfant qui tient le téléphone n'a plus qu'à toucher la
 suggestion au-dessus du clavier (constat C2 de la recette du 2026-12-08).

 D'où un défaut sûr : `aucun`. Un champ ajouté sans y penser ne proposera rien.
 Les trois autres cas sont des OPT-IN, écrits au site d'appel.
 */
enum TokenFieldFill {
    /// Ni enregistrement proposé, ni remplissage automatique. LE DÉFAUT.
    case aucun
    /// Le mot de passe du compte : le gestionnaire du parent peut le remplir.
    case motDePasseExistant
    /// Un mot de passe que le parent choisit : iOS peut en proposer un fort.
    case nouveauMotDePasse
    /// L'adresse électronique du compte.
    case adresse
    /// Le code du second facteur : iOS peut proposer celui de l'application
    /// Mots de passe. Jamais pour le code parental (voir `aucun`).
    case codeUnique

    var contentType: UITextContentType? {
        switch self {
        /*
          UN TYPE DE CONTENU VIDE, ET C'EST VOLONTAIRE.

          iOS n'a pas de valeur « ce champ n'est rien ». Ce qu'il a, c'est une
          règle : le remplissage de mot de passe n'est proposé que sur un champ
          sécurisé dont le type de contenu est absent ou lié au mot de passe.
          Un type PRÉSENT mais vide sort donc le champ de cette famille sans
          l'inscrire dans une autre.

          POURQUOI PAS `.oneTimeCode`, qui enlève aussi la proposition
          d'enregistrement : il la remplace par une autre. iOS allume alors le
          remplissage de code reçu — la barre « Depuis Messages » au-dessus du
          clavier, et la tentative de recopier dans le champ le dernier code
          arrivé par SMS. Le code parental n'arrive par aucun SMS : le parent
          se verrait proposer un code étranger à portée de doigt, et la
          consigne « aucun remplissage automatique » serait tenue à moitié.

          POURQUOI PAS un type sans rapport (`.name`, `.nickname`) : ils
          déclenchent les suggestions de contacts, soit un remplissage de plus.
        */
        case .aucun: return UITextContentType(rawValue: "")
        case .motDePasseExistant: return .password
        case .nouveauMotDePasse: return .newPassword
        case .adresse: return .emailAddress
        case .codeUnique: return .oneTimeCode
        }
    }
}

/// Un champ de saisie. La hauteur vient du token de contrôle, donc au-dessus de
/// la cible tactile de la charte.
struct TokenField: View {
    let titleKey: String
    /// Une étiquette composée de deux textes, déjà traduite.
    var title: String?
    /// Les trous de l'étiquette : « Proposition {n} ».
    var titleVars: MessageVars?
    let text: Binding<String>
    let translator: Translator
    let scheme: ColorScheme
    var isSecure = false
    var keyboard: UIKeyboardType = .default
    /// Ce qu'iOS peut enregistrer ou remplir. Voir `TokenFieldFill`.
    var remplissage: TokenFieldFill = .aucun
    /// La majuscule automatique. `.never` par défaut — une adresse et un code
    /// n'en veulent pas ; un prénom, oui, et il le dit au site d'appel.
    var capitalisation: TextInputAutocapitalization = .never
    /// Au-delà d'une ligne, le champ grandit avec le texte et la touche Retour va
    /// à la ligne. Il commence à cette hauteur.
    var lines = 1
    /// De la prose à rédiger : le correcteur du téléphone y est utile. Partout
    /// ailleurs (adresse, code, identifiant) il abîme la saisie.
    var corrects = false
    var identifier: String

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
            Text(title ?? translator(titleKey, titleVars))
                .font(.overlearnBody(OverLearnTypography.textLabel, OverLearnTypography.weightMedium))
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
            Group {
                if isSecure {
                    SecureField("", text: text)
                } else if lines > 1 {
                    TextField("", text: text, axis: .vertical)
                        .lineLimit(lines...)
                        .padding(.vertical, OverLearnSpace.stackSm)
                } else {
                    TextField("", text: text)
                }
            }
            /*
              LES QUATRE RÉGLAGES DE SAISIE SONT POSÉS SUR LE `Group`, DONC SUR
              LES DEUX BRANCHES.

              Ils ne l'étaient que sur la branche `TextField`. Conséquence
              mesurée (constats C1 et C2) : les DIX champs de code parental de
              l'application sont `isSecure`, donc le `keyboard: .numberPad`
              écrit à chacun de leurs sites d'appel était silencieusement jeté
              — un clavier de lettres pour saisir quatre chiffres —, et aucun
              type de contenu n'était posé, donc iOS proposait d'enregistrer le
              code parental comme un mot de passe.

              Un modificateur écrit dans une seule branche d'un `if` est un
              réglage qui ne s'applique qu'à la moitié des cas, sans que rien
              ne le signale. Ici il n'y a plus de branche à oublier.
            */
            .keyboardType(keyboard)
            .textContentType(remplissage.contentType)
            .textInputAutocapitalization(capitalisation)
            .autocorrectionDisabled(!corrects)
            .font(.overlearnBody(OverLearnTypography.textBody))
            .foregroundStyle(OverLearnTheme.color(OverLearnComponent.fieldFg, scheme))
            .padding(.horizontal, OverLearnSpace.inlineMd)
            .frame(minHeight: OverLearnSize.control)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.fieldRadius)
                    .fill(OverLearnTheme.color(OverLearnComponent.fieldBg, scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: OverLearnComponent.fieldRadius)
                    .strokeBorder(
                        OverLearnTheme.color(OverLearnComponent.fieldBorder, scheme),
                        lineWidth: OverLearnShape.borderHairline)
            )
            // L'étiquette est déjà au-dessus du champ : VoiceOver doit la lire
            // AVEC le champ, sinon il annonce « champ de texte » et rien de plus.
            .accessibilityLabel(title ?? translator(titleKey, titleVars))
            .accessibilityIdentifier(identifier)
        }
    }
}

/// Une carte : fond, rayon et ombre de token.
struct TokenCard<Content: View>: View {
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
                        OverLearnTheme.color(OverLearnComponent.cardBorder, scheme),
                        lineWidth: OverLearnShape.borderHairline)
            )
            .overlearnShadow(OverLearnComponent.cardShadow, scheme)
    }
}

extension View {
    /// Le fond de page de la charte : un gris chaud, JAMAIS un blanc pur
    /// (lisibilité dys). La valeur vient du token, donc d'Aïda.
    func pageBackground(_ scheme: ColorScheme) -> some View {
        background(
            OverLearnTheme.color(OverLearnComponent.bubbleBg, scheme)
                .ignoresSafeArea()
        )
    }

    /// Un titre de la charte : Fraunces, et seulement pour les titres.
    func titleStyle(_ size: OverLearnTextSize, _ scheme: ColorScheme) -> some View {
        font(.overlearnTitle(size))
            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
            // Ni italique, ni capitales, ni justification : les trois interdits
            // dys de la charte. `.leading` est l'alignement, pas une décoration.
            .multilineTextAlignment(.leading)
    }
}

// ---------------------------------------------------------------------------
// AJOUTS DE LA PHASE I2 (espace parent).
//
// Mêmes règles qu'au-dessus, et pour les mêmes raisons : pas une couleur, pas
// une taille, pas un espacement écrit ici. Tout vient de la couche composant.
// ---------------------------------------------------------------------------

/**
 Le bouton d'un geste DESTRUCTEUR.

 Il n'est pas corail, et c'est une décision de charte, pas une préférence : le
 corail habille le bouton qui fait AVANCER, et un seul par écran. Supprimer un
 profil n'est pas avancer. Le ton d'erreur des tokens dit « attention » sans
 emprunter l'accent du produit — et le LIBELLÉ dit ce que le bouton fait
 (« Oui, supprimer ce profil »), parce que la couleur seule n'informe personne.
 */
struct DangerButtonStyle: ButtonStyle {
    let scheme: ColorScheme
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.overlearnBody(OverLearnTypography.textBody, OverLearnTypography.weightMedium))
            .foregroundStyle(OverLearnTheme.color(.feedbackErrorOnSolid, scheme))
            .padding(.vertical, OverLearnComponent.buttonPaddingBlock)
            .padding(.horizontal, OverLearnComponent.buttonPaddingInline)
            .frame(maxWidth: .infinity, minHeight: OverLearnComponent.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.buttonRadius)
                    .fill(OverLearnTheme.color(.feedbackErrorSolid, scheme))
            )
            .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.6)
    }
}

/**
 UN MESSAGE DE REFUS OU DE SUCCÈS, à partir d'une CLÉ.

 Il ne prend jamais un message, seulement une clé `ui_strings` : c'est la seule
 façon qu'Aïda puisse corriger une phrase sans qu'on recompile.

 CE QU'IL NE FAIT PAS, ET LE COMMENTAIRE D'AVANT L'AFFIRMAIT : il ne s'annonce
 pas. `.isStaticText` dit à VoiceOver COMMENT lire cet élément quand on l'y
 amène ; il ne déclenche aucune annonce à l'apparition. Un parent qui navigue à
 la voix n'apprend donc le refus qu'en balayant l'écran jusqu'à lui. Le
 défilement automatique ajouté le 2026-12-08 (`PageScaffold.messageTick`) règle
 le cas de l'œil, pas celui de l'oreille : annoncer demande
 `UIAccessibility.post(notification: .announcement, …)`, donc un essai réel avec
 VoiceOver, donc un lot à soi — c'est relevé dans le rapport, pas corrigé ici à
 l'aveugle.
 */
struct StatusMessage: View {
    enum Tone { case error, success, info, warning }

    let key: String?
    /// Les trous de la phrase, pour un message qui compte.
    var vars: MessageVars?
    let tone: Tone
    let translator: Translator
    let scheme: ColorScheme
    var identifier: String?
    /**
     CE QU'IL Y A À REFAIRE, QUAND REFAIRE A UN SENS (I9).

     Laissé à `nil` partout ailleurs, et ce n'est pas un oubli : sous un refus
     du serveur — un abonnement expiré, un profil qui n'est pas à ce compte —,
     un bouton « Réessayer » invite à retaper le même mur. Il n'apparaît donc
     que là où l'appelant sait que la demande n'est JAMAIS ARRIVÉE, et sait quoi
     redemander.

     Pas de nouvelle tentative automatique : c'est un geste, pas une boucle. Un
     écran qui se relance seul devant un réseau coupé vide la batterie et
     n'apprend rien à l'enfant, qui voit un tourniquet revenir sans comprendre.
     */
    var retry: (() -> Void)?

    private var colours: (OverLearnTheme.ColorToken, OverLearnTheme.ColorToken) {
        switch tone {
        case .error: return (.feedbackErrorBg, .feedbackErrorFg)
        case .success: return (.feedbackSuccessBg, .feedbackSuccessFg)
        case .info: return (.feedbackInfoBg, .feedbackInfoFg)
        case .warning: return (.feedbackWarningBg, .feedbackWarningFg)
        }
    }

    var body: some View {
        if let key, !key.isEmpty {
            let (background, foreground) = colours
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                // LA CLÉ PEUT ÊTRE UNE CLÉ ATTENDUE (I9) : cet écran ne sait
                // pas laquelle il affiche, donc il demande toujours avec le
                // repli que la table nomme. Pour une clé ordinaire, `fallback`
                // rend la clé elle-même et rien ne change.
                Text(
                    vars.map { translator(key, $0) }
                        ?? translator(key, orElse: OverlearnErrorKeys.fallback(for: key))
                )
                    .font(.overlearnBody(OverLearnTypography.textBodySmall))
                    .foregroundStyle(OverLearnTheme.color(foreground, scheme))
                    .overlearnLeading(
                        OverLearnTypography.leadingBody, size: OverLearnTypography.textBodySmall)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityIdentifier(
                        identifier ?? "message-\(tone == .error ? "erreur" : "info")")

                if let retry {
                    Button(action: retry) {
                        // LA CLÉ EST ATTENDUE DE LA BASE. Son repli dit ce
                        // que le bouton FAIT (« Réessayer ») : voir
                        // `OverlearnErrorKeys.awaited` pour l'emprunt et sa
                        // date de péremption. Rien n'est inventé en dur.
                        Text(
                            translator(
                                OverlearnErrorKeys.retry,
                                orElse: OverlearnErrorKeys.fallback(
                                    for: OverlearnErrorKeys.retry)))
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("bouton-reessayer")
                }
            }
            .padding(.vertical, OverLearnSpace.stackSm)
            .padding(.horizontal, OverLearnSpace.inlineMd)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.panelRadius)
                    .fill(OverLearnTheme.color(background, scheme))
            )
        }
    }
}

/// « Ceci s'ouvre » : un chevron vers le bas, le seul que le registre d'icônes
/// admette, parce qu'il dit la même chose dans une langue écrite de droite à gauche.
struct MenuMark: View {
    let scheme: ColorScheme

    private struct Chevron: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            return path
        }
    }

    var body: some View {
        Chevron()
            .stroke(
                OverLearnTheme.color(.textSecondary, scheme),
                style: StrokeStyle(
                    lineWidth: OverLearnShape.borderControl, lineCap: .round, lineJoin: .round)
            )
            .frame(width: OverLearnSize.icon / 2, height: OverLearnSize.icon / 4)
            .accessibilityHidden(true)
    }
}

/**
 Un choix dans une liste (niveau scolaire, langue).

 `Picker` avec le style `.menu` plutôt qu'une roue : la roue prend la moitié de
 l'écran pour douze niveaux, et son libellé courant n'est pas lisible par
 VoiceOver sans la déplier. Le menu annonce « Niveau scolaire, CM1, bouton ».
 */
struct TokenPicker: View {
    let titleKey: String
    var titleVars: MessageVars?
    let selection: Binding<String>
    let options: [(value: String, label: String)]
    let translator: Translator
    let scheme: ColorScheme
    /// La phrase d'aide, déjà traduite, sous le champ.
    var hint: String?
    var identifier: String

    private var chosen: String {
        options.first { $0.value == selection.wrappedValue }?.label ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
            Text(translator(titleKey, titleVars))
                .font(
                    .overlearnBody(
                        OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
                )
                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))

            // La valeur est dessinée ICI, et non par le `Picker` : iOS l'écrit dans
            // sa propre police et ajoute son retrait au nôtre, si bien qu'une liste
            // n'était pas alignée sur le champ de texte du dessus.
            Menu {
                Picker(translator(titleKey, titleVars), selection: selection) {
                    ForEach(options, id: \.value) { option in
                        Text(option.label).tag(option.value)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            } label: {
                HStack(spacing: OverLearnSpace.inlineSm) {
                    Text(chosen)
                        .font(.overlearnBody(OverLearnTypography.textBody))
                        .foregroundStyle(OverLearnTheme.color(OverLearnComponent.fieldFg, scheme))
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    MenuMark(scheme: scheme)
                }
                .padding(.horizontal, OverLearnSpace.inlineMd)
                .padding(.vertical, OverLearnSpace.stack2xs)
                .frame(maxWidth: .infinity, minHeight: OverLearnSize.control)
                .contentShape(Rectangle())
            }
            .background(
                RoundedRectangle(cornerRadius: OverLearnComponent.fieldRadius)
                    .fill(OverLearnTheme.color(OverLearnComponent.fieldBg, scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: OverLearnComponent.fieldRadius)
                    .strokeBorder(
                        OverLearnTheme.color(OverLearnComponent.fieldBorder, scheme),
                        lineWidth: OverLearnShape.borderHairline)
            )
            .accessibilityLabel(translator(titleKey, titleVars))
            .accessibilityValue(chosen)
            .accessibilityIdentifier(identifier)

            if let hint {
                Text(hint)
                    .font(.overlearnBody(OverLearnTypography.textMeta))
                    .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                    .overlearnLeading(
                        OverLearnTypography.leadingBody, size: OverLearnTypography.textMeta)
                    .accessibilityIdentifier("\(identifier)-aide")
            }
        }
    }
}

/**
 Une case à cocher.

 `Toggle` et non une image que l'on tape : le `Toggle` porte déjà le trait
 d'accessibilité « interrupteur » et son état, et il suit le réglage de taille
 de texte. La cible tactile vient du token, comme partout.
 */
struct TokenCheckbox: View {
    var titleKey = ""
    /// Une étiquette déjà traduite, quand sa clé se compose.
    var title: String?
    let isOn: Binding<Bool>
    let translator: Translator
    let scheme: ColorScheme
    var identifier: String

    var body: some View {
        Toggle(isOn: isOn) {
            Text(title ?? translator(titleKey))
                .font(.overlearnBody(OverLearnTypography.textBodySmall))
                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                .overlearnLeading(
                    OverLearnTypography.leadingBody, size: OverLearnTypography.textBodySmall)
        }
        .tint(OverLearnTheme.color(.brandPrimary, scheme))
        .frame(minHeight: OverLearnSize.touchTarget)
        .accessibilityIdentifier(identifier)
    }
}

/// Un intertitre de section. Fraunces, parce que c'est un titre.
struct SectionTitle: View {
    var key = ""
    /// Un titre qui n'est pas une phrase d'interface : le nom d'une ligne.
    var title: String?
    let translator: Translator
    let scheme: ColorScheme

    var body: some View {
        Text(title ?? translator(key))
            .font(.overlearnTitle(OverLearnTypography.textCardTitle))
            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}

/**
 LA COQUILLE D'UN ÉCRAN : gouttière, largeur de lecture, défilement.

 Elle existe pour qu'aucun écran n'écrive sa propre marge. La largeur bornée
 (`formMeasure`) est ce qui rend les mêmes écrans lisibles sur iPad sans écran
 spécifique (ADR 0047) : un formulaire étalé sur 1 024 points donne des lignes
 que l'œil ne suit plus.
 */
struct PageScaffold<Content: View>: View {
    let titleKey: String
    /// Les trous du titre, pour les pages qui nomment un enfant.
    var titleVars: MessageVars?
    /// Un titre qui n'est PAS une phrase d'interface : celui d'un texte légal
    /// vient du document. `titleKey` tient la place tant qu'il n'est pas lu.
    var title: String?
    let translator: Translator
    let scheme: ColorScheme
    var identifier: String
    var introKey: String?
    /**
     LE COMPTEUR DE MESSAGES DU MODÈLE — et pourquoi un écran en a besoin.

     Les bannières de refus et de succès sont posées en HAUT de la page ; les
     boutons qui les provoquent sont en BAS, derrière une carte, un formulaire
     et une zone sensible. La base refusait avec OL004, le message existait, et
     il était deux écrans plus haut : le parent ne voyait rien et concluait que
     son geste n'avait rien fait (constats C6 et C7 de la recette du
     2026-12-08). La suppression d'un profil a « échoué en silence » pour cette
     raison.

     POURQUOI REMONTER PLUTÔT QU'UNE BANNIÈRE À CHAQUE CARTE. Le modèle porte
     UN refus, pas un par carte : une bannière locale devrait deviner à quel
     geste le refus appartient, et deux cartes afficheraient le même message.
     On garde une seule source de vérité et on amène l'œil à elle.

     Laisser `nil` pour un écran sans message (les licences, par exemple) :
     rien ne se passe alors.
     */
    var messageTick: Int?
    /// L'`id` du bloc qui porte le message, quand il n'est pas en haut de page :
    /// un code refusé se dit à côté du champ où l'on va retaper.
    var messageAnchor: String?
    @ViewBuilder var content: Content

    /// L'ancre du haut de page. Posée sur l'en-tête, qui est le premier enfant
    /// de la pile : remonter jusqu'à lui met le titre en haut, et la bannière
    /// juste en dessous.
    private static var hautDePage: String { "haut-de-page" }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackLg) {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                        Text(title ?? translator(titleKey, titleVars))
                            .titleStyle(OverLearnTypography.textTitle, scheme)
                            .accessibilityAddTraits(.isHeader)
                        if let introKey {
                            Text(translator(introKey))
                                .font(.overlearnBody(OverLearnTypography.textBody))
                                .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                                .overlearnLeading(
                                    OverLearnTypography.leadingBody,
                                    size: OverLearnTypography.textBody)
                        }
                    }
                    .id(Self.hautDePage)
                    content
                }
                .padding(OverLearnSpace.pageGutter)
                .padding(.top, OverLearnSpace.pageTop)
                .frame(maxWidth: OverLearnComponent.formMeasure)
                .frame(maxWidth: .infinity)
            }
            .onChange(of: messageTick) { _, nouveau in
                guard nouveau != nil else { return }
                withAnimation(.easeOut(duration: OverLearnMotion.durationFast)) {
                    proxy.scrollTo(messageAnchor ?? Self.hautDePage, anchor: .top)
                }
            }
        }
        .accessibilityIdentifier(identifier)
    }
}

/// L'état vide : un titre qui dit ce qui manque, une phrase qui l'explique, et
/// au besoin le geste qui le remplit. Une page blanche ressemble à une panne.
struct EmptyCard<Action: View>: View {
    let title: String
    let message: String
    let scheme: ColorScheme
    var identifier: String
    @ViewBuilder var action: Action

    var body: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                Text(title)
                    .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    .accessibilityAddTraits(.isHeader)
                Text(message)
                    .font(.overlearnBody(OverLearnTypography.textBodySmall))
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                    .overlearnLeading(
                        OverLearnTypography.leadingBody,
                        size: OverLearnTypography.textBodySmall)
                action
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}

extension EmptyCard where Action == EmptyView {
    init(title: String, message: String, scheme: ColorScheme, identifier: String) {
        self.init(
            title: title, message: message, scheme: scheme, identifier: identifier
        ) { EmptyView() }
    }
}

/// Une pastille de texte. L'appelant choisit les tokens : l'or pour une
/// réussite, l'indigo pour une étiquette.
struct TokenChip: View {
    let text: String
    let scheme: ColorScheme
    let foreground: OverLearnTheme.ColorToken
    let background: OverLearnTheme.ColorToken

    var body: some View {
        Text(text)
            .font(
                .overlearnBody(OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
            )
            .foregroundStyle(OverLearnTheme.color(foreground, scheme))
            .padding(.vertical, OverLearnComponent.chipPaddingBlock)
            .padding(.horizontal, OverLearnComponent.chipPaddingInline)
            .background(Capsule().fill(OverLearnTheme.color(background, scheme)))
    }
}
