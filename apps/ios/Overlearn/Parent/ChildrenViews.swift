import OverlearnKit
import SwiftUI

/**
 LES PROFILS ENFANTS : lister, ajouter, modifier, supprimer.

 LA LIMITE N'EST PAS COMPTÉE ICI. `can_add_child` vient d'`account_state()`, et
 la limite elle-même est un trigger (`children_limit_guard`, OL002) alimenté par
 `app_settings`. L'écran cache le bouton quand la base dit que c'est plein —
 proposer un geste impossible est une mauvaise manière — mais s'il se trompait,
 c'est la base qui refuserait, et le message afficherait sa clé. Deux limites
 écrites à deux endroits finissent par être deux limites différentes.
 */
struct ChildrenListView: View {
    let store: ParentStore
    let translations: TranslationStore
    @Binding var path: [ParentDestination]

    @Environment(\.colorScheme) private var scheme

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    var body: some View {
        PageScaffold(
            titleKey: "children.title", translator: translator, scheme: scheme,
            identifier: "ecran-enfants", introKey: "children.intro",
            messageTick: store.messageTick
        ) {
            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme)
            StatusMessage(
                key: store.noticeKey, tone: .success, translator: translator, scheme: scheme,
                identifier: "message-succes")

            Text(
                translator(
                    "children.count",
                    [
                        "count": .number(Double(store.account?.childrenCount ?? 0)),
                        "max": .number(Double(store.account?.maxChildren ?? 0)),
                    ])
            )
            .font(.overlearnBody(OverLearnTypography.textMeta))
            .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))

            if store.children.isEmpty {
                // L'état vide dit ce qui manque, et l'action est juste en
                // dessous.
                TokenCard(scheme: scheme) {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                        Text(translator("parent.overview.noChildren.title"))
                            .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                            .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                        Text(translator("children.empty"))
                            .font(.overlearnBody(OverLearnTypography.textBodySmall))
                            .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))
                    }
                }
            }

            VStack(spacing: OverLearnSpace.stackSm) {
                ForEach(store.children) { child in
                    TokenCard(scheme: scheme) {
                        VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                            Text(child.firstName)
                                .font(.overlearnTitle(OverLearnTypography.textCardTitle))
                                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                            Text(
                                translator(
                                    "child.home.level",
                                    ["level": .text(child.levelName(locale))])
                            )
                            .font(.overlearnBody(OverLearnTypography.textBodySmall))
                            .foregroundStyle(OverLearnTheme.color(.textSecondary, scheme))

                            NavigationLink(value: ParentDestination.childProgress(child.id)) {
                                Text(translator("progress.see"))
                            }
                            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                            .accessibilityIdentifier("lien-progression-\(child.id)")

                            NavigationLink(value: ParentDestination.editChild(child.id)) {
                                Text(translator("common.edit"))
                            }
                            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                            .accessibilityIdentifier("lien-modifier-\(child.id)")
                        }
                    }
                }
            }

            if store.account?.canAddChild == true {
                // LE SEUL ACCENT DE L'ÉCRAN.
                NavigationLink(value: ParentDestination.newChild) {
                    Text(translator("children.add"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .accessibilityIdentifier("lien-ajouter-enfant")
            } else {
                // La phrase est celle du refus de la base (OL002) : l'écran et
                // la base disent la même chose, parce que c'est la même ligne
                // de `ui_strings`.
                StatusMessage(
                    key: "error.OL002", tone: .info, translator: translator, scheme: scheme,
                    identifier: "message-limite-enfants")
            }
        }
        .task {
            await store.loadChildren()
            await store.loadRoute()
        }
    }
}

/**
 AJOUTER OU MODIFIER UN PROFIL, ET LE SUPPRIMER.

 Un seul formulaire pour les deux : les champs sont les mêmes (prénom, niveau),
 et deux écrans jumeaux auraient divergé. La suppression n'apparaît qu'en
 modification, et elle a son propre bouton, qui DIT ce qu'il fait.

 PRÉNOM ET NIVEAU, ET RIEN D'AUTRE. C'est la règle du projet sur les données
 d'un enfant, et elle se voit dans le formulaire : il n'y a pas de troisième
 champ.

 LA SUPPRESSION EST DÉFINITIVE ET EN CASCADE, et elle demande LE CODE PARENTAL
 même si l'espace parent est déjà ouvert. Ce n'est pas une ceinture de plus :
 le verrou d'écran est un état d'APPAREIL (ADR 0012, ADR 0050) que la base ne
 connaît pas, donc du point de vue du serveur, n'importe quelle session valide
 pouvait effacer la progression d'un enfant — y compris celle d'un enfant qui
 tient le téléphone de son parent. La garde qui compte est dans `delete_child`
 (ADR 0055), et le champ réemploie les libellés de la porte du code : aucun
 libellé neuf pour dire une chose déjà dite.

 PAS DE BOÎTE DE DIALOGUE SEULE pour confirmer : un geste irréversible se
 confirme par un ACTE (taper le code), pas par un second appui. La boîte système
 sert à dire ce qui va être effacé ; le code est ce qui autorise.
 */
struct ChildFormView: View {
    let store: ParentStore
    let translations: TranslationStore
    let child: ChildProfile?
    let titleKey: String
    let introKey: String?
    let identifier: String
    let showsDeletion: Bool
    /// LA SORTIE VERS L'ESPACE PARENT, pour le seul écran qui en a besoin : le
    /// premier profil, où le parent est autrement prisonnier (C3, App Store
    /// 5.1.1(v)). Nulle part ailleurs — dans l'espace parent, le sommaire est
    /// déjà derrière le bouton de retour.
    var openParentArea: (() -> Void)?
    let dismiss: (() -> Void)?

    @Environment(\.colorScheme) private var scheme
    @State private var firstName = ""
    @State private var levelCode = ""
    @State private var pin = ""
    @State private var confirmsDeletion = false
    @State private var isPrepared = false

    private var translator: Translator { translations.translator }
    private var locale: OverlearnLocale { translations.translator.locale }

    /// Les niveaux ouverts, plus celui de cet enfant s'il a été fermé depuis.
    private var levelChoices: LevelChoices {
        LevelChoices(levels: store.levels, childLevelCode: child?.levelCode)
    }

    private var levelOptions: [(value: String, label: String)] {
        levelChoices.options.map { (value: $0.code, label: $0.name(locale)) }
    }

    var body: some View {
        PageScaffold(
            titleKey: titleKey, translator: translator, scheme: scheme,
            identifier: identifier, introKey: introKey,
            messageTick: store.messageTick
        ) {
            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme)

            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                    // LE PRÉNOM PREND LA MAJUSCULE (constat C8). `.never`
                    // était posé sur tous les `TextField` de `TokenField`,
                    // sans surcharge : il fallait taper la capitale soi-même
                    // pour chaque enfant. Le choix se fait désormais ici,
                    // parce que c'est ici qu'on sait ce que le champ contient.
                    TokenField(
                        titleKey: "common.firstName", text: $firstName,
                        translator: translator, scheme: scheme, capitalisation: .words,
                        identifier: "champ-prenom")
                    TokenPicker(
                        titleKey: "common.level", selection: $levelCode,
                        options: levelOptions, translator: translator, scheme: scheme,
                        hint: levelChoices.childLevelIsClosed
                            ? translator("children.level.closed.hint") : nil,
                        identifier: "choix-niveau")

                    // LE SEUL ACCENT DE L'ÉCRAN — sauf en suppression, où rien
                    // n'est corail : le bouton destructeur porte le ton
                    // d'erreur, et deux accents sur un écran de suppression
                    // diraient que les deux gestes se valent.
                    Button {
                        Task { await save() }
                    } label: {
                        Text(translator("common.save"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(store.isWorking || levelCode.isEmpty)
                    .accessibilityIdentifier("bouton-enregistrer")
                }
            }

            if showsDeletion, let child {
                deletionCard(child)
            }

            // Secondaire, et non corail : sur cet écran, ce qui fait avancer
            // est d'ajouter le premier profil.
            if let openParentArea {
                Button(action: openParentArea) {
                    Text(translator("nav.parentArea"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-espace-parent")
            }
        }
        .task {
            await store.loadLevels()
            prepare()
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
            translator("children.delete.title", ["name": .text(child?.firstName ?? "")]),
            isPresented: $confirmsDeletion
        ) {
            Button(translator("children.delete.confirm"), role: .destructive) {
                Task {
                    if let child, await store.deleteChild(id: child.id, pin: pin) {
                        dismiss?()
                    }
                }
            }
            .accessibilityIdentifier("confirmer-suppression-profil")
            Button(translator("common.cancel"), role: .cancel) {}
                .accessibilityIdentifier("annuler-suppression-profil")
        } message: {
            Text(translator("children.delete.body"))
        }
    }

    private func deletionCard(_ child: ChildProfile) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                SectionTitle(
                    key: "settings.section.danger", translator: translator, scheme: scheme)

                Text(
                    translator("children.delete.title", ["name": .text(child.firstName)])
                )
                .font(.overlearnBody(OverLearnTypography.textBody))
                .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))

                StatusMessage(
                    key: "children.delete.body", tone: .error, translator: translator,
                    scheme: scheme, identifier: "avertissement-suppression")

                TokenField(
                    titleKey: "onboarding.pin.field", text: $pin, translator: translator,
                    scheme: scheme, isSecure: true, keyboard: .numberPad,
                    identifier: "champ-code-suppression")

                Text(translator("delete.pin.hint"))
                    .font(.overlearnBody(OverLearnTypography.textMeta))
                    .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                    .overlearnLeading(
                        OverLearnTypography.leadingBody, size: OverLearnTypography.textMeta)

                Button {
                    confirmsDeletion = true
                } label: {
                    Text(translator("children.delete.confirm"))
                }
                .buttonStyle(DangerButtonStyle(scheme: scheme))
                .disabled(store.isWorking)
                .accessibilityIdentifier("bouton-supprimer-profil")
            }
        }
    }

    /// Les champs partent de l'existant, UNE SEULE FOIS : réassigner à chaque
    /// passage de `task` écraserait ce que le parent vient de taper.
    private func prepare() {
        guard !isPrepared else { return }
        isPrepared = true
        firstName = child?.firstName ?? ""
        levelCode = child?.levelCode ?? levelChoices.options.first?.code ?? ""
    }

    private func save() async {
        let saved: Bool
        if let child {
            saved = await store.updateChild(
                id: child.id, firstName: firstName, levelCode: levelCode)
        } else {
            saved = await store.createChild(firstName: firstName, levelCode: levelCode)
        }
        if saved { dismiss?() }
    }
}
