import Foundation

/**
 L'AIGUILLAGE, ÉCRIT UNE SEULE FOIS.

 Sur le web, `/apres-connexion` n'est pas un écran : c'est une machine
 d'aiguillage qui lit `account_state()` et redirige. L'ordre de ses
 redirections est un contrat — un compte sans consentement ne doit pas pouvoir
 atteindre la création d'un profil, et un compte sans code parental ne doit pas
 pouvoir atteindre l'espace parent.

 Ici, le même ordre, dans une fonction pure, testée. Le reproduire dans chaque
 vue serait le reproduire faux une fois.

 LE PREMIER CAS N'A PAS DE DESTINATION iOS. Un membre d'équipe connecté sans
 second facteur est renvoyé par le web vers `/admin/securite` ; l'administration
 reste web (ADR 0054), donc l'application n'a rien à lui ouvrir. Elle le DIT et
 s'arrête là, au lieu de boucler sur un écran qui redemanderait un facteur
 qu'elle ne sait pas inscrire.
 */
public enum ParentRoute: Equatable, Sendable {
    /// `account_state()` n'a pas encore répondu.
    case loading
    /// Compte d'équipe sans second facteur : l'administration est sur le site.
    case staffNeedsMfa
    /// `needs_consent` — CGU et confidentialité, avant tout le reste.
    case consent
    /// `needs_pin` — choix du code parental.
    case createPin
    /// `children_count == 0` — premier profil enfant.
    case firstChild
    /// Le cas ordinaire : « qui joue ? ».
    case childPicker
    /// La lecture a échoué : la clé du message, et un bouton pour réessayer.
    case failed(String)

    /// L'ordre de `docs/ios/parite.md`, § « /apres-connexion », à la ligne.
    public init(_ state: AccountState) {
        if state.staffNeedsMfa {
            self = .staffNeedsMfa
        } else if state.needsConsent {
            self = .consent
        } else if state.needsPin {
            self = .createPin
        } else if state.childrenCount == 0 {
            self = .firstChild
        } else {
            self = .childPicker
        }
    }
}

/**
 LE FORMAT DU CODE PARENTAL, VÉRIFIÉ AVANT L'APPEL — et ce n'est pas une règle.

 La règle est en base (`set_parent_pin` refuse ce qui n'est pas quatre à six
 chiffres). Ce contrôle-ci sert à autre chose, et le web l'explique : un champ
 vide ou à trois chiffres ne peut pas être le bon code, et l'envoyer ferait
 compter un essai pour rien. Cinq hésitations verrouilleraient le compte un
 quart d'heure.

 C'est donc de la SAISIE, pas du métier, et c'est pourquoi elle peut vivre ici.
 */
public enum ParentPin {
    public static func isWellFormed(_ pin: String) -> Bool {
        guard pin.count >= 4, pin.count <= 6 else { return false }
        return pin.allSatisfy(\.isNumber) && pin.allSatisfy(\.isASCII)
    }

    /// La clé du refus de saisie, ou `nil` si la forme est bonne.
    public static func formatErrorKey(_ pin: String) -> String? {
        isWellFormed(pin) ? nil : "onboarding.pin.format"
    }

    /// Les deux saisies sont-elles identiques ? La base ne peut pas le savoir :
    /// elle ne reçoit qu'un code.
    public static func mismatchErrorKey(_ pin: String, _ confirmation: String) -> String? {
        pin == confirmation ? nil : "onboarding.pin.mismatch"
    }
}
