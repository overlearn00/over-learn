import OverlearnKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/**
 LE SECOND FACTEUR : le présenter, l'inscrire, le retirer.

 Port de `/admin/securite`. Le même écran sert deux fois : à la porte de
 l'administration, quand la session n'a pas présenté de clé, et dans le menu,
 sous « Sécurité ».
 */
struct SecondFactorView<Footer: View>: View {
    let store: SecondFactorStore
    let role: StaffRole?
    /// Le succès du geste précédent, porté par `StaffStore`.
    let noticeKey: String?
    let translations: TranslationStore
    /// La session vient de passer en `aal2`.
    let verified: () async -> Void
    /// Une clé est partie : la session a pu retomber en `aal1`.
    let removed: () async -> Void
    /// Ce qui suit, DANS la page. Épinglé en bas, il montait avec le clavier et
    /// recouvrait « Vérifier » : le code tapé ne pouvait plus partir.
    @ViewBuilder let footer: () -> Footer

    @Environment(\.colorScheme) private var scheme
    @State private var code = ""
    @State private var chosenFactor = ""
    @State private var toRemove: SecondFactor?
    @FocusState private var codeIsFocused: Bool

    private static var codeBlock: String { "saisie-du-code" }

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "admin.mfa.title", translator: translator, scheme: scheme,
            identifier: "ecran-second-facteur", introKey: "admin.mfa.why",
            messageTick: store.messageTick,
            messageAnchor: asksForCode && store.errorKey != nil ? Self.codeBlock : nil
        ) {
            if let role {
                TokenChip(
                    text: translator(role.labelKey), scheme: scheme,
                    foreground: OverLearnComponent.chipFg, background: OverLearnComponent.chipBg)
            }

            // Un refus chasse le succès du geste précédent.
            if store.errorKey == nil {
                StatusMessage(
                    key: noticeKey, tone: .success, translator: translator, scheme: scheme,
                    identifier: "message-succes")
            }
            if !asksForCode { refusal }

            switch store.screen {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel(translator("common.loading"))
            case .failed:
                EmptyView()
            case .noKey:
                noKey
            case .challenge(let factors):
                challenge(factors)
            case .active(let factors):
                active(factors)
            case .enrolling(let pending):
                EnrolmentCard(
                    secret: pending.secret, isWorking: store.isWorking,
                    translator: translator, scheme: scheme
                ) {
                    codeEntry
                } confirm: {
                    submit { await store.confirmEnrolment(code: $0) }
                } cancel: {
                    code = ""
                    store.forgetSecret()
                    Task { await store.load() }
                }
            }

            footer()
        }
        .task { await store.load() }
        // Quitter l'écran oublie la clé affichée : elle ne se montre qu'une fois.
        .onDisappear {
            code = ""
            store.forgetSecret()
        }
        .confirmDestructive(
            item: $toRemove, translator: translator,
            title: { _ in translator("admin.mfa.active.remove") },
            message: translator("admin.mfa.active.intro")
        ) { factor in
            Task {
                if await store.remove(factorId: factor.id) { await removed() }
            }
        }
    }

    private var noKey: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                SectionTitle(key: "admin.mfa.none.title", translator: translator, scheme: scheme)
                AdminText(text: translator("admin.mfa.none.intro"), scheme: scheme)
                Button {
                    Task { await store.startEnrolling() }
                } label: {
                    Text(translator("admin.mfa.none.start"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .disabled(store.isWorking)
                .accessibilityIdentifier("bouton-inscrire-second-facteur")
            }
        }
    }

    private func challenge(_ factors: [SecondFactor]) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                SectionTitle(
                    key: "admin.mfa.challenge.title", translator: translator, scheme: scheme)
                if factors.count > 1 {
                    TokenPicker(
                        titleKey: "admin.mfa.which",
                        selection: Binding(
                            get: { selected(in: factors) }, set: { chosenFactor = $0 }),
                        options: factors.enumerated().map { ($1.id, keyName($0)) },
                        translator: translator, scheme: scheme,
                        hint: translator("admin.mfa.which.hint"), identifier: "choix-cle")
                }
                codeEntry
                Button {
                    let factor = selected(in: factors)
                    submit { await store.verify(factorId: factor, code: $0) }
                } label: {
                    Text(translator("admin.mfa.challenge.submit"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .disabled(store.isWorking)
                .accessibilityIdentifier("bouton-verifier-second-facteur")
            }
        }
    }

    private func active(_ factors: [SecondFactor]) -> some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                SectionTitle(
                    key: "admin.mfa.active.title", translator: translator, scheme: scheme)
                AdminText(text: translator("admin.mfa.active.intro"), scheme: scheme)

                ForEach(Array(factors.enumerated()), id: \.element.id) { index, factor in
                    VStack(alignment: .leading, spacing: OverLearnSpace.stackXs) {
                        AdminText(text: keyName(index), scheme: scheme)
                        Button { toRemove = factor } label: {
                            Text(translator("admin.mfa.active.remove"))
                        }
                        .buttonStyle(DangerButtonStyle(scheme: scheme))
                        .disabled(store.isWorking)
                        // Deux boutons au même texte : VoiceOver dit laquelle.
                        .accessibilityLabel(
                            "\(translator("admin.mfa.active.remove")), \(keyName(index))")
                        .accessibilityIdentifier("bouton-retirer-cle-\(index + 1)")
                    }
                }

                if factors.count < SecondFactorStore.maximum {
                    AdminText(text: translator("admin.mfa.second.why"), scheme: scheme)
                    Button {
                        Task { await store.startEnrolling() }
                    } label: {
                        Text(translator("admin.mfa.second.start"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(store.isWorking)
                    .accessibilityIdentifier("bouton-inscrire-seconde-cle")
                } else {
                    AdminText(text: translator("admin.mfa.second.full"), scheme: scheme)
                }
            }
        }
    }

    // ----------------------------------------------------------------- outils

    /// Un code est demandé : son refus se lit à côté du champ, pas en haut.
    private var asksForCode: Bool {
        switch store.screen {
        case .challenge, .enrolling: return true
        case .loading, .failed, .noKey, .active: return false
        }
    }

    private var refusal: some View {
        StatusMessage(
            key: store.errorKey, tone: .error, translator: translator, scheme: scheme,
            identifier: "message-erreur",
            retry: store.screen == .failed ? { Task { await store.load() } } : nil)
    }

    /**
     LE REFUS ET LE CHAMP, D'UN SEUL BLOC.

     Après un code refusé, la page remontait jusqu'au message et le clavier
     recouvrait le champ. C'est donc ce bloc qui vient en haut de l'écran : la
     raison, puis le champ vide et actif.
     */
    private var codeEntry: some View {
        VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
            refusal
            TokenField(
                titleKey: "admin.mfa.code", text: $code, translator: translator, scheme: scheme,
                keyboard: .numberPad, remplissage: .codeUnique,
                identifier: "champ-second-facteur"
            )
            .focused($codeIsFocused)
        }
        .id(Self.codeBlock)
    }

    private func keyName(_ index: Int) -> String {
        translator("admin.mfa.key.nth", ["n": .number(Double(index + 1))])
    }

    private func selected(in factors: [SecondFactor]) -> String {
        factors.contains { $0.id == chosenFactor } ? chosenFactor : factors.first?.id ?? ""
    }

    /// Le code part, et le champ se vide : accepté ou refusé, il ne resservira
    /// pas — il change toutes les trente secondes.
    private func submit(_ send: @escaping (String) async -> Bool) {
        let typed = code
        Task {
            let accepted = await send(typed)
            code = ""
            if accepted {
                await verified()
            } else {
                codeIsFocused = true
            }
        }
    }
}

/**
 LA CLÉ, MONTRÉE UNE FOIS.

 Trois précautions, et leur limite :
   - elle DISPARAÎT dès que l'application n'est plus au premier plan, donc la
     vignette du sélecteur d'applications ne la montre pas ;
   - copiée, elle reste sur CET appareil (pas de presse-papiers partagé) et
     s'efface au bout de deux minutes ;
   - elle ne vit que dans le modèle, en mémoire. iOS tue l'application pendant
     le passage à l'application d'authentification : l'inscription est à
     refaire, ce que l'écran annonce déjà.

 iOS n'offre aucun moyen d'interdire une capture d'écran volontaire.
 */
private struct EnrolmentCard<CodeEntry: View>: View {
    let secret: String
    let isWorking: Bool
    let translator: Translator
    let scheme: ColorScheme
    @ViewBuilder let codeEntry: () -> CodeEntry
    let confirm: () -> Void
    let cancel: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var copied = false

    private static var clipboardLifetime: TimeInterval { 120 }

    var body: some View {
        TokenCard(scheme: scheme) {
            VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                SectionTitle(
                    key: "admin.mfa.enroll.title", translator: translator, scheme: scheme)
                AdminText(text: translator("admin.mfa.enroll.steps"), scheme: scheme)

                Text(scenePhase == .active ? secret : " ")
                    .font(
                        .overlearn(OverLearnTypography.fontMono, OverLearnTypography.textBody)
                    )
                    .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    .textSelection(.enabled)
                    .speechSpellsOutCharacters()
                    .privacySensitive()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(OverLearnSpace.inlineMd)
                    .background(
                        RoundedRectangle(cornerRadius: OverLearnComponent.panelRadius)
                            .fill(OverLearnTheme.color(.surfaceSunken, scheme))
                    )
                    .accessibilityIdentifier("cle-second-facteur")

                AdminText(
                    text: translator("admin.mfa.enroll.once"), scheme: scheme,
                    color: .textSecondary, size: OverLearnTypography.textBodySmall)

                Button(action: copy) { Text(translator("admin.mfa.enroll.copy")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("bouton-copier-cle")
                StatusMessage(
                    key: copied ? "admin.mfa.enroll.copied" : nil, tone: .info,
                    translator: translator, scheme: scheme, identifier: "message-cle-copiee")

                codeEntry()
                Button(action: confirm) { Text(translator("admin.mfa.enroll.confirm")) }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(isWorking)
                    .accessibilityIdentifier("bouton-confirmer-inscription")
                Button(action: cancel) { Text(translator("common.cancel")) }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .disabled(isWorking)
                    .accessibilityIdentifier("bouton-annuler-inscription")
            }
        }
    }

    private func copy() {
        UIPasteboard.general.setItems(
            [[UTType.plainText.identifier: secret]],
            options: [
                .localOnly: true,
                .expirationDate: Date().addingTimeInterval(Self.clipboardLifetime),
            ])
        copied = true
    }
}
