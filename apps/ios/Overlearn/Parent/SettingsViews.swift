import OverlearnKit
import SwiftUI

/**
 LES RÉGLAGES DU COMPTE, puis — séparée et marquée comme telle — la suppression.

 Trois poids, et ils ne sont pas décoratifs : le compte, la sécurité, la zone
 sensible. La suppression était, côté web, une carte de plus au milieu des
 autres, avec le même poids visuel que « changer de langue ».

 LE THÈME A SA PROPRE CARTE (celle de I1) et non une place dans le formulaire du
 profil : il suit l'APPAREIL et non le compte, et il s'applique tout de suite,
 alors que le profil attend « Enregistrer ». Les mélanger aurait donné un
 formulaire dont une moitié part au clic et l'autre au bouton.
 */
struct SettingsView: View {
    let user: OverlearnUser
    let session: AccountSession
    let translations: TranslationStore
    let store: ParentStore
    @Binding var path: [ParentDestination]

    @Environment(\.colorScheme) private var scheme
    @State private var displayName = ""
    @State private var locale = ""
    @State private var password = ""
    @State private var passwordConfirmation = ""
    @State private var isPrepared = false

    private var translator: Translator { translations.translator }

    private var languageOptions: [(value: String, label: String)] {
        store.languages.map { (value: $0.code, label: $0.name(translator.locale)) }
    }

    var body: some View {
        PageScaffold(
            titleKey: "settings.title", translator: translator, scheme: scheme,
            identifier: "ecran-reglages", introKey: nil,
            messageTick: store.messageTick
        ) {
            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme)
            StatusMessage(
                key: store.noticeKey, tone: .success, translator: translator, scheme: scheme,
                identifier: "message-succes")

            // ------------------------------------------------------- le compte
            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                    SectionTitle(
                        key: "settings.profile.title", translator: translator, scheme: scheme)
                    Text(user.email ?? "")
                        .font(.overlearnBody(OverLearnTypography.textBodySmall))
                        .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))

                    // Un nom de personne prend la majuscule (constat C8) :
                    // `.never` était posé sur TOUS les `TextField` sans
                    // surcharge possible, et il fallait la taper soi-même.
                    TokenField(
                        titleKey: "common.displayName", text: $displayName,
                        translator: translator, scheme: scheme, capitalisation: .words,
                        identifier: "champ-nom-affiche")
                    TokenPicker(
                        titleKey: "settings.language.title", selection: $locale,
                        options: languageOptions, translator: translator, scheme: scheme,
                        identifier: "choix-langue")

                    // LE SEUL ACCENT DE L'ÉCRAN : enregistrer le profil.
                    Button {
                        Task {
                            if await store.updateProfile(
                                displayName: displayName, locale: locale)
                            {
                                // L'affichage suit la langue du compte : sans
                                // cela, le choix ne changerait rien à l'écran,
                                // et le mot de la suppression viendrait d'une
                                // autre langue que celle que la base attend.
                                await translations.use(OverlearnLocale(tolerant: locale))
                            }
                        }
                    } label: {
                        Text(translator("common.save"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(store.isWorking)
                    .accessibilityIdentifier("bouton-enregistrer-profil")
                }
            }

            ThemePickerView(translations: translations)

            // ------------------------------------------------------ la sécurité
            SectionTitle(
                key: "settings.section.security", translator: translator, scheme: scheme)

            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                    SectionTitle(
                        key: "settings.password.title", translator: translator, scheme: scheme)
                    // UN MOT DE PASSE, LUI, A LE DROIT D'ÊTRE ENREGISTRÉ :
                    // c'est le gestionnaire du parent qui travaille, et le lui
                    // refuser ferait choisir un mot de passe plus faible. Seul
                    // le CODE PARENTAL est exclu du trousseau (voir
                    // `TokenFieldFill`).
                    TokenField(
                        titleKey: "common.password", text: $password, translator: translator,
                        scheme: scheme, isSecure: true, remplissage: .nouveauMotDePasse,
                        identifier: "champ-mot-de-passe")
                    TokenField(
                        titleKey: "auth.reset.update.confirm", text: $passwordConfirmation,
                        translator: translator, scheme: scheme, isSecure: true,
                        remplissage: .nouveauMotDePasse,
                        identifier: "champ-mot-de-passe-confirmation")
                    Text(translator("common.passwordHint"))
                        .font(.overlearnBody(OverLearnTypography.textMeta))
                        .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                    // La longueur minimale est une règle de Supabase, pas de
                    // cet écran : on envoie, et le serveur refuse ou accepte.
                    Button {
                        Task {
                            if await store.changePassword(
                                password, confirmation: passwordConfirmation)
                            {
                                password = ""
                                passwordConfirmation = ""
                            }
                        }
                    } label: {
                        Text(translator("settings.password.submit"))
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .disabled(store.isWorking || password.isEmpty)
                    .accessibilityIdentifier("bouton-changer-mot-de-passe")
                }
            }

            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                    SectionTitle(
                        key: "settings.pin.title", translator: translator, scheme: scheme)
                    NavigationLink(value: ParentDestination.changePin) {
                        Text(translator("pin.change.title"))
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("lien-changer-code")
                }
            }

            // LES LICENCES DES POLICES. Exigées par l'OFL : « each copy
            // contains the above copyright notice and this license ». Une copie,
            // c'est l'application installée chez une famille.
            TokenCard(scheme: scheme) {
                VStack(spacing: OverLearnSpace.stackSm) {
                    // Les deux textes du pied de page du site.
                    NavigationLink(value: ParentDestination.legal(.terms)) {
                        Text(translator("legal.terms.link"))
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("lien-conditions")
                    NavigationLink(value: ParentDestination.legal(.privacy)) {
                        Text(translator("legal.privacy.link"))
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("lien-confidentialite")
                    NavigationLink(value: ParentDestination.licences) {
                        Text(translator("licences.menu"))
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("lien-licences")
                }
            }

            // --------------------------------------------------- zone sensible
            SectionTitle(
                key: "settings.section.danger", translator: translator, scheme: scheme)
            DeleteAccountCard(
                session: session, translations: translations, store: store)
        }
        .task {
            await store.loadLanguages()
            prepare()
        }
    }

    private func prepare() {
        guard !isPrepared else { return }
        isPrepared = true
        displayName = store.account?.displayName ?? ""
        locale = store.account?.locale ?? OverlearnLocale.default.rawValue
    }
}

/**
 LA SUPPRESSION DU COMPTE DANS L'APPLICATION — règle App Store 5.1.1(v).

 Apple l'exige depuis 2022 : une application qui permet de créer un compte doit
 permettre de le supprimer, dans l'application, sans écrire à personne. C'est
 déjà `delete_account()` qui fait le travail — le même appel que le web, avec
 les mêmes gardes.

 QUATRE GARDES, ET UNE SEULE EST ICI :
   1. la case « je comprends que c'est définitif » — de la saisie ;
   2. le mot à recopier, comparé PAR LA BASE, à la casse près (OL068) ;
   3. le code parental, vérifié par `verify_parent_pin` dans la fonction ;
   4. une connexion de moins de cinq minutes (OL004).

 LE MOT ATTENDU EST NOMMÉ DANS UN TROU, et non écrit dans la phrase. La raison
 est fine et réelle (ADR 0055) : la base lit le mot dans la langue du COMPTE, et
 un libellé qui le porterait dans sa phrase le donnerait dans la langue
 d'AFFICHAGE. Ici les deux coïncident — l'affichage suit le compte — mais le
 trou reste le bon choix : il survivra au jour où les deux divergeront.

 LA COMPARAISON LOCALE RESTE, en confort : elle affiche le refus sans
 aller-retour. Le refus qui compte est celui de la base. Et elle est EXACTE,
 casse comprise : une recette de novembre 2026 a supprimé un compte en tapant
 « supprimer » en minuscules pour éprouver le refus.
 */
struct DeleteAccountCard: View {
    let session: AccountSession
    let translations: TranslationStore
    let store: ParentStore

    @Environment(\.colorScheme) private var scheme
    @State private var understood = false
    @State private var typedWord = ""
    @State private var pin = ""
    @State private var confirms = false

    private var translator: Translator { translations.translator }

    /// Le mot que la base attend. Il vient de `ui_strings`, donc d'Aïda : le
    /// jour où elle le change, l'écran le demande sans qu'on recompile.
    private var expectedWord: String { translator("settings.delete.keyword") }

    var body: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                SectionTitle(
                    key: "settings.delete.title", translator: translator, scheme: scheme)

                StatusMessage(
                    key: "settings.delete.warning", tone: .error, translator: translator,
                    scheme: scheme, identifier: "avertissement-suppression-compte")

                TokenCheckbox(
                    titleKey: "settings.delete.step1", isOn: $understood,
                    translator: translator, scheme: scheme, identifier: "case-definitif")

                VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                    Text(
                        translator(
                            "settings.delete.step2Word", ["word": .text(expectedWord)])
                    )
                    .font(
                        .overlearnBody(
                            OverLearnTypography.textLabel, OverLearnTypography.weightMedium)
                    )
                    .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                    TextField("", text: $typedWord)
                        .font(.overlearnBody(OverLearnTypography.textBody))
                        .foregroundStyle(
                            OverLearnTheme.color(OverLearnComponent.fieldFg, scheme)
                        )
                        // Ni correction, ni majuscule automatique : le clavier
                        // d'un iPhone transformerait « SUPPRIMER » en
                        // « Supprimer », et la base refuserait un mot que le
                        // parent a bien tapé.
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, OverLearnSpace.inlineMd)
                        .frame(minHeight: OverLearnSize.control)
                        .background(
                            RoundedRectangle(cornerRadius: OverLearnComponent.fieldRadius)
                                .fill(
                                    OverLearnTheme.color(
                                        OverLearnComponent.fieldBg, scheme))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: OverLearnComponent.fieldRadius)
                                .strokeBorder(
                                    OverLearnTheme.color(
                                        OverLearnComponent.fieldBorder, scheme),
                                    lineWidth: OverLearnShape.borderHairline)
                        )
                        .accessibilityLabel(
                            translator(
                                "settings.delete.step2Word", ["word": .text(expectedWord)])
                        )
                        .accessibilityIdentifier("champ-mot-de-confirmation")
                }

                TokenField(
                    titleKey: "onboarding.pin.field", text: $pin, translator: translator,
                    scheme: scheme, isSecure: true, keyboard: .numberPad,
                    identifier: "champ-code-suppression-compte")
                Text(translator("delete.pin.hint"))
                    .font(.overlearnBody(OverLearnTypography.textMeta))
                    .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                    .overlearnLeading(
                        OverLearnTypography.leadingBody, size: OverLearnTypography.textMeta)

                // LE REFUS SE LIT ICI, au-dessus du bouton qui l'a provoqué,
                // et non en haut de l'écran Réglages — la zone sensible est
                // tout en bas, après plusieurs écrans de défilement, et la
                // recette du 2026-12-09 (défaut D5) a vu le parent renvoyé en
                // haut de la page sans comprendre ce qui venait d'être refusé.
                StatusMessage(
                    key: store.deletionErrorKey, tone: .error, translator: translator,
                    scheme: scheme, identifier: "message-refus-suppression-compte")

                // ON VÉRIFIE D'ABORD, ON FAIT CONFIRMER ENSUITE (défaut D2).
                // La boîte ne s'ouvre que si ce que le client peut voir tient
                // déjà : la case cochée, le mot recopié à la casse près, un
                // code bien formé. Le code lui-même et la fraîcheur de la
                // connexion restent l'affaire de la base.
                Button {
                    if !store.refuseDeletionBeforeConfirming(
                        understood: understood, typedWord: typedWord,
                        expectedWord: expectedWord, pin: pin)
                    {
                        confirms = true
                    }
                } label: {
                    Text(translator("settings.delete.submit"))
                }
                .buttonStyle(DangerButtonStyle(scheme: scheme))
                .disabled(store.isWorking)
                .accessibilityIdentifier("bouton-supprimer-compte")

                // La base exige une connexion de moins de cinq minutes (OL004).
                // Plutôt que de redemander le mot de passe pour le comparer
                // nous-mêmes, on propose de se reconnecter : c'est GoTrue qui
                // vérifie.
                // ELLE RAMÈNE À L'ÉCRAN DE CONNEXION, VISIBLEMENT.
                // `signOutForFreshLogin` fermait la session côté serveur sans
                // changer `AccountSession.state` : l'application restait
                // affichée comme connectée alors qu'elle ne l'était plus, et
                // le `try?` faisait disparaître un échec éventuel (C0).
                Button {
                    Task { await store.signOut(session) }
                } label: {
                    Text(translator("settings.delete.freshLogin"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .disabled(session.isWorking)
                .accessibilityIdentifier("bouton-reconnexion-fraiche")
            }
        }
        /*
          UNE `alert` ET NON UNE `confirmationDialog`.

          Sur iOS 26, la boîte de `confirmationDialog` ne rend QU'UNE action :
          le bouton d'annulation écrit juste en dessous n'apparaît ni à l'écran
          ni dans l'arbre d'accessibilité (relevé le 2026-12-03, corrigé le
          2026-12-07). Une boîte destructive dont la seule sortie est de
          toucher à côté n'est pas une boîte de confirmation : personne n'a
          appris ce geste, VoiceOver n'annonce rien, et c'est l'écran qu'un
          relecteur de l'App Store regarde (règle 5.1.1(v)).

          `alert` rend ses deux boutons. On y perd la couleur rouge pleine du
          bouton destructeur — le rôle `.destructive` d'une alerte se dessine
          en rouge sur fond clair — et c'est un prix acceptable : le bouton de
          l'écran, lui, reste pleinement rouge, et c'est celui qu'on voit en
          premier.
        */
        .alert(
            translator("settings.delete.title"),
            isPresented: $confirms
        ) {
            // Le bouton de la boîte porte le MÊME texte que celui qui l'ouvre :
            // c'est voulu (le parent relit ce qu'il déclenche), mais les deux
            // seraient alors indiscernables pour un test. D'où l'identifiant.
            Button(translator("settings.delete.submit"), role: .destructive) {
                Task {
                    _ = await store.deleteAccount(
                        understood: understood, typedWord: typedWord,
                        expectedWord: expectedWord, pin: pin, session: session)
                }
            }
            .accessibilityIdentifier("confirmer-suppression-compte")
            Button(translator("common.cancel"), role: .cancel) {}
                .accessibilityIdentifier("annuler-suppression-compte")
        } message: {
            Text(translator("settings.delete.warning"))
        }
    }
}

/**
 CHANGER LE CODE PARENTAL — et le code ACTUEL est exigé.

 Sans cela, un enfant qui a la session de son parent remplacerait simplement le
 code par le sien. La fonction rend un STATUT : se tromper cinq fois de code
 actuel verrouille aussi, et le dit aussi (recette du 11 novembre 2026, n° 22).
 */
struct ChangePinView: View {
    let store: ParentStore
    let translations: TranslationStore
    let done: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var currentPin = ""
    @State private var newPin = ""
    @State private var confirmation = ""

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "pin.change.title", translator: translator, scheme: scheme,
            identifier: "ecran-changer-code", introKey: "onboarding.pin.intro",
            messageTick: store.messageTick
        ) {
            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme)

            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                    TokenField(
                        titleKey: "pin.change.current", text: $currentPin,
                        translator: translator, scheme: scheme, isSecure: true,
                        keyboard: .numberPad, identifier: "champ-code-actuel")
                    TokenField(
                        titleKey: "pin.change.new", text: $newPin, translator: translator,
                        scheme: scheme, isSecure: true, keyboard: .numberPad,
                        identifier: "champ-nouveau-code")
                    TokenField(
                        titleKey: "onboarding.pin.confirmField", text: $confirmation,
                        translator: translator, scheme: scheme, isSecure: true,
                        keyboard: .numberPad, identifier: "champ-code-confirmation")

                    Button {
                        Task {
                            if await store.changePin(
                                newPin: newPin, confirmation: confirmation,
                                currentPin: currentPin)
                            {
                                done()
                            }
                        }
                    } label: {
                        Text(translator("pin.change.submit"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(store.isWorking)
                    .accessibilityIdentifier("bouton-changer-code")
                }
            }
        }
    }
}

/**
 LES LICENCES DES POLICES EMBARQUÉES.

 L'OFL demande deux choses : que chaque copie CONTIENNE le texte de la licence,
 et qu'elle le contienne lisiblement. I1 a mis les quatre fichiers dans le
 bundle ; cet écran est l'autre moitié, et `FontRegistry` annonçait justement
 qu'il arrivait en I2.

 LE TEXTE DE LA LICENCE N'EST PAS TRADUIT, et ce n'est pas un oubli de la
 règle n° 1 : une licence est un document juridique dont la version opposable
 est celle de son auteur. Le traduire serait en produire une autre. Tout ce qui
 l'entoure vient de `ui_strings`.

 Il est rendu en police MONOSPACE, parce que l'OFL est écrit en colonnes de
 soixante-dix caractères. Et il n'est NI justifié, NI en italique, NI en
 capitales : les trois interdits dys de la charte s'appliquent même à un texte
 qu'on ne lit qu'une fois.
 */
struct LicencesView: View {
    let translations: TranslationStore

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "licences.title", translator: translator, scheme: scheme,
            identifier: "ecran-licences", introKey: "licences.intro"
        ) {
            ForEach(OverlearnFonts.licences()) { licence in
                TokenCard(scheme: scheme) {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stackSm) {
                        Text(licence.family)
                            .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                            .accessibilityAddTraits(.isHeader)
                        Text(licence.text)
                            .font(
                                .overlearn(
                                    OverLearnTypography.fontMono,
                                    OverLearnTypography.textMeta)
                            )
                            .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                            .multilineTextAlignment(.leading)
                            .textSelection(.enabled)
                            .accessibilityIdentifier("licence-\(licence.id)")
                    }
                }
            }
        }
    }
}
