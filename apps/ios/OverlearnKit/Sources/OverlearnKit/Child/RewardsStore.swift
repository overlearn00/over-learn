import Foundation
import Observation

/**
 LA PROGRESSION, LES BADGES ET L'AVATAR — un modèle, et il ne décide rien.

 POURQUOI UN MODÈLE À PART DE `ChildStore`, et non quelques champs de plus :
 ces trois surfaces partagent UNE lecture, les badges. L'accueil en montre les
 derniers gagnés, la galerie les montre tous, l'éditeur d'avatar s'en sert pour
 savoir quelle pièce est ouverte. Les laisser dans `ChildStore` ferait relire
 les badges à chaque entrée dans une série ; les séparer en trois modèles les
 ferait lire trois fois. Même raisonnement que `ReadingStore`, pour la même
 raison : une surface, ses lectures.

 IL EST JETÉ AVEC LE MODE ENFANT, comme `ChildStore` : aucune donnée métier ne
 survit à la sortie, donc un badge retiré par Aïda dans la journée ne reste pas
 affiché parce qu'un écran le gardait.

 CE QU'IL NE FAIT PAS :
   - il ne décerne aucun badge (`award_badges`, sur un déclencheur après chaque
     tentative, et la règle est une donnée qu'Aïda modifie sans migration) ;
   - il ne compte ni question, ni jour, ni minute (`child_metrics`,
     `child_streak`) ;
   - il ne choisit pas ce qui est à revoir (`child_to_review`, et sa règle est
     celle de `solved_first_try` — volontairement la même, pour que deux règles
     voisines ne divergent pas) ;
   - il ne choisit pas le message de la bulle (`avatar_message_today`, dans le
     fuseau de la famille) ;
   - il ne vérifie aucun déblocage (`set_child_avatar` refuse, et c'est la
     seule barrière qui compte).

 CE QU'IL FAIT : il lit, il garde la réponse, il porte la clé d'un refus. Et il
 laisse l'écran afficher.
 */
@Observable
@MainActor
public final class RewardsStore {
    public let child: ChildProfile

    // ---------------------------------------------------------- progression
    /// Les chiffres de `child_metrics`. `nil` = pas encore lu, et ce n'est pas
    /// zéro : un écran qui affiche « 0 question » pendant que la réponse voyage
    /// dit une chose fausse à un enfant qui vient de travailler.
    public private(set) var metrics: ChildMetrics?
    /// Les jours d'affilée, comptés par la base. `nil` = pas encore lu.
    public private(set) var streak: Int?
    public private(set) var toReview: [ReviewItem] = []

    // --------------------------------------------------------------- badges
    public private(set) var badges: [ChildBadge] = []
    /// La liste a été LUE, même si elle est vide. Sans ce drapeau, « aucun
    /// badge publié » s'afficherait pendant la lecture, puis serait remplacé —
    /// un écran qui se contredit pendant qu'on le regarde.
    public private(set) var badgesWereRead = false
    /// Les badges gagnés, dans l'ordre déjà rangé par la passerelle.
    public var earnedBadges: [ChildBadge] { badges.filter(\.isEarned) }

    // --------------------------------------------------------------- avatar
    /// Clé de pièce → clé de forme : de quoi DESSINER, sans savoir ce qui est
    /// débloqué. L'accueil n'a besoin que de cela.
    public private(set) var avatarShapes: [String: String] = [:]
    /// Le catalogue complet, avec le verrou de chaque pièce : la lecture de
    /// l'éditeur, et de lui seul.
    public private(set) var avatarItems: [AvatarItem] = []
    public private(set) var avatarChoice = AvatarChoice()
    /// Le message de la bulle. Jamais vide : la base rend le message neutre
    /// quand rien n'a été posé aujourd'hui, et le repli de décodage y revient
    /// aussi.
    public private(set) var avatarMessage = AvatarMessage.neutral

    // ---------------------------------------------------------------- états
    public private(set) var errorKey: String?
    public private(set) var successKey: String?
    public private(set) var isWorking = false
    public private(set) var isLoadingProgress = false
    /// Combien de messages ont été posés, pour que l'écran remonte à la
    /// bannière — même mécanique que `ChildStore`.
    public private(set) var messageTick = 0

    #if DEBUG
        public private(set) var lastDiagnostic: String?
    #endif

    private let gateway: any ChildGateway
    private let locale: OverlearnLocale
    /// Combien de questions « à revoir » sont demandées. La base ramène entre 1
    /// et 50 : ce nombre est une demande d'écran, pas une borne.
    private let reviewLimit: Int

    public init(
        gateway: any ChildGateway,
        child: ChildProfile,
        locale: OverlearnLocale = .default,
        reviewLimit: Int = 10
    ) {
        self.gateway = gateway
        self.child = child
        self.locale = locale
        self.reviewLimit = reviewLimit
    }

    /**
     CE QUE L'ACCUEIL DEMANDE : l'avatar, sa bulle, la série, les badges.

     Cinq lectures qui partent ENSEMBLE — aucune ne dépend d'une autre, et les
     enchaîner quadruplerait l'attente sur un réseau lent.

     ET ELLES SONT INDÉPENDANTES, à la différence de l'accueil de `ChildStore` :
     un échec laisse SON morceau vide et n'emporte pas les autres. C'est le
     raisonnement des cartes de l'espace parent, et il vaut ici parce que ces
     morceaux sont la colonne de côté : sans la série, l'accueil tient
     encore ; sans l'exercice du jour, non. La bulle, elle, ne disparaît jamais —
     son repli est le message neutre.
     */
    public func loadAvatarAndBadges() async {
        async let formes = read { try await self.gateway.avatarShapes() }
        async let porte = read { try await self.gateway.avatarChoice(childId: self.child.id) }
        async let bulle = read { try await self.gateway.avatarMessage(childId: self.child.id) }
        async let jours = read { try await self.gateway.streak(childId: self.child.id) }
        async let gagnes = read {
            try await self.gateway.badges(childId: self.child.id, locale: self.locale)
        }

        let (dessins, choisi, message, serie, recompenses) = await (
            formes, porte, bulle, jours, gagnes
        )
        if let dessins { avatarShapes = dessins }
        if let choisi { avatarChoice = choisi }
        if let message { avatarMessage = message }
        if let serie { streak = serie }
        if let recompenses {
            badges = recompenses
            badgesWereRead = true
        }
    }

    /**
     CE QUE L'ÉCRAN « MES PROGRÈS » DEMANDE.

     Les trois chiffres, la série, les badges et la liste « à revoir ». Les
     chiffres et la liste répondent à deux questions DIFFÉRENTES, et c'est
     pourquoi il y a deux lectures : les trois nombres comptent le MEILLEUR
     résultat par question — une erreur corrigée disparaît, et c'est voulu —,
     donc ils ne peuvent jamais montrer ce qui a coincé. `child_to_review` le
     montre, et ne change aucun nombre.
     */
    public func loadProgress() async {
        isLoadingProgress = true
        async let comptes = read {
            try await self.gateway.metrics(childId: self.child.id, sessionId: nil)
        }
        async let jours = read { try await self.gateway.streak(childId: self.child.id) }
        async let recompenses = read {
            try await self.gateway.badges(childId: self.child.id, locale: self.locale)
        }
        async let revoir = read {
            try await self.gateway.toReview(childId: self.child.id, limit: self.reviewLimit)
        }

        let (chiffres, serie, gagnes, aRevoir) = await (comptes, jours, recompenses, revoir)
        if let chiffres { self.metrics = chiffres }
        if let serie { self.streak = serie }
        if let gagnes {
            self.badges = gagnes
            badgesWereRead = true
        }
        if let aRevoir { self.toReview = aRevoir }
        isLoadingProgress = false
    }

    /// La galerie : une seule lecture, celle des badges.
    public func loadBadges() async {
        if let gagnes = await read({
            try await self.gateway.badges(childId: self.child.id, locale: self.locale)
        }) {
            badges = gagnes
            badgesWereRead = true
        }
    }

    /// L'éditeur : le catalogue et le choix en cours. Les badges sont déjà lus
    /// par le catalogue, qui en a besoin pour savoir ce qui est ouvert.
    public func loadAvatarEditor() async {
        async let items = read {
            try await self.gateway.avatarItems(childId: self.child.id, locale: self.locale)
        }
        async let choice = read { try await self.gateway.avatarChoice(childId: self.child.id) }
        let (lues, choisi) = await (items, choice)
        if let lues {
            avatarItems = lues
            // Le catalogue porte aussi les formes : l'aperçu de l'éditeur
            // dessine donc une pièce dès qu'elle est lue, sans seconde lecture.
            avatarShapes = Dictionary(
                lues.map { ($0.itemKey, $0.shapeKey) }, uniquingKeysWith: { gauche, _ in gauche })
        }
        if let choisi { avatarChoice = choisi }
    }

    /**
     ENREGISTRER L'AVATAR — et relire ce que la base a gardé.

     La relecture n'est pas une précaution de style : `set_child_avatar` peut
     refuser une pièce (non gagnée, inconnue, mauvaise catégorie) et la fonction
     lève alors. Mais elle peut aussi accepter une partie de ce qui est envoyé le
     jour où une règle de déblocage change entre l'affichage et l'envoi. Relire,
     c'est montrer ce qui EST enregistré, et non ce qu'on croit avoir envoyé.
     */
    public func saveAvatar(_ choice: AvatarChoice) async -> Bool {
        errorKey = nil
        successKey = nil
        isWorking = true
        defer { isWorking = false }
        do {
            try await gateway.saveAvatar(childId: child.id, choice: choice)
            avatarChoice = (try? await gateway.avatarChoice(childId: child.id)) ?? choice
            successKey = "avatar.saved"
            messageTick += 1
            return true
        } catch let failure as OverlearnRequestFailure {
            note(failure)
            return false
        } catch {
            errorKey = OverlearnErrorKeys.generic
            messageTick += 1
            return false
        }
    }

    /// Le profil a disparu depuis que cet appareil l'a choisi : l'appelant
    /// ramène à « qui joue ? ». Ce n'est pas une règle, c'est une navigation.
    public var childIsGone: Bool { errorKey == "error.OL010" }

    public func clearMessages() {
        errorKey = nil
        successKey = nil
    }

    /**
     UNE LECTURE QUI PEUT MANQUER SANS EMPORTER L'ÉCRAN.

     Elle rend `nil` et pose la clé du refus. C'est la différence assumée avec
     `ChildStore.run` : là-bas une lecture perdue vide l'écran, parce qu'elle EST
     l'écran ; ici, un badge non lu laisse une colonne de côté incomplète, et
     l'enfant a toujours son exercice du jour.
     */
    private func read<T: Sendable>(_ work: @Sendable () async throws -> T) async -> T? {
        do {
            return try await work()
        } catch let failure as OverlearnRequestFailure {
            note(failure)
            return nil
        } catch {
            errorKey = OverlearnErrorKeys.generic
            messageTick += 1
            return nil
        }
    }

    private func note(_ failure: OverlearnRequestFailure) {
        errorKey = failure.errorKey
        messageTick += 1
        #if DEBUG
            lastDiagnostic = failure.diagnostic
        #endif
    }
}
