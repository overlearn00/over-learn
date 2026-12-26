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

 L'ÉQUIPE PASSE EN PREMIER (ADR 0092). Un membre d'équipe sans second facteur va
 à l'écran du second facteur ; avec, il arrive dans l'administration. Deux
 choses l'en écartent, et elles priment toutes les deux sur son rôle :

   - UN ENFANT A LA MAIN SUR L'APPAREIL. C'est `requireAdultAtScreen` du site :
     le drapeau est dans le Trousseau, donc il survit à une relance. Le compte
     suit alors le chemin des familles, qui mène au mode enfant ou au code ;
   - IL A DEMANDÉ SON ESPACE PARENT. Un membre d'équipe est aussi, souvent, un
     parent. Il y va, et en revient par le lien « Administration ».

 Aucune de ces lignes n'accorde un droit : la base refuse tout appel
 d'administration sans rôle ni second facteur, quel que soit l'écran affiché.
 */
public enum ParentRoute: Equatable, Sendable {
    /// `account_state()` n'a pas encore répondu.
    case loading
    /// Compte d'équipe sans second facteur : l'inscrire, ou le présenter.
    case staffNeedsMfa
    /// Compte d'équipe vérifié : l'administration, pour ce rôle.
    case admin(StaffRole)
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

    /// Le rôle, une fois le second facteur présenté. `nil` partout ailleurs.
    public var verifiedRole: StaffRole? {
        if case .admin(let role) = self { return role }
        return nil
    }

    /// L'ordre de `docs/ios/parite.md`, § « /apres-connexion », à la ligne.
    public init(
        _ state: AccountState, childHasTheDevice: Bool = false, prefersFamily: Bool = false
    ) {
        let opensStaffSide = !childHasTheDevice && !prefersFamily
        if opensStaffSide, state.staffNeedsMfa {
            self = .staffNeedsMfa
        } else if opensStaffSide, let role = state.staff {
            self = .admin(role)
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
