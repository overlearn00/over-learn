import Foundation

/**
 CE QUI S'EST PASSÉ QUAND L'APPLICATION A ESSAYÉ DE REPRENDRE LE MODE ENFANT.

 Le mode enfant survit à la mort de l'application (ADR 0076) : au lancement,
 l'identifiant du profil est relu dans le Trousseau, puis le profil lui-même est
 redemandé à la base par `child_for_device(id)`. Cette lecture peut finir de
 quatre façons, et elles ne mènent PAS au même écran — c'est tout l'objet de ce
 type.

 POURQUOI UN TYPE, ET PAS UN `Bool`. `resumeChildMode` rendait `true` ou
 `false`, et la vue traduisait `false` par « retourne à "Qui joue ?" ». Deux
 échecs très différents arrivaient donc au même endroit, et l'un des deux
 ouvrait la fuite que l'ADR 0076 était venu fermer (défaut D4 de
 `docs/ios/audit-i4.md`) :

   - la base REFUSE le profil — `error.forbidden`, c'est-à-dire un profil
     supprimé depuis un autre appareil, ou un identifiant qui n'est pas de ce
     compte. Il n'y a plus rien à reprendre : « Qui joue ? » est le bon écran, et
     le marqueur doit tomber, sinon chaque lancement retenterait la même lecture
     perdue ;
   - la demande N'EST JAMAIS ARRIVÉE — délai dépassé, 503, un relais qui ne
     répond plus. Le profil existe toujours, l'enfant jouait il y a une minute,
     et personne n'a tapé le code. Redescendre à « Qui joue ? » lui montre alors
     les prénoms de sa fratrie et le laisse jouer sous un autre profil, SANS
     CODE. C'est précisément la phrase de l'ADR 0076.

 La fuite ne s'ouvre ni sur un refus ni sur une panne TOTALE de réseau : le
 sélecteur a besoin du même réseau pour afficher le moindre prénom. Elle s'ouvre
 dans l'entre-deux, et l'entre-deux est l'ordinaire d'un téléphone — un wagon qui
 entre en tunnel pendant que le cache du système rend encore la liste.
 */
public enum ChildModeResume: Equatable, Sendable {
    /// Aucun marqueur, ou aucun profil actif : personne ne jouait.
    case notEngaged
    /// Le profil a été relu : il est dans `activeChild`.
    case resumed
    /// La base a dit non. Le marqueur est effacé.
    case refused
    /// La demande n'est jamais arrivée. Le marqueur est GARDÉ.
    case unreachable
}

/**
 OÙ VA L'APPLICATION APRÈS UNE TENTATIVE DE REPRISE.

 Cette décision est écrite ici, dans la trousse, et non dans la vue : c'est elle
 que l'ADR 0076 protège, et une décision écrite dans une vue de l'application
 n'est pas éprouvable sans simulateur — donc, en pratique, n'est pas éprouvée.
 `ParentFlowView` se contente de traduire ces trois destinations en surfaces,
 par un `switch` exhaustif que le compilateur tient.
 */
public enum ChildModeResumeDestination: Equatable, Sendable {
    /// Le mode enfant, avec le profil relu.
    case childMode
    /// « Qui joue ? » — légitime seulement quand il n'y a plus rien à reprendre.
    case picker
    /// Un écran d'attente PROPRE AU MODE ENFANT, qui propose de réessayer. La
    /// seule autre sortie est le code parental, comme partout ailleurs.
    case waiting
}

extension ChildModeResume {
    public var destination: ChildModeResumeDestination {
        switch self {
        case .resumed: return .childMode
        case .notEngaged, .refused: return .picker
        /*
          ET SURTOUT PAS `.picker`. C'est la correction du défaut D4 : l'écran
          d'attente garde l'enfant dans le mode enfant, derrière le code, le
          temps que le réseau revienne. La version d'avant rendait `.picker`
          ici, et l'épreuve
          « UNE LECTURE DE PROFIL QUI N'ABOUTIT PAS NE REDESCEND JAMAIS À
          "QUI JOUE ?" » échoue si elle y revient.
        */
        case .unreachable: return .waiting
        }
    }
}
