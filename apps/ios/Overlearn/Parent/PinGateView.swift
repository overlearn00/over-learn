import OverlearnKit
import SwiftUI

/**
 LA PORTE DU CODE PARENTAL — l'écran central du portage (ADR 0050).

 CE QU'ELLE EST, ET IL FAUT LE DIRE FRANCHEMENT : une barrière d'USAGE, pas une
 barrière de sécurité au sens de la RLS. Les données derrière cette porte sont
 celles du parent lui-même, et la session est la sienne. Ce qu'elle arrête, c'est
 l'enfant qui tient le téléphone de son parent et qui n'a ni le code, ni le mot
 de passe. Le web dit exactement cela dans `verrou/page.tsx`, et le portage ne
 la rend ni plus forte ni plus faible.

 CE QUI LA FAIT TENIR N'EST PAS ICI : le comptage des échecs et le verrou de
 quinze minutes sont dans `verify_parent_pin`, donc en base, sur le compte.
 Tuer l'application, la réinstaller, changer d'appareil : aucun compteur ne
 repart de zéro. C'est précisément le raisonnement qui a mis ce comptage en base
 plutôt que dans le navigateur.

 L'ÉCRAN DIT POURQUOI IL EST LÀ. Il apparaît dans des situations différentes —
 un enfant vient d'utiliser l'appareil, ou trente minutes sont passées — et un
 écran muet qui redemande un code passe pour un défaut. Rien n'est inventé : la
 raison vient du marqueur « mode enfant engagé », et la destination de l'appel.

 ET LE RETOUR N'EST PAS UNE URL. Sur le web, `next` est un chemin vérifié par
 `internalPath()` contre une redirection ouverte. Ici, c'est une FERMETURE que
 l'appelant fournit : il n'y a pas d'adresse à forger, donc pas de redirection
 ouverte à craindre. Une des rares simplifications franches du portage.
 */
struct PinGateView: View {
    let store: ParentStore
    /// Pour la seule sortie qui ferme la session : « me reconnecter
    /// maintenant » doit RAMENER à l'écran de connexion, visiblement (C0).
    let session: AccountSession
    let translations: TranslationStore
    /// La porte dit ce qu'elle ouvre : l'espace parent, ou un autre enfant.
    let switchesChild: Bool
    let unlocked: () -> Void
    let cancel: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var pin = ""
    @State private var showsForgot = false

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "pin.gate.title", translator: translator, scheme: scheme,
            identifier: "ecran-verrou", introKey: "pin.gate.intro",
            messageTick: store.messageTick
        ) {
            // Où l'on va, puis pourquoi le code est demandé. Deux phrases, et
            // la seconde change selon l'état réel de l'appareil.
            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stack2xs) {
                    Text(translator(switchesChild ? "child.switch" : "pin.gate.context.parent"))
                        .font(.overlearnBody(OverLearnTypography.textBody))
                        .foregroundStyle(OverLearnTheme.color(.textPrimary, scheme))
                    Text(translator(store.pinGateReasonKey))
                        .font(.overlearnBody(OverLearnTypography.textMeta))
                        .foregroundStyle(OverLearnTheme.color(.textMuted, scheme))
                        .overlearnLeading(
                            OverLearnTypography.leadingBody,
                            size: OverLearnTypography.textMeta)
                }
            }

            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme)

            TokenCard(scheme: scheme) {
                VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                    TokenField(
                        titleKey: "onboarding.pin.field", text: $pin, translator: translator,
                        scheme: scheme, isSecure: true, keyboard: .numberPad,
                        identifier: "champ-code")

                    // LE SEUL ACCENT DE L'ÉCRAN.
                    Button {
                        Task {
                            if await store.verifyPin(pin) {
                                pin = ""
                                unlocked()
                            }
                        }
                    } label: {
                        Text(translator("pin.gate.submit"))
                    }
                    .buttonStyle(AccentButtonStyle(scheme: scheme))
                    .disabled(store.isWorking)
                    .accessibilityIdentifier("bouton-valider-code")
                }
            }

            VStack(spacing: OverLearnSpace.stackSm) {
                Button { showsForgot = true } label: {
                    Text(translator("pin.gate.forgot"))
                }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-code-oublie")

                // L'enfant arrivé ici par erreur repart d'où il venait : son
                // profil est encore choisi, il n'a rien à refaire. S'il a
                // disparu, il n'y a nulle part où revenir sans le code.
                if !store.childHasTheDevice || store.activeChildId != nil {
                    Button(action: cancel) {
                        Text(
                            translator(
                                store.childHasTheDevice
                                    ? "pin.gate.backToChild" : "children.picker.title"))
                    }
                    .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                    .accessibilityIdentifier("bouton-retour")
                }
            }
        }
        .sheet(isPresented: $showsForgot) {
            ForgotPinView(store: store, session: session, translations: translations) {
                showsForgot = false
                unlocked()
            }
        }
    }
}

/**
 CODE OUBLIÉ — la sortie de secours, et elle est volontairement accessible SANS
 le code (sinon ce n'en serait pas une).

 Ce qui la garde est ailleurs, et c'est plus solide qu'un code : la base
 n'accepte la réinitialisation que si la connexion PAR MOT DE PASSE a moins de
 cinq minutes (OL004, ADR 0011). Le mot de passe est la seule chose qu'un enfant
 n'a pas.

 AUCUN MOT DE PASSE N'EST COMPARÉ ICI. L'écran propose de se reconnecter, et
 c'est GoTrue qui vérifie — « se reconnecter » veut dire effacer la session du
 Trousseau et revenir à l'écran de connexion, sans rien conserver.

 L'âge de la connexion est AFFICHÉ par la base (`parent_pin_state`), pas
 calculé ici : l'application ne sait pas quand le parent s'est connecté, et un
 `Date()` local serait faux au premier changement de fuseau.
 */
struct ForgotPinView: View {
    let store: ParentStore
    let session: AccountSession
    let translations: TranslationStore
    let done: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dismiss) private var dismiss
    @State private var pin = ""
    @State private var confirmation = ""

    private var translator: Translator { translations.translator }

    var body: some View {
        PageScaffold(
            titleKey: "pin.reset.title", translator: translator, scheme: scheme,
            identifier: "ecran-code-oublie", introKey: "pin.reset.intro",
            messageTick: store.messageTick
        ) {
            StatusMessage(
                key: store.errorKey, tone: .error, translator: translator, scheme: scheme)

            if store.pin?.loginIsFresh == true {
                TokenCard(scheme: scheme) {
                    VStack(alignment: .leading, spacing: OverLearnSpace.stackMd) {
                        TokenField(
                            titleKey: "pin.change.new", text: $pin, translator: translator,
                            scheme: scheme, isSecure: true, keyboard: .numberPad,
                            identifier: "champ-nouveau-code")
                        TokenField(
                            titleKey: "onboarding.pin.confirmField", text: $confirmation,
                            translator: translator, scheme: scheme, isSecure: true,
                            keyboard: .numberPad, identifier: "champ-code-confirmation")

                        Button {
                            Task {
                                if await store.resetPin(pin, confirmation: confirmation) {
                                    done()
                                }
                            }
                        } label: {
                            Text(translator("pin.reset.submit"))
                        }
                        .buttonStyle(AccentButtonStyle(scheme: scheme))
                        .disabled(store.isWorking)
                        .accessibilityIdentifier("bouton-reinitialiser-code")
                    }
                }
            } else {
                // Connexion trop ancienne : on le DIT avec la phrase d'OL004,
                // la même que celle que la base lèverait, et on propose la
                // seule chose qui débloque.
                StatusMessage(
                    key: "error.OL004", tone: .info, translator: translator, scheme: scheme,
                    identifier: "message-connexion-ancienne")
                // SE DÉCONNECTER POUR DE VRAI. `signOutForFreshLogin`
                // fermait la session sans toucher à `AccountSession.state` :
                // l'écran ne bougeait pas, et le `try?` avalait l'échec. Le
                // parent restait sur le même écran, persuadé que le bouton
                // était cassé (constat C0).
                Button {
                    Task { await store.signOut(session) }
                } label: {
                    Text(translator("settings.delete.freshLogin"))
                }
                .buttonStyle(AccentButtonStyle(scheme: scheme))
                .disabled(session.isWorking)
                .accessibilityIdentifier("bouton-se-reconnecter")
            }

            Button { dismiss() } label: { Text(translator("common.back")) }
                .buttonStyle(SecondaryButtonStyle(scheme: scheme))
                .accessibilityIdentifier("bouton-retour")
        }
        .pageBackground(scheme)
        .task { await store.loadPinState() }
    }
}
