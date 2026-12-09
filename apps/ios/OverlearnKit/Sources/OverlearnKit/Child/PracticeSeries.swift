import Foundation

/**
 LA SÉRIE, TELLE QUE LA BASE LA REND — ET PLUS TELLE QUE CE FICHIER LA DÉDUIT.

 Ce fichier portait l'avertissement inverse : il était la DEUXIÈME
 implémentation de trois conclusions qui vivaient aussi dans
 `apps/web/app/enfant/serie/[id]/page.tsx`, en TypeScript —

   1. quelles questions une série pose, selon son genre et son texte ;
   2. si une question est réglée : trouvée, écartée, ou essais épuisés ;
   3. laquelle est en cours : la première qui ne l'est pas.

 Elles sont parties en SQL (`practice_session_view`, migration
 `20261209120000`). Ce qui reste ici est un DÉCODEUR : il lit la réponse, et il
 choisit la langue. Rien d'autre.

 Pourquoi c'était à faire avant Android : le web et iOS donnaient la même
 réponse, et des tests le tenaient de chaque côté. La troisième copie est celle
 qui aurait divergé, parce que personne ne relit les deux autres en l'écrivant.

 CE QUE CE FICHIER NE FAIT PLUS, ET QUI LE FAIT MAINTENANT :
   - `practiceTypes(kind:hasText:)` a disparu. Le filtre de type est dans la
     fonction SQL, qui sait qu'un positionnement ne pose que des `positioning` ;
   - `isSettled(_:)` a disparu. Chaque question arrive avec son `settled`, conclu
     par la base avec le plafond d'`app_settings` ;
   - la question en cours n'est plus CHERCHÉE : la base en donne
     l'identifiant, et `current` ne fait que le retrouver dans la liste.
 */

/// Une question de la série, avec l'état que la base vient de rendre.
public struct PracticeItem: Sendable, Equatable, Identifiable {
    public let exercise: Exercise
    /// Les RÉPONSES, pas les lignes : un saut n'est pas un essai.
    public let tries: Int
    public let correct: Bool
    /// La question a été écartée : elle est réglée, on ne la repose pas.
    public let skipped: Bool
    /**
     RÉGLÉE — et c'est la base qui le dit.

     Trouvée, écartée, ou essais épuisés : les trois comptent, et le plafond
     vient d'`app_settings`. Ce booléen n'est pas recalculé ici, et c'est tout
     l'objet du lot : le jour où Aïda change le plafond, les trois clients
     changent ensemble.
     */
    public let settled: Bool

    public var id: String { exercise.id }

    public init(exercise: Exercise, tries: Int, correct: Bool, skipped: Bool, settled: Bool) {
        self.exercise = exercise
        self.tries = tries
        self.correct = correct
        self.skipped = skipped
        self.settled = settled
    }
}

/**
 Une série vue d'un écran : ses questions dans l'ordre de la base, leur état, et
 celle qui est en cours.

 ELLE NE GARDE RIEN. Chaque instance est fabriquée à partir d'une réponse
 fraîche de `practice_session_view` : le modèle en reconstruit une après chaque
 réponse, au lieu de modifier celle qu'il tient. Un état local modifié est un
 état qu'on finit par croire.
 */
public struct PracticeSeries: Sendable, Equatable {
    public let session: AttemptSession
    public let maxTries: Int
    public let showTimer: Bool
    /// Les questions publiées de la série, dans l'ordre de la base.
    public let items: [PracticeItem]
    /// Combien sont réglées — le numérateur de « Question 3 sur 5 ». Compté par
    /// la base, pas ici.
    public let settledCount: Int
    /// La question en cours, DÉSIGNÉE par la base. `nil` sur une série close.
    public let currentExerciseId: String?

    public init(
        session: AttemptSession,
        maxTries: Int,
        showTimer: Bool = false,
        items: [PracticeItem],
        settledCount: Int,
        currentExerciseId: String?
    ) {
        self.session = session
        self.maxTries = maxTries
        self.showTimer = showTimer
        self.items = items
        self.settledCount = settledCount
        self.currentExerciseId = currentExerciseId
    }

    /// La question en cours : une RECHERCHE de l'identifiant que la base a
    /// donné, et non la première non réglée recalculée ici.
    public var current: PracticeItem? {
        guard let currentExerciseId else { return nil }
        return items.first { $0.exercise.id == currentExerciseId }
    }

    /**
     Le DÉNOMINATEUR de « Question 3 sur 5 » : les questions affichables.

     Il compte les questions localisées, pas le `total` de la base, parce
     qu'une question sans contenu dans aucune langue est écartée au décodage.
     Afficher « sur 5 » en n'ayant que quatre questions à poser serait un
     compte qui ne tombe jamais juste. Le web fait le même choix, et pour la
     même raison (`view.items.length`).
     */
    public var total: Int { items.count }

    /// La série est-elle finie ? Soit la base l'a close, soit elle ne désigne
    /// plus de question en cours.
    public var isOver: Bool { session.hasEnded || current == nil }

    /// La part réglée, entre 0 et 1, pour la barre. Une série vide ne divise pas
    /// par zéro — elle n'a simplement rien à montrer.
    public var progress: Double {
        guard total > 0 else { return 0 }
        return Double(settledCount) / Double(total)
    }

    /// Une question par son identifiant : c'est ainsi que le retour sur la
    /// réponse retrouve CELLE qu'on vient de quitter.
    public func item(id: String) -> PracticeItem? {
        items.first { $0.exercise.id == id }
    }
}

/**
 LA RÉPONSE BRUTE DE `practice_session_view`, avant le choix de la langue.

 Chaque question y arrive dans la forme de la table `exercises` — mêmes noms de
 champs, jointure `texts` comprise — ce qui laisse `ExerciseRow` la décoder
 telle quelle. Une forme à part aurait demandé un second décodeur, donc un
 second endroit où la lecture du contenu peut diverger.
 */
struct PracticeViewRow: Decodable, Sendable {
    struct ItemRow: Decodable, Sendable {
        let exercise: ExerciseRow
        let tries: Int
        let correct: Bool
        let skipped: Bool
        let settled: Bool

        private enum CodingKeys: String, CodingKey {
            case tries, correct, skipped, settled
        }

        init(from decoder: any Decoder) throws {
            // La question est décodée depuis le MÊME objet : la vue l'y rend à
            // plat, comme la table.
            exercise = try ExerciseRow(from: decoder)
            let container = try decoder.container(keyedBy: CodingKeys.self)
            tries = try container.decodeIfPresent(Int.self, forKey: .tries) ?? 0
            correct = try container.decodeIfPresent(Bool.self, forKey: .correct) ?? false
            skipped = try container.decodeIfPresent(Bool.self, forKey: .skipped) ?? false
            /*
              `settled` N'A PAS DE REPLI, ET C'EST VOULU.

              C'est la conclusion que ce lot a déplacée en SQL. Un repli écrit
              ici (« faux si le champ manque ») reposerait une question déjà
              réglée, et surtout il recréerait une règle côté client — celle
              qu'on vient d'enlever. Une réponse sans ce champ est une réponse
              qu'on ne sait pas lire, et le décodeur le dira.
            */
            settled = try container.decode(Bool.self, forKey: .settled)
        }
    }

    let session: AttemptSession
    let maxTries: Int
    let showTimer: Bool
    let items: [ItemRow]
    let settledCount: Int
    let currentExerciseId: String?

    private enum CodingKeys: String, CodingKey {
        case session
        case maxTries = "max_tries"
        case showTimer = "show_timer"
        case items
        case settledCount = "settled_count"
        case currentExerciseId = "current_exercise_id"
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        session = try container.decode(AttemptSession.self, forKey: .session)
        /*
          LE PLAFOND N'A PAS DE VALEUR DE REPLI INVENTÉE, ET C'EST VOULU.

          `app_setting_int('attempts_max_tries_per_item', 2)` répond toujours :
          la fonction porte elle-même son défaut. Un repli écrit ici serait un
          SECOND réglage, qui divergerait le jour où Aïda change le premier.
        */
        maxTries = try container.decode(Int.self, forKey: .maxTries)
        showTimer = try container.decodeIfPresent(Bool.self, forKey: .showTimer) ?? false
        items = try container.decodeIfPresent([ItemRow].self, forKey: .items) ?? []
        settledCount = try container.decodeIfPresent(Int.self, forKey: .settledCount) ?? 0
        currentExerciseId = try container.decodeIfPresent(
            String.self, forKey: .currentExerciseId)
    }

    /// La série dans une langue. Une question sans contenu montrable est
    /// écartée, comme ailleurs : une question sans réponse n'est pas une
    /// question.
    func localised(_ locale: OverlearnLocale) -> PracticeSeries {
        PracticeSeries(
            session: session,
            maxTries: maxTries,
            showTimer: showTimer,
            items: items.compactMap { row in
                guard let exercise = row.exercise.localised(locale) else { return nil }
                return PracticeItem(
                    exercise: exercise, tries: row.tries, correct: row.correct,
                    skipped: row.skipped, settled: row.settled)
            },
            settledCount: settledCount,
            currentExerciseId: currentExerciseId)
    }
}

/**
 LE RETOUR SUR LA RÉPONSE, comme état de vue EXPLICITE.

 Sur le web, il voyage dans l'adresse (`?f=`, `?x=`, `?left=`) parce qu'une page
 rendue côté serveur n'a pas d'autre mémoire. `docs/ios/parite.md` prévient que
 la reproduire par mimétisme — des « URL internes » — serait le piège, et que le
 bon réflexe est de NOMMER l'état.

 Pourquoi il ne peut pas être déduit : la question qui vient d'être réglée n'est
 plus la question « en cours » — l'état relu désigne déjà la suivante. Sans ce
 transport, l'explication disparaîtrait au moment précis où elle doit être lue.
 */
public struct PracticeFeedback: Sendable, Equatable {
    public let exercise: Exercise
    public let wasCorrect: Bool
    /**
     Le LIBELLÉ de la bonne réponse, ou `nil`.

     Il ne vient pas d'une colonne — un client ne peut pas lire
     `correct_choice_id`, et `practice_session_view` ne le rend pas davantage —
     mais de `settled_exercise_answer`, qui ne répond que sur une question déjà
     réglée dans cette série. `nil` est donc un cas normal : la base a refusé de
     dire, et l'écran n'a rien à afficher.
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
    /**
     LES BADGES TOMBÉS PENDANT CETTE SÉRIE, et pas les autres.

     Vide veut dire « aucun aujourd'hui », et l'écran n'affiche alors rien —
     comme le web. Le filtre est fait par la requête, sur `started_at` : cet
     écran ne décide pas ce qui est récent.

     Une lecture ratée laisse la liste vide : l'enfant voit sa page de fin et
     ses chiffres, sans un refus pour une décoration.
     */
    public let badges: [ChildBadge]

    public init(
        metrics: ChildMetrics, isPlacement: Bool, sessionEnded: Bool,
        badges: [ChildBadge] = []
    ) {
        self.metrics = metrics
        self.isPlacement = isPlacement
        self.sessionEnded = sessionEnded
        self.badges = badges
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
