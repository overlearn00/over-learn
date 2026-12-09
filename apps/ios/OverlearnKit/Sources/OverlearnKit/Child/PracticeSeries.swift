import Foundation

/**
 LA SÉRIE, ASSEMBLÉE — ET LE SEUL ENDROIT OÙ ELLE L'EST.

 ⚠️ CE FICHIER EST UNE DEUXIÈME IMPLÉMENTATION, ET IL FAUT LE DIRE EN TÊTE.

 Trois choses y sont dérivées de ce que la base rend :

   1. **quelles questions** une série pose, à partir de son genre et de son
      texte (`attempt_sessions.kind`, `text_id`) ;
   2. **si une question est RÉGLÉE** : trouvée, écartée, ou essais épuisés ;
   3. **laquelle est en cours** : la première qui ne l'est pas.

 Aucune des trois n'existe en SQL aujourd'hui. Elles vivent dans
 `apps/web/app/enfant/serie/[id]/page.tsx`, en TypeScript, et le relevé de la
 phase I0 (`docs/ios/logique-a-deplacer.md`) ne les a pas vues : il a inventorié
 les ACTIONS serveur, pas le rendu des pages. Les porter ici, c'est donc écrire
 la deuxième des trois copies — exactement ce que `CLAUDE.md` refuse.

 POURQUOI ELLES SONT ÉCRITES ICI QUAND MÊME, et ce que ça coûte :

   - la base expose déjà TOUTES les données nécessaires
     (`attempt_session_state` rend essais, réussite, saut et `max_tries`) : il
     ne manque pas une donnée, il manque une FONCTION qui conclue ;
   - sans cette dérivation, l'écran de série n'existe pas, et I3 ne livre rien ;
   - la parité exige le même résultat que le web pour un même profil, donc la
     même conclusion, à la ligne.

 Ce qui est donc tenu, en attendant le lot SQL : **un seul endroit**, pur,
 testé, sans réseau et sans vue. Pas une ligne de cette dérivation dans un
 écran. Le jour où une fonction `practice_session_view(p_session_id)` rendra la
 liste ordonnée, la question en cours et l'état de chacune, ce fichier devient
 un décodeur et les trois clients perdent trois occasions de diverger. Le besoin
 exact est écrit dans le rapport de la phase I3 et dans
 `docs/ios/logique-a-deplacer.md`.
 */

/// Les types de questions qu'une série pose, décidés par son genre.
///
/// PARITÉ MOT POUR MOT avec le web : une série de POSITIONNEMENT ne pose que
/// des exercices de ce type, toutes matières confondues — sans ce filtre, le
/// test servirait les mêmes questions que l'entraînement et ne positionnerait
/// rien. Une série rattachée à un TEXTE ne pose que la compréhension de ce
/// texte. Le reste est de l'entraînement ordinaire.
public func practiceTypes(kind: AttemptSessionKind, hasText: Bool) -> [ExerciseType] {
    if kind == .placement { return [.positioning] }
    if hasText { return [.comprehension] }
    return [.reformulation, .comprehension]
}

/**
 Une série vue d'un écran : ses questions dans l'ordre de la base, et l'état
 que la base vient de rendre.

 ELLE NE GARDE RIEN. Chaque instance est fabriquée à partir d'une réponse
 fraîche de `attempt_session_state` : le modèle en reconstruit une après chaque
 réponse, au lieu de modifier celle qu'il tient. Un état local modifié est un
 état qu'on finit par croire.
 */
public struct PracticeSeries: Sendable, Equatable {
    public let session: AttemptSession
    public let state: AttemptSessionState
    /// Les questions, dans l'ordre rendu par la base (`created_at`).
    public let exercises: [Exercise]

    public init(session: AttemptSession, state: AttemptSessionState, exercises: [Exercise]) {
        self.session = session
        self.state = state
        self.exercises = exercises
    }

    /**
     LA QUESTION EST-ELLE RÉGLÉE ?

     Trois façons de l'être, et elles comptent toutes les trois :
       - elle a été TROUVÉE (`correct`) ;
       - elle a été ÉCARTÉE (`skipped`) — sauter vaut régler : on ne la repose
         pas, et elle n'entre dans aucun chiffre ;
       - les ESSAIS sont épuisés (`tries >= max_tries`), et `tries` ne compte que
         les RÉPONSES, un saut n'en étant pas une (migration `20261111141600`).

     Le plafond vient d'`app_settings`, par la base : jamais d'un nombre écrit
     ici.
     */
    public func isSettled(_ exercise: Exercise) -> Bool {
        guard let item = state.item(for: exercise.id) else { return false }
        return item.correct || item.skipped || item.tries >= state.maxTries
    }

    /// La question en cours : la première qui n'est pas réglée.
    public var current: Exercise? {
        exercises.first { !isSettled($0) }
    }

    /// Combien de questions sont réglées — le numérateur de « Question 3 sur 5 »
    /// et la barre d'avancement.
    public var settledCount: Int {
        exercises.filter(isSettled).count
    }

    public var total: Int { exercises.count }

    /// La série est-elle finie ? Soit la base l'a close, soit plus rien n'est à
    /// poser.
    public var isOver: Bool { session.hasEnded || current == nil }

    /// La part réglée, entre 0 et 1, pour la barre. Une série vide ne divise pas
    /// par zéro — elle n'a simplement rien à montrer.
    public var progress: Double {
        guard total > 0 else { return 0 }
        return Double(settledCount) / Double(total)
    }

    /// Une question par son identifiant : c'est ainsi que le retour sur la
    /// réponse retrouve CELLE qu'on vient de quitter.
    public func exercise(id: String) -> Exercise? {
        exercises.first { $0.id == id }
    }
}

/**
 LE RETOUR SUR LA RÉPONSE, comme état de vue EXPLICITE.

 Sur le web, il voyage dans l'adresse (`?f=`, `?x=`, `?left=`) parce qu'une page
 rendue côté serveur n'a pas d'autre mémoire. `docs/ios/parite.md` prévient que
 la reproduire par mimétisme — des « URL internes » — serait le piège, et que le
 bon réflexe est de NOMMER l'état.

 Pourquoi il ne peut pas être déduit : la question qui vient d'être réglée n'est
 plus la question « en cours » — l'état recalculé désigne déjà la suivante. Sans
 ce transport, l'explication disparaîtrait au moment précis où elle doit être
 lue.
 */
public struct PracticeFeedback: Sendable, Equatable {
    public let exercise: Exercise
    public let wasCorrect: Bool
    /**
     Le LIBELLÉ de la bonne réponse, ou `nil`.

     Il ne vient pas d'une colonne — un client ne peut pas lire
     `correct_choice_id` — mais de `settled_exercise_answer`, qui ne répond que
     sur une question déjà réglée dans cette série. `nil` est donc un cas
     normal : la base a refusé de dire, et l'écran n'a rien à afficher.
     */
    public let correctLabel: String?
    /// Reste-t-il une question après celle-ci ? Décide du libellé du bouton
    /// (« Question suivante » ou « Terminer »).
    public let hasNext: Bool

    public init(
        exercise: Exercise, wasCorrect: Bool, correctLabel: String?, hasNext: Bool
    ) {
        self.exercise = exercise
        self.wasCorrect = wasCorrect
        self.correctLabel = correctLabel
        self.hasNext = hasNext
    }
}

/// Ce que l'écran de fin affiche. Les deux nombres viennent de
/// `child_metrics` ; `isPlacement` décide d'une PHRASE, pas d'un calcul.
public struct PracticeSummary: Sendable, Equatable {
    public let metrics: ChildMetrics
    public let isPlacement: Bool
    /// La série est-elle déjà close en base ? Si non, le bouton de l'étape
    /// suivante la ferme d'abord — un écran de fin qui laisse la série ouverte
    /// compterait encore le temps passé.
    public let sessionEnded: Bool

    public init(metrics: ChildMetrics, isPlacement: Bool, sessionEnded: Bool) {
        self.metrics = metrics
        self.isPlacement = isPlacement
        self.sessionEnded = sessionEnded
    }
}

/**
 OÙ EN EST L'ÉCRAN DE SÉRIE — les cinq états, nommés.

 Ils remplacent les redirections et les paramètres d'adresse du web, et c'est le
 point dur que `docs/ios/parite.md` annonce : « ce sont des états de navigation
 à modéliser explicitement ». Ils sont ici, dans un type fermé, donc une
 branche oubliée ne compile pas.
 */
public enum PracticeStage: Sendable, Equatable {
    /// La série se charge (ou se recharge après une réponse).
    case loading
    /// Une question est posée. `triesLeft` n'est rempli que lorsqu'un essai
    /// vient d'échouer ET qu'il en reste : l'écran annonce l'erreur, mais PAS
    /// l'explication — la donner ici rendrait le second essai sans objet.
    case question(Exercise, triesLeft: Int?)
    /// La question vient d'être réglée : verdict, bonne réponse, explication.
    case feedback(PracticeFeedback)
    /// Fin de série.
    case finished(PracticeSummary)
    /// La série n'a pas pu être lue : la clé du message, et un retour.
    case failed(String)
}
