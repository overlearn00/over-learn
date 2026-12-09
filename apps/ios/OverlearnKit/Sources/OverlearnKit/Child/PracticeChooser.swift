import Foundation

/**
 CE QU'ON PEUT COMMENCER, ET CE QUI EST VIDE POUR CE NIVEAU.

 L'écran de choix d'une matière ne décide rien : il montre les matières
 publiées, et pour chacune ce que la base a réellement à proposer AU NIVEAU DE
 L'ENFANT. Le compte vient de la même lecture filtrée côté serveur que la série
 elle-même (`exercises`, `status = 'published'`, fenêtre de publication) : si
 l'écran annonce une matière jouable, c'est qu'elle l'est.

 POURQUOI MONTRER UNE MATIÈRE VIDE plutôt que la cacher — c'est la règle du web,
 et elle est explicite dans `apps/web/app/enfant/entrainement/page.tsx` : cacher
 l'anglais laisserait croire que l'anglais n'existe pas dans le produit ; le
 laisser cliquable mènerait à un écran vide sans explication. On l'affiche donc,
 avec sa phrase.
 */
public struct SubjectOffer: Sendable, Equatable, Identifiable {
    public let subject: Subject
    /// Le nombre de questions publiées pour ce niveau et cette matière. C'est
    /// un CONSTAT de la base, jamais une estimation.
    public let count: Int

    public var id: String { subject.code }

    /// Y a-t-il quelque chose à faire ? Un bouton qui ouvre une série vide est
    /// une promesse en l'air.
    public var isPlayable: Bool { count > 0 }

    public init(subject: Subject, count: Int) {
        self.subject = subject
        self.count = count
    }
}

/**
 L'écran de choix, tel que la base vient de le rendre.

 `placementAvailable` n'est pas un réglage : c'est l'existence d'au moins un
 exercice `positioning` publié pour ce niveau. Les exercices de positionnement
 ont existé en base pendant des mois sans qu'aucun écran ne les propose — c'est
 cette lecture qui les rend visibles, et elle suit leur publication.
 */
public struct PracticeChooser: Sendable, Equatable {
    public let offers: [SubjectOffer]
    public let placementAvailable: Bool
    /// La matière demandée depuis l'accueil, s'il y en a une : l'enfant qui
    /// vient de toucher « Français » ne doit pas rechoisir sa matière.
    public let filteredTo: String?

    public init(offers: [SubjectOffer], placementAvailable: Bool, filteredTo: String? = nil) {
        self.offers = offers
        self.placementAvailable = placementAvailable
        self.filteredTo = filteredTo
    }
}
