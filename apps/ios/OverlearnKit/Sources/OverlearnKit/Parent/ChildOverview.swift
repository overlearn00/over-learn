import Foundation

/**
 CE QUE LA CARTE D'UN ENFANT MONTRE, ET D'OÙ CHAQUE NOMBRE VIENT.

 Le tableau de bord du web (`/espace-parent`) répond à trois questions, dans cet
 ordre : est-ce que mon enfant travaille, est-ce que ça avance, qu'est-ce qu'il
 a gagné. Le portage iOS reprend les deux premières. Les badges sont laissés à
 I5, avec l'avatar : ils demandent les icônes de lucide, qui ne sont pas encore
 embarquées (ADR 0051).

 AUCUN DE CES NOMBRES N'EST CALCULÉ ICI. `child_metrics` compte les questions
 trouvées — la même fonction que l'écran de l'élève, pour que le parent et
 l'enfant lisent le même nombre —, `child_streak` compte la série, et la
 dernière activité est une lecture de `attempt_sessions` sous RLS. Ce fichier
 décode, il ne décide pas.

 QUATRE APPELS PAR ENFANT, et deux lectures partagées. C'est le coût mesuré du
 tableau de bord tant que la vue de synthèse du lot S3 n'est pas fusionnée
 (`docs/ios/logique-a-deplacer.md`, PR F). Les cartes se remplissent donc PAR MORCEAUX : le prénom et le niveau
 paraissent tout de suite, puisqu'ils viennent de la lecture des profils déjà
 faite, et chaque nombre s'affiche quand sa réponse arrive. Un écran qui attend
 la dernière des réponses pour montrer la première est pire qu'un écran qui se
 remplit.
 */

/// Une matière, telle qu'Aïda la publie. Le libellé est traduisible : c'est au
/// client de choisir sa langue, comme pour les niveaux scolaires.
public struct Subject: Decodable, Sendable, Equatable, Identifiable {
    public let code: String
    public let label: LocalisedText?
    public let shortLabel: LocalisedText?

    public var id: String { code }

    enum CodingKeys: String, CodingKey {
        case code
        case label
        case shortLabel = "short_label"
    }

    public init(code: String, label: LocalisedText? = nil, shortLabel: LocalisedText? = nil) {
        self.code = code
        self.label = label
        self.shortLabel = shortLabel
    }

    /// Le nom long, pour VoiceOver et les phrases.
    public func name(_ locale: OverlearnLocale) -> String {
        localised(label, locale, fallback: code)
    }

    /// Le nom court, celui qui tient sous un anneau.
    public func shortName(_ locale: OverlearnLocale) -> String {
        localised(shortLabel, locale, fallback: name(locale))
    }
}

/// Ce que `child_metrics` compte pour UNE matière.
public struct SubjectProgress: Decodable, Sendable, Equatable {
    /// Questions commencées, distinctes — jamais le nombre d'essais.
    public let attempted: Int
    /// Questions trouvées.
    public let solved: Int

    public init(attempted: Int, solved: Int) {
        self.attempted = attempted
        self.solved = solved
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // Une matière jamais commencée peut arriver sans ses deux champs : le
        // zéro est alors la bonne lecture, et non une erreur de décodage qui
        // ferait disparaître toute la carte.
        attempted = try container.decodeIfPresent(Int.self, forKey: .attempted) ?? 0
        solved = try container.decodeIfPresent(Int.self, forKey: .solved) ?? 0
    }

    enum CodingKeys: String, CodingKey {
        case attempted
        case solved
    }
}

/**
 Le `jsonb` de `child_metrics`, réduit à ce que les écrans affichent.

 LES DEUX TOTAUX SONT CEUX DE L'ÉCRAN DE FIN DE SÉRIE (phase I3), et ils
 viennent de la MÊME fonction que les anneaux de la carte du parent. C'est tout
 l'objet de `child_metrics` : avant elle, l'écran de fin comptait les bonnes
 réponses en TypeScript sur la liste des exercices et la page de progression
 comptait des lignes de `attempts` — pour une même série, l'un disait « 2 sur
 2 », l'autre « 3 questions répondues ». Les deux avaient raison de leur point
 de vue, et c'est bien le problème.

 Ils sont donc LUS, jamais additionnés ici : `child_metrics(p_child_id,
 p_session_id)` compte par QUESTION, en SQL, et le parent comme l'enfant lisent
 la même réponse.
 */
public struct ChildMetrics: Decodable, Sendable, Equatable {
    /// Code de matière -> ce qui y a été commencé et trouvé.
    public let bySubject: [String: SubjectProgress]
    /// Questions commencées, DISTINCTES : jamais le nombre d'essais.
    public let exercisesAttempted: Int
    /// Questions trouvées.
    public let solved: Int
    /**
     QUESTIONS TROUVÉES SANS AIDE, et le « sans aide » est précis.

     `child_metrics` ne regarde que la PREMIÈRE série où la question a été posée.
     Comptée sur toutes les séries, cette valeur mentait : une question ratée
     deux fois — dont la bonne réponse est alors révélée — puis refaite juste
     plus tard comptait comme trouvée sans aide. Elle l'était, après qu'on lui
     avait donné la réponse (audit de la PR 18, point 5).

     L'écran de l'élève en fait son troisième chiffre. Il ne le recalcule pas :
     la définition est en SQL, et elle est la même que celle de « à revoir ».
     */
    public let solvedWithoutHints: Int
    /// Minutes passées, comptées par la base. Montrées au PARENT seulement,
    /// comme sur le web : l'enfant n'a pas à travailler contre une montre.
    ///
    /// DÉCIMAL : la base rend `round(… / 60000.0, 1)`. Lu en `Int`, un « 0,8 »
    /// ferait échouer la lecture de TOUS les chiffres de l'enfant.
    public let minutesSpent: Double

    enum CodingKeys: String, CodingKey {
        case bySubject = "by_subject"
        case exercisesAttempted = "exercises_attempted"
        case solved
        case solvedWithoutHints = "solved_without_hints"
        case minutesSpent = "minutes_spent"
    }

    public init(
        bySubject: [String: SubjectProgress], exercisesAttempted: Int = 0, solved: Int = 0,
        solvedWithoutHints: Int = 0, minutesSpent: Double = 0
    ) {
        self.bySubject = bySubject
        self.exercisesAttempted = exercisesAttempted
        self.solved = solved
        self.solvedWithoutHints = solvedWithoutHints
        self.minutesSpent = minutesSpent
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        bySubject =
            try container.decodeIfPresent([String: SubjectProgress].self, forKey: .bySubject)
            ?? [:]
        exercisesAttempted =
            try container.decodeIfPresent(Int.self, forKey: .exercisesAttempted) ?? 0
        solved = try container.decodeIfPresent(Int.self, forKey: .solved) ?? 0
        solvedWithoutHints =
            try container.decodeIfPresent(Int.self, forKey: .solvedWithoutHints) ?? 0
        minutesSpent = try container.decodeIfPresent(Double.self, forKey: .minutesSpent) ?? 0
    }

    /**
     LA SÉRIE A ÉTÉ MENÉE SANS FAUTE — une LECTURE, pas une note.

     Le web la calcule de la même façon (`perfect`, dans l'écran de fin) parce
     que c'est le choix d'une PHRASE, pas un résultat : « Tout juste, du début à
     la fin » ou « Tu as travaillé jusqu'au bout ». Les deux nombres comparés
     viennent de la base, et aucune décision ne pend à celle-ci — ni badge, ni
     niveau, ni droit.
     */
    public var isPerfect: Bool { exercisesAttempted > 0 && solved == exercisesAttempted }
}

/**
 L'ÉTAT D'UNE CARTE, MORCEAU PAR MORCEAU.

 Chaque champ est optionnel, et l'optionnel porte ici un sens précis :
 `nil` veut dire « la réponse n'est pas encore là », pas « zéro ». La
 différence se voit à l'écran — un anneau vide annonce une matière pas
 commencée, et ce serait un mensonge pendant que la réponse voyage.

 Une lecture qui ÉCHOUE laisse le champ à `nil` et n'affiche aucun refus : la
 carte vaut toujours pour son prénom et son niveau, et un parent n'a que faire
 d'un message d'erreur sur une statistique. Le refus qui compte — session
 expirée, profil d'une autre famille — est déjà porté par la lecture des
 profils.
 */
public struct ChildOverview: Sendable, Equatable {
    public var metrics: ChildMetrics?
    public var streak: Int?
    /// Combien de badges l'enfant a gagnés. Un NOMBRE, pas une image : le
    /// dessin d'un badge appartient à I5, et un badge à moitié ressemblant
    /// serait pire qu'un compte assumé.
    public var badgesEarned: Int?
    /// Les trois derniers badges gagnés, avec leur dessin — la ligne
    /// « Derniers badges » de la carte du web.
    public var recentBadges: [ChildBadge]
    /// Début de la dernière série de travail. Affichée, jamais comparée :
    /// aucune décision métier ne pend à cette date (règle de l'ADR 0005).
    public var lastActivity: Date?
    /// Vrai tant qu'au moins une des trois lectures est en vol.
    public var isLoading: Bool

    public init(
        metrics: ChildMetrics? = nil, streak: Int? = nil, badgesEarned: Int? = nil,
        recentBadges: [ChildBadge] = [], lastActivity: Date? = nil, isLoading: Bool = false
    ) {
        self.metrics = metrics
        self.streak = streak
        self.badgesEarned = badgesEarned
        self.recentBadges = recentBadges
        self.lastActivity = lastActivity
        self.isLoading = isLoading
    }
}

/**
 UNE LIGNE DE `attempt_sessions`, RÉDUITE À SA DATE.

 La date est décodée ICI, depuis son texte, et non laissée au décodeur par
 défaut : Postgres rend un `timestamptz` avec ou sans fraction de seconde selon
 la ligne, et un décodeur réglé sur une seule des deux formes ferait disparaître
 la dernière activité d'un enfant sur deux — sans erreur visible, puisque la
 lecture échouerait en silence et la carte resterait muette.
 */
struct AttemptSessionStart: Decodable, Sendable {
    let startedAt: Date?

    enum CodingKeys: String, CodingKey {
        case startedAt = "started_at"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let text = try container.decodeIfPresent(String.self, forKey: .startedAt)
        startedAt = text.flatMap(OverlearnTimestamp.date(from:))
    }
}

/// La lecture d'un horodatage de Postgres. Publique parce que les tests en
/// posent un, et séparée parce que les deux formes sont une vraie différence.
public enum OverlearnTimestamp {
    public static func date(from text: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: text) { return date }

        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: text)
    }
}

// `BadgeCode` et `EarnedBadge` vivaient ici pour décoder des lignes qu'on ne
// faisait que compter. Les deux compteurs demandent maintenant le nombre au
// serveur (`ParentGateway.rowCount`) : plus de lignes à décoder, donc plus de
// type à tenir. L'illustration d'un badge appartient à I5, avec l'avatar, et
// aura ses propres types quand elle arrivera.

/// Un test de positionnement terminé. Le niveau est une suggestion, que seul le
/// parent applique ; il manque tant qu'aucune règle ne le tire du score.
public struct FinishedPlacement: Sendable, Equatable {
    public let suggestedLevelCode: String?
    public let endedAt: Date?

    public init(suggestedLevelCode: String?, endedAt: Date?) {
        self.suggestedLevelCode = suggestedLevelCode
        self.endedAt = endedAt
    }
}

/// Ce que montre la page de progression d'un enfant, côté parent.
public struct ChildProgressDetail: Sendable, Equatable {
    public let childId: String
    public let metrics: ChildMetrics
    public let toReview: [ReviewItem]
    public let placement: FinishedPlacement?
}
