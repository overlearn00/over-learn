import Foundation

/**
 CE QUE LA BASE DIT DE L'ENTRAÎNEMENT, ET RIEN DE PLUS.

 Même règle que `ParentModels.swift` : chaque type de ce fichier est la forme
 EXACTE d'un `jsonb` rendu par une fonction SQL, ou d'une ligne lue par
 PostgREST. Aucune propriété ne décide : `doneToday` n'est pas « a-t-il répondu
 aujourd'hui ? » recalculé en Swift, c'est le champ `done_today` que
 `daily_exercise()` a rempli — avec le jour de la FAMILLE, pris dans son fuseau
 et sur l'heure applicative, ce qu'un client ne peut pas connaître.

 LA TYPOGRAPHIE FRANÇAISE EST POSÉE ICI, À LA LECTURE. C'est le choix du web
 (`lib/content.ts`, fonction `pick`) : le texte d'Aïda garde ses espaces
 ordinaires en base, et l'écran montre des fines insécables. Une consigne de
 compréhension finit presque toujours par un point d'interrogation — c'est le
 cas le plus visible du produit, et l'oublier donnerait « Pourquoi ? » là où le
 web écrit « Pourquoi ? ».
 */

// ---------------------------------------------------------------------------
// L'EXERCICE DU JOUR
// ---------------------------------------------------------------------------

/**
 `daily_exercise(p_child_id)` — la matière du jour, sa taille, et l'état « fait ».

 TROIS ÉTATS, ET ILS NE DISENT PAS LA MÊME CHOSE (parité avec
 `apps/web/app/enfant/page.tsx`) : il y a une série à faire, elle est déjà faite
 et on en propose une autre, ou rien n'est publié pour ce niveau.

 `subjectCode`, `itemCount` et `minutes` sont absents quand `available` est
 faux : la fonction ne rend alors que `available` et `done_today`. D'où les
 optionnels — un zéro inventé ferait afficher « 0 question · environ 0 min ».
 */
public struct DailyExercise: Decodable, Sendable, Equatable {
    public let available: Bool
    public let doneToday: Bool
    public let subjectCode: String?
    public let itemCount: Int?
    public let minutes: Int?

    enum CodingKeys: String, CodingKey {
        case available
        case doneToday = "done_today"
        case subjectCode = "subject_code"
        case itemCount = "item_count"
        case minutes
    }

    public init(
        available: Bool = false,
        doneToday: Bool = false,
        subjectCode: String? = nil,
        itemCount: Int? = nil,
        minutes: Int? = nil
    ) {
        self.available = available
        self.doneToday = doneToday
        self.subjectCode = subjectCode
        self.itemCount = itemCount
        self.minutes = minutes
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // `decodeIfPresent` sur les deux booléens : une réponse tronquée doit
        // donner « rien aujourd'hui », pas une carte qui mène à une série vide.
        available = try container.decodeIfPresent(Bool.self, forKey: .available) ?? false
        doneToday = try container.decodeIfPresent(Bool.self, forKey: .doneToday) ?? false
        subjectCode = try container.decodeIfPresent(String.self, forKey: .subjectCode)
        itemCount = try container.decodeIfPresent(Int.self, forKey: .itemCount)
        minutes = try container.decodeIfPresent(Int.self, forKey: .minutes)
    }
}

// ---------------------------------------------------------------------------
// LES EXERCICES
// ---------------------------------------------------------------------------

/**
 Le type d'un exercice, tel que l'enum `public.exercise_type` le fixe.

 TROIS VALEURS ET PAS DE CAS « INCONNU », ET C'EST SÛR : le filtre de type est
 posé CÔTÉ SERVEUR (`.in("type", …)`), donc la base ne rend jamais qu'un type
 demandé. Un quatrième type ajouté un jour n'arriverait pas tant que personne ne
 l'a nommé ici, et le jour où on le nomme, on le nomme avec son écran.

 Le type est aussi FIGÉ en base après publication (`exercises_type_is_frozen`) :
 une question ne change pas de nature sous les yeux d'un enfant.
 */
public enum ExerciseType: String, Decodable, Sendable, CaseIterable {
    case reformulation
    case comprehension
    case positioning
}

/// Une réponse proposée. L'identifiant est ce que le client renvoie ; le
/// libellé est ce qu'il affiche. La JUSTESSE ne lui appartient pas — elle est
/// dans `exercises.correct_choice_id`, qu'aucun client ne peut lire.
public struct ExerciseChoice: Sendable, Equatable, Identifiable {
    public let id: String
    public let label: String

    public init(id: String, label: String) {
        self.id = id
        self.label = label
    }
}

/**
 Une question publiée, dans la langue de l'affichage.

 `textSlug` existe pour la même raison que sur le web : une question de
 compréhension rattachée à un texte peut arriver dans une série qui n'est PAS
 rattachée à ce texte — c'est le cas de l'exercice du jour, ouvert sur une
 matière. Sans l'adresse du texte, l'écran ne peut pas proposer de le relire, et
 l'enfant lit « Pourquoi Lina hésite-t-elle au rayon fruits ? » sans avoir vu
 Lina. Le LECTEUR de texte, lui, est la phase I4 : ce champ est donc porté dès
 maintenant et le bouton viendra avec l'écran qu'il ouvre.
 */
public struct Exercise: Sendable, Equatable, Identifiable {
    public let id: String
    public let type: ExerciseType
    public let subjectCode: String
    public let prompt: String
    public let explanation: String
    public let choices: [ExerciseChoice]
    public let textId: String?
    public let textSlug: String?

    public init(
        id: String,
        type: ExerciseType,
        subjectCode: String,
        prompt: String,
        explanation: String,
        choices: [ExerciseChoice],
        textId: String? = nil,
        textSlug: String? = nil
    ) {
        self.id = id
        self.type = type
        self.subjectCode = subjectCode
        self.prompt = prompt
        self.explanation = explanation
        self.choices = choices
        self.textId = textId
        self.textSlug = textSlug
    }
}

/**
 LA LIGNE BRUTE DE `exercises`, avant le choix de la langue.

 Le contenu est un objet PAR LANGUE, validé en base par un schéma JSON
 versionné. Le choix se fait ici, et il est TOUT OU RIEN : si la langue demandée
 manque, la consigne ET les réponses viennent du français. Mélanger les deux
 donnerait une consigne anglaise avec des réponses françaises — c'est
 exactement la règle de `localizeExercise` côté web, et elle doit être la même
 sur les trois clients.
 */
struct ExerciseRow: Decodable, Sendable {
    struct Content: Decodable, Sendable {
        struct Choice: Decodable, Sendable {
            let id: String
            let label: String
        }
        let prompt: String?
        let explanation: String?
        let choices: [Choice]?
    }

    struct TextRef: Decodable, Sendable {
        let slug: String
    }

    let id: String
    let type: ExerciseType
    let subjectCode: String
    let content: [String: Content]?
    let textId: String?
    /**
     LA JOINTURE `texts(slug)`, QUI ARRIVE SOUS DEUX FORMES.

     PostgREST rend un objet pour une relation « un vers un » et un tableau
     quand il ne peut pas la prouver unique. Décoder une seule des deux formes
     ferait disparaître TOUTE la question (erreur de décodage), pas seulement le
     bouton « relire le texte ». On accepte donc les deux, et l'absence.
     */
    let text: TextRef?

    enum CodingKeys: String, CodingKey {
        case id
        case type
        case subjectCode = "subject_code"
        case content
        case textId = "text_id"
        case text = "texts"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        type = try container.decode(ExerciseType.self, forKey: .type)
        subjectCode = try container.decode(String.self, forKey: .subjectCode)
        content = try container.decodeIfPresent([String: Content].self, forKey: .content)
        textId = try container.decodeIfPresent(String.self, forKey: .textId)
        if let single = try? container.decodeIfPresent(TextRef.self, forKey: .text) {
            text = single
        } else {
            text = (try? container.decodeIfPresent([TextRef].self, forKey: .text))?.first
        }
    }

    /**
     La question dans une langue, ou `nil` quand elle n'est pas montrable.

     Une consigne vide ou une liste de réponses vide rend `nil`, comme sur le
     web : une question sans réponse n'est pas une question, et l'afficher
     mènerait à un écran où rien n'est cochable.
     */
    func localised(_ locale: OverlearnLocale) -> Exercise? {
        let chosen =
            content?[locale.rawValue] ?? content?[OverlearnLocale.default.rawValue]
        guard let chosen,
            let prompt = chosen.prompt, !prompt.isEmpty,
            let choices = chosen.choices, !choices.isEmpty
        else { return nil }

        let typo: (String) -> String = { applyTypography($0, locale) }
        return Exercise(
            id: id,
            type: type,
            subjectCode: subjectCode,
            prompt: typo(prompt),
            explanation: typo(chosen.explanation ?? ""),
            choices: choices.map { ExerciseChoice(id: $0.id, label: typo($0.label)) },
            textId: textId,
            // La jointure ne rend le texte que s'il est publié : un brouillon
            // laisse donc `nil`, et l'écran ne proposera pas de relire une page
            // qui n'existe pas encore.
            textSlug: text?.slug)
    }
}

// ---------------------------------------------------------------------------
// LA SÉRIE
// ---------------------------------------------------------------------------

/// Le genre d'une série, tel que l'enum `public.attempt_session_kind` le fixe.
public enum AttemptSessionKind: String, Decodable, Sendable {
    /// Entraînement ordinaire : `reformulation` et `comprehension`.
    case practice
    /// Test de positionnement : `positioning`, toutes matières confondues.
    case placement
}

/// La ligne de `attempt_sessions`, lue sous la RLS : une série devinée ne rend
/// rien, et l'écran tombe sur « introuvable », comme le `notFound()` du web.
public struct AttemptSession: Decodable, Sendable, Equatable, Identifiable {
    public let id: String
    public let childId: String
    public let kind: AttemptSessionKind
    public let subjectCode: String?
    public let levelCode: String?
    public let textId: String?
    public let endedAt: Date?

    enum CodingKeys: String, CodingKey {
        case id
        case childId = "child_id"
        case kind
        case subjectCode = "subject_code"
        case levelCode = "level_code"
        case textId = "text_id"
        case endedAt = "ended_at"
    }

    public init(
        id: String,
        childId: String,
        kind: AttemptSessionKind,
        subjectCode: String? = nil,
        levelCode: String? = nil,
        textId: String? = nil,
        endedAt: Date? = nil
    ) {
        self.id = id
        self.childId = childId
        self.kind = kind
        self.subjectCode = subjectCode
        self.levelCode = levelCode
        self.textId = textId
        self.endedAt = endedAt
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        childId = try container.decode(String.self, forKey: .childId)
        kind = try container.decode(AttemptSessionKind.self, forKey: .kind)
        subjectCode = try container.decodeIfPresent(String.self, forKey: .subjectCode)
        levelCode = try container.decodeIfPresent(String.self, forKey: .levelCode)
        textId = try container.decodeIfPresent(String.self, forKey: .textId)
        // Deux formes d'horodatage chez Postgres, avec ou sans fraction de
        // seconde : même lecture que `AttemptSessionStart` (ADR du décodage).
        let ended = try container.decodeIfPresent(String.self, forKey: .endedAt)
        endedAt = ended.flatMap(OverlearnTimestamp.date(from:))
    }

    public var hasEnded: Bool { endedAt != nil }
}

/// Ce que `attempt_session_state` compte pour UNE question : des RÉPONSES, pas
/// des lignes. Un saut n'est pas un essai (migration `20261111141600`).
public struct AttemptItemState: Decodable, Sendable, Equatable {
    public let exerciseId: String
    public let itemIndex: Int
    public let tries: Int
    public let correct: Bool
    public let skipped: Bool

    enum CodingKeys: String, CodingKey {
        case exerciseId = "exercise_id"
        case itemIndex = "item_index"
        case tries
        case correct
        case skipped
    }

    public init(
        exerciseId: String, itemIndex: Int = 0, tries: Int = 0, correct: Bool = false,
        skipped: Bool = false
    ) {
        self.exerciseId = exerciseId
        self.itemIndex = itemIndex
        self.tries = tries
        self.correct = correct
        self.skipped = skipped
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        exerciseId = try container.decode(String.self, forKey: .exerciseId)
        itemIndex = try container.decodeIfPresent(Int.self, forKey: .itemIndex) ?? 0
        tries = try container.decodeIfPresent(Int.self, forKey: .tries) ?? 0
        // `bool_or` rend `null` sur un groupe vide : le faux est la bonne
        // lecture, et une erreur de décodage ferait perdre toute la série.
        correct = try container.decodeIfPresent(Bool.self, forKey: .correct) ?? false
        skipped = try container.decodeIfPresent(Bool.self, forKey: .skipped) ?? false
    }
}

/**
 `attempt_session_state(p_session_id)` — OÙ EN EST-ON, selon la base.

 Le client ne garde JAMAIS cet état : il le redemande après chaque réponse.
 C'est la règle écrite dans `docs/ios/parite.md` (§ « le lecteur d'exercice »),
 et elle n'est pas un détail d'implémentation — un état gardé en mémoire est
 modifiable, et perdu au redémarrage au milieu d'une série.

 `maxTries` vient d'`app_settings` (`attempts_max_tries_per_item`) : c'est un
 réglage d'Aïda, jamais une constante du client.
 */
public struct AttemptSessionState: Decodable, Sendable, Equatable {
    public let ended: Bool
    public let maxTries: Int
    public let showTimer: Bool
    public let items: [AttemptItemState]

    enum CodingKeys: String, CodingKey {
        case ended
        case maxTries = "max_tries"
        case showTimer = "show_timer"
        case items
    }

    public init(
        ended: Bool = false, maxTries: Int = 2, showTimer: Bool = false,
        items: [AttemptItemState] = []
    ) {
        self.ended = ended
        self.maxTries = maxTries
        self.showTimer = showTimer
        self.items = items
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        ended = try container.decodeIfPresent(Bool.self, forKey: .ended) ?? false
        /*
          LE PLAFOND N'A PAS DE VALEUR DE REPLI INVENTÉE, ET C'EST VOULU.

          `app_setting_int('attempts_max_tries_per_item', 2)` répond toujours :
          la fonction porte elle-même son défaut. Un repli écrit ici serait un
          SECOND réglage, qui divergerait le jour où Aïda change le premier. On
          décode donc sans valeur de secours, et une réponse sans ce champ est
          une réponse qu'on ne sait pas lire — ce que le décodeur dira.
        */
        maxTries = try container.decode(Int.self, forKey: .maxTries)
        showTimer = try container.decodeIfPresent(Bool.self, forKey: .showTimer) ?? false
        items = try container.decodeIfPresent([AttemptItemState].self, forKey: .items) ?? []
    }

    /// L'état d'une question, ou `nil` si rien n'a encore été tenté dessus.
    public func item(for exerciseId: String) -> AttemptItemState? {
        items.first { $0.exerciseId == exerciseId }
    }
}

/// Ce que `record_attempt` écrit dans son `jsonb` de retour.
public struct AttemptOutcome: Decodable, Sendable, Equatable {
    public let isCorrect: Bool
    public let triesLeft: Int
    /// `answered` ou `skipped`. C'est CETTE clé que l'écran lit — pas l'absence
    /// d'erreur.
    public let outcome: String
    /// Vrai quand la BASE a décidé seule de sauter : l'exercice a été dépublié
    /// pendant que l'enfant était dessus.
    public let autoSkipped: Bool

    enum CodingKeys: String, CodingKey {
        case isCorrect = "is_correct"
        case triesLeft = "tries_left"
        case outcome
        case autoSkipped = "auto_skipped"
    }

    public init(
        isCorrect: Bool = false, triesLeft: Int = 0, outcome: String = "answered",
        autoSkipped: Bool = false
    ) {
        self.isCorrect = isCorrect
        self.triesLeft = triesLeft
        self.outcome = outcome
        self.autoSkipped = autoSkipped
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isCorrect = try container.decodeIfPresent(Bool.self, forKey: .isCorrect) ?? false
        triesLeft = try container.decodeIfPresent(Int.self, forKey: .triesLeft) ?? 0
        outcome = try container.decodeIfPresent(String.self, forKey: .outcome) ?? "answered"
        autoSkipped = try container.decodeIfPresent(Bool.self, forKey: .autoSkipped) ?? false
    }

    /// La question a été ÉCARTÉE : elle est réglée, on ne la repose pas.
    public var wasSkipped: Bool { outcome == "skipped" }
}
