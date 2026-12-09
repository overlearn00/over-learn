import Foundation
import PostgREST

/**
 LA FRONTIÈRE DE L'ENTRAÎNEMENT : un appel par geste, et Postgres décide.

 Comme `ParentGateway`, ce fichier ne contient AUCUNE règle. Il ne compare pas
 une réponse à la bonne (`record_attempt` le fait, et `correct_choice_id` n'est
 lisible par aucun client), ne compte pas les essais (`record_attempt` et
 `attempt_session_state` le font), ne décide pas du droit d'accès
 (`access_state` le fait), ne choisit pas la matière du jour
 (`daily_exercise` le fait), ne rattrape pas une question dépubliée
 (`p_skip_if_unpublished` le fait, en une transaction). Il traduit un refus en
 CLÉ `ui_strings`, et c'est tout ce qu'il ajoute.

 POURQUOI UN PROTOCOLE À PART DE `ParentGateway`, et non quelques méthodes de
 plus : les deux surfaces ne parlent pas à la même personne. Un écran d'enfant
 ne doit pas pouvoir lire `account_state()`, la liste des profils ou l'état du
 code parental — et la façon la plus sûre de l'empêcher est qu'il n'ait pas
 l'objet qui sait les demander. La RLS reste la barrière réelle ; ceci est la
 barrière de conception.

 CONSÉQUENCE ASSUMÉE : `accessState()` et `subjects()` sont déclarées DEUX FOIS,
 une fois par passerelle. C'est une répétition de deux signatures, pas de deux
 règles : les deux implémentations appellent la même fonction SQL, et la base
 répond la même chose. L'alternative — une troisième passerelle « commune »
 injectée dans les deux modèles — coûterait plus de câblage qu'elle n'en
 économise, et on relirait trois fichiers pour suivre un appel.
 */
public protocol ChildGateway: Sendable {
    // ------------------------------------------------------------- lectures
    /// Le droit d'accès du compte. L'enfant ne voit ni prix ni achat : le mur
    /// d'accès lui dit de prévenir un adulte (`components/paywall.tsx`).
    func accessState() async throws -> AccessState
    /// Les matières publiées, dans l'ordre d'Aïda.
    func subjects() async throws -> [Subject]
    /// La matière du jour, sa taille, et l'état « déjà fait aujourd'hui ».
    func dailyExercise(childId: String) async throws -> DailyExercise
    /**
     Les questions publiées pour un niveau, filtrées par la base.

     TOUS LES FILTRES SONT POSÉS CÔTÉ SERVEUR, y compris la fenêtre de
     publication (`status = 'published'` et `publish_at` nul ou passé). Les
     poser ici reviendrait à transporter des questions non publiées jusqu'à
     l'appareil d'un enfant pour les y jeter — et à ce moment-là elles sont
     déjà sorties de la base.
     */
    func exercises(
        levelCode: String, subjectCode: String?, textId: String?, types: [ExerciseType],
        locale: OverlearnLocale
    ) async throws -> [Exercise]
    /// La ligne de la série, ou `nil` : la RLS ne rend que les séries des
    /// enfants de ce compte.
    func session(id: String) async throws -> AttemptSession?
    /// Où en est la série, selon la base. Redemandé après chaque réponse.
    /// La série vue par la base : ses questions, leur état, celle qui est en
    /// cours. Une seule lecture, et aucune conclusion à tirer ici.
    func practiceSeries(id: String, locale: OverlearnLocale) async throws -> PracticeSeries
    /**
     La bonne réponse d'une question DÉJÀ RÉGLÉE, ou `nil`.

     `settled_exercise_answer` ne répond que sur une question réglée dans CETTE
     série : tant qu'un essai reste, elle rend `null`. C'est elle qui protège le
     second essai, et c'est pour cela que l'écran ne lit jamais une colonne.
     */
    func settledAnswer(sessionId: String, exerciseId: String) async throws -> String?
    /// Les chiffres de la série qui vient de finir, comptés par question.
    func metrics(childId: String, sessionId: String?) async throws -> ChildMetrics

    // -------------------------------------------------------------- lecture
    /**
     LA BIBLIOTHÈQUE DE L'ÉLÈVE : textes thématiques ET leçons, en une liste.

     `child_library` rend la liste ET l'avancement, et c'est elle qui trie.
     Deux lectures séparées obligeraient chaque client à fusionner à sa façon,
     et « 3 pages lues sur 5 » ne voudrait pas dire la même chose sur le
     téléphone du frère et sur l'ordinateur familial.
     */
    func library(
        childId: String, type: ResourceType?, subjectCode: String?, locale: OverlearnLocale
    ) async throws -> [LibraryEntry]
    /**
     LES PAGES D'UNE RESSOURCE, DÉCOUPÉES PAR LA BASE.

     Le découpage n'est pas de la mise en page égarée au mauvais endroit : le
     numéro de page est ENREGISTRÉ avec l'avancement, et les trois clients
     doivent découper à l'identique — sinon « page 2 sur 3 » ne désigne pas le
     même passage d'un appareil à l'autre, et l'enfant qui reprend ne retrouve
     pas où il en était.
     */
    func resourcePages(
        type: ResourceType, resourceId: String, locale: OverlearnLocale
    ) async throws -> [ResourcePage]
    /// Le confort de lecture enregistré pour cet enfant. La RLS vérifie la
    /// filiation : la ligne d'un enfant d'un autre compte n'est pas rendue.
    func readingPreferences(childId: String) async throws -> ReadingPreferences

    // ------------------------------------------------------------ écritures
    /**
     NOTER UNE PAGE LUE.

     Tout le travail est en base : `record_reading_progress` vérifie la
     filiation, compte les pages À PARTIR DE LA RESSOURCE (jamais à partir de
     ce que dit le client), refuse une page hors de la ressource et pose les
     dates sur l'heure applicative.
     */
    func recordReadingProgress(
        childId: String, type: ResourceType, resourceId: String, page: Int,
        locale: OverlearnLocale
    ) async throws
    /// Enregistre le confort de lecture. Les bornes et la liste des polices
    /// sont tenues par `set_reading_preferences` (ADR 0059) : un réglage hors
    /// bornes est RAMENÉ par la base, pas refusé par l'écran.
    func saveReadingPreferences(childId: String, preferences: ReadingPreferences) async throws

    /// Ouvre une série. Le NIVEAU vient de l'enfant, en base : on ne l'annonce
    /// pas (OL069 refuserait un désaccord).
    func startSession(childId: String, kind: AttemptSessionKind, subjectCode: String?)
        async throws -> String
    /// Enregistre une réponse. Le client envoie le choix coché, jamais « j'ai
    /// bon ».
    func recordAttempt(
        sessionId: String, exerciseId: String, choiceId: String, elapsedMs: Int?
    ) async throws -> AttemptOutcome
    /// Clôt la série. La date de fin est posée par la base, sur l'heure
    /// applicative.
    func endSession(id: String) async throws
}

/**
 L'IMPLÉMENTATION RÉELLE : PostgREST, avec le jeton DU PARENT.

 Oui, du parent : un enfant n'a pas de compte (décision produit), et toutes les
 fonctions de l'entraînement vérifient `auth.uid()` contre `children.parent_id`.
 L'appareil, lui, sait quel enfant joue — c'est le drapeau du Trousseau de
 l'ADR 0050 —, et la base revérifie la filiation à chaque appel. Un identifiant
 d'enfant d'une autre famille écrit à la main ne rend donc rien du tout.

 Le jeton est relu AVANT CHAQUE REQUÊTE, pour la raison écrite dans
 `SupabaseParentGateway` : un en-tête figé au lancement déconnecterait l'enfant
 au bout d'une heure, au milieu d'une série.
 */
public final class SupabaseChildGateway: ChildGateway {
    private let client: PostgrestClient
    private let tokens: any AuthGateway

    public init(config: OverlearnConfig, tokens: any AuthGateway) {
        self.client = PostgrestClient(
            url: config.supabaseURL.appendingPathComponent("rest/v1"),
            headers: ["apikey": config.publishableKey],
            logger: nil,
            fetch: OverlearnHTTP.fetch
        )
        self.tokens = tokens
    }

    private func authorised() async throws -> PostgrestClient {
        guard let token = await tokens.accessToken() else {
            #if DEBUG
                OverlearnLog.refusal(
                    call: "authorised()", reason: "aucun jeton d'accès (session absente)")
            #endif
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }
        return client.setAuth(token)
    }

    /**
     Un `jsonb` rendu par une fonction, décodé — avec des arguments TYPÉS.

     `SupabaseParentGateway` a son propre `rpcValue`, borné à des arguments
     texte : tous les appels de l'espace parent en sont. Ici, `record_attempt`
     prend des entiers et un booléen, et les envoyer en chaînes de caractères
     laisserait Postgres les convertir — donc accepter « 1 » là où un vrai
     booléen est attendu, et refuser « vrai » sans qu'on sache pourquoi. On
     passe donc une structure `Encodable` : les types du JSON sont ceux de la
     signature SQL.
     */
    private func rpcValue<P: Encodable & Sendable, T: Decodable>(
        _ function: String, _ params: P, as type: T.Type = T.self
    ) async throws -> T {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<T> =
                try await client.rpc(function, params: params).execute()
            return response.value
        } catch let failure as OverlearnRequestFailure {
            throw failure
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    /// Même chose, sans argument.
    private func rpcValue<T: Decodable>(_ function: String, as type: T.Type = T.self)
        async throws -> T
    {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<T> = try await client.rpc(function).execute()
            return response.value
        } catch let failure as OverlearnRequestFailure {
            throw failure
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    // ------------------------------------------------------------- lectures

    public func accessState() async throws -> AccessState {
        try await rpcValue("access_state")
    }

    public func subjects() async throws -> [Subject] {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<[Subject]> =
                try await client
                .from("subjects")
                .select("code,label,short_label")
                .eq("is_active", value: true)
                .order("sort_order")
                .execute()
            return response.value
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    private struct ChildParam: Encodable, Sendable { let p_child_id: String }

    public func dailyExercise(childId: String) async throws -> DailyExercise {
        try await rpcValue("daily_exercise", ChildParam(p_child_id: childId))
    }

    public func exercises(
        levelCode: String, subjectCode: String?, textId: String?, types: [ExerciseType],
        locale: OverlearnLocale
    ) async throws -> [Exercise] {
        let client = try await authorised()
        do {
            var query =
                client
                .from("exercises")
                .select("id,type,subject_code,content,text_id,texts(slug)")
                .eq("status", value: "published")
                // LA FENÊTRE DE PUBLICATION, MOT POUR MOT COMME LE WEB
                // (`lib/content.ts`, `PUBLISH_WINDOW`) : `now()` et non
                // `app_now()`, parce que le décalage d'un compte de test sert à
                // simuler des JOURS pour les séries et les badges, pas à sortir
                // un contenu avant l'heure décidée par Aïda.
                .or("publish_at.is.null,publish_at.lte.now")
                .eq("level_code", value: levelCode)
            if let subjectCode, !subjectCode.isEmpty {
                query = query.eq("subject_code", value: subjectCode)
            }
            if let textId, !textId.isEmpty {
                query = query.eq("text_id", value: textId)
            }
            if !types.isEmpty {
                query = query.in("type", values: types.map(\.rawValue))
            }
            // L'ORDRE EST CELUI DE LA BASE, et c'est l'ordre des questions de la
            // série : `created_at`, comme le web. Un tri posé ici donnerait deux
            // séries différentes pour une même base.
            let response: PostgrestResponse<[ExerciseRow]> =
                try await query.order("created_at").execute()
            return response.value.compactMap { $0.localised(locale) }
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func session(id: String) async throws -> AttemptSession? {
        let client = try await authorised()
        do {
            // Une ligne au plus, et aucune clause sur le parent : c'est la RLS
            // de `attempt_sessions` qui la porte. L'écrire ici laisserait croire
            // que c'est elle qui protège.
            let response: PostgrestResponse<[AttemptSession]> =
                try await client
                .from("attempt_sessions")
                .select("id,child_id,kind,subject_code,level_code,text_id,ended_at")
                .eq("id", value: id)
                .limit(1)
                .execute()
            return response.value.first
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    private struct SessionParam: Encodable, Sendable { let p_session_id: String }

    public func practiceSeries(id: String, locale: OverlearnLocale) async throws
        -> PracticeSeries
    {
        let row: PracticeViewRow = try await rpcValue(
            "practice_session_view", SessionParam(p_session_id: id))
        // La langue est le SEUL choix qui reste au client.
        return row.localised(locale)
    }

    private struct SettledParam: Encodable, Sendable {
        let p_session_id: String
        let p_exercise_id: String
    }

    public func settledAnswer(sessionId: String, exerciseId: String) async throws -> String? {
        try await rpcValue(
            "settled_exercise_answer",
            SettledParam(p_session_id: sessionId, p_exercise_id: exerciseId),
            as: String?.self)
    }

    private struct MetricsParams: Encodable, Sendable {
        let p_child_id: String
        let p_session_id: String?
    }

    public func metrics(childId: String, sessionId: String?) async throws -> ChildMetrics {
        try await rpcValue(
            "child_metrics", MetricsParams(p_child_id: childId, p_session_id: sessionId))
    }

    // ------------------------------------------------------------ écritures

    private struct StartParams: Encodable, Sendable {
        let p_child_id: String
        let p_kind: String
        let p_subject_code: String?
    }

    public func startSession(
        childId: String, kind: AttemptSessionKind, subjectCode: String?
    ) async throws -> String {
        // PAS DE `p_level_code` : depuis la migration
        // `20261129110000_skip_unpublished_and_level_from_child.sql`, le niveau
        // vient de `children.level_code` et un niveau annoncé différent est
        // refusé (OL069). L'annoncer serait un aller-retour pour rendre à la
        // base ce qu'elle sait déjà, et une valeur que le client POURRAIT
        // forger — or le niveau de la série choisit les questions posées.
        try await rpcValue(
            "start_attempt_session",
            StartParams(
                p_child_id: childId, p_kind: kind.rawValue,
                p_subject_code: (subjectCode?.isEmpty == false) ? subjectCode : nil))
    }

    private struct AttemptParams: Encodable, Sendable {
        let p_session_id: String
        let p_exercise_id: String
        let p_choice_id: String
        let p_item_index: Int
        let p_hints_used: Int
        let p_client_elapsed_ms: Int?
        let p_outcome: String
        let p_skip_if_unpublished: Bool
    }

    public func recordAttempt(
        sessionId: String, exerciseId: String, choiceId: String, elapsedMs: Int?
    ) async throws -> AttemptOutcome {
        try await rpcValue(
            "record_attempt",
            AttemptParams(
                p_session_id: sessionId,
                p_exercise_id: exerciseId,
                p_choice_id: choiceId,
                p_item_index: 0,
                p_hints_used: 0,
                // Le temps annoncé par le client sert au confort de lecture du
                // parent, jamais à accorder quoi que ce soit. Une valeur absurde
                // est bornée en base.
                p_client_elapsed_ms: elapsedMs,
                p_outcome: "answered",
                /*
                  LA RÈGLE DU SAUT EST EN BASE, ET C'EST TOUT CE QU'ON EN SAIT.

                  Le web reconnaissait OL012 et rappelait `record_attempt` avec
                  `p_outcome = 'skipped'` : une règle de produit écrite en
                  TypeScript, donc à réécrire en Swift et en Kotlin, avec la
                  reconnaissance du code d'erreur — et un enfant qui perd sa
                  série entière le jour où l'un des trois l'oublie (défaut n° 1
                  de la recette du 11 novembre 2026).

                  Ce drapeau porte la règle en base : un appel, une
                  transaction, et un retour qui dit `outcome = 'skipped'`.
                  L'écran n'a plus qu'à lire ce que la base a décidé.
                */
                p_skip_if_unpublished: true))
    }

    private struct EndParams: Encodable, Sendable {
        let p_session_id: String
        /// `end_attempt_session(p_session_id, p_result jsonb)` : un objet vide,
        /// comme le web. Rien n'est calculé par le client pour y entrer.
        let p_result: [String: String]
    }

    public func endSession(id: String) async throws {
        /*
          LA FONCTION NE REND RIEN QUI NOUS SERVE, et il faut quand même la
          décoder : PostgREST répond `null` pour une fonction `void`, que
          `String?` lit sans broncher. Un type non optionnel ferait échouer un
          appel réussi.
        */
        let _: String? = try await rpcValue(
            "end_attempt_session", EndParams(p_session_id: id, p_result: [:]),
            as: String?.self)
    }

    // -------------------------------------------------------------- lecture

    private struct LibraryParams: Encodable, Sendable {
        let p_child_id: String
        let p_lang: String
        let p_resource_type: String?
        let p_subject_code: String?
    }

    public func library(
        childId: String, type: ResourceType?, subjectCode: String?, locale: OverlearnLocale
    ) async throws -> [LibraryEntry] {
        /*
          LES FILTRES PARTENT EN ARGUMENTS, et la base filtre.

          `child_library` accepte un type et une matière, et c'est elle qui
          compose la liste des deux tables. Filtrer après coup, sur l'appareil,
          reviendrait à transporter la bibliothèque entière pour en jeter la
          moitié — et à trier deux fois, une fois bien et une fois autrement.
        */
        let rows: [LibraryRow] = try await rpcValue(
            "child_library",
            LibraryParams(
                p_child_id: childId, p_lang: locale.rawValue,
                p_resource_type: type?.rawValue, p_subject_code: subjectCode))
        // Une entrée qu'on ne sait pas montrer disparaît de la liste ; elle ne
        // fabrique pas une ligne vide (voir `LibraryRow.localised`).
        return rows.compactMap { $0.localised(locale) }
    }

    private struct PagesParams: Encodable, Sendable {
        let p_resource_type: String
        let p_resource_id: String
        let p_lang: String
    }

    public func resourcePages(
        type: ResourceType, resourceId: String, locale: OverlearnLocale
    ) async throws -> [ResourcePage] {
        let rows: [ResourcePageRow] = try await rpcValue(
            "resource_pages",
            PagesParams(
                p_resource_type: type.rawValue, p_resource_id: resourceId,
                p_lang: locale.rawValue))
        return rows.map { $0.localised(locale) }
    }

    public func readingPreferences(childId: String) async throws -> ReadingPreferences {
        let client = try await authorised()
        do {
            /*
              UNE COLONNE, ET RIEN D'AUTRE.

              La sélection ne demande que `reading_preferences` : cet écran n'a
              pas besoin du prénom ni du niveau, et ne doit donc pas les
              rapporter. La RLS vérifie la filiation ; `maybeSingle` rend
              l'absence sans erreur, et le lecteur part alors sur les défauts.
            */
            /*
              UN TABLEAU, PAS UNE LIGNE : sans `single()`, PostgREST répond une
              liste. La décoder comme une ligne optionnelle échouerait sur une
              lecture réussie — et l'enfant lirait avec les réglages d'usine
              sans qu'on sache pourquoi.
            */
            let response: PostgrestResponse<[ReadingPreferencesRow]> =
                try await client
                .from("children")
                .select("reading_preferences")
                .eq("id", value: childId)
                .limit(1)
                .execute()
            return response.value.first?.preferences ?? .fallback
        } catch let failure as OverlearnRequestFailure {
            throw failure
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    private struct ProgressParams: Encodable, Sendable {
        let p_child_id: String
        let p_resource_type: String
        let p_resource_id: String
        let p_page: Int
        let p_lang: String
    }

    public func recordReadingProgress(
        childId: String, type: ResourceType, resourceId: String, page: Int,
        locale: OverlearnLocale
    ) async throws {
        let _: String? = try await rpcValue(
            "record_reading_progress",
            ProgressParams(
                p_child_id: childId, p_resource_type: type.rawValue,
                p_resource_id: resourceId, p_page: max(1, page), p_lang: locale.rawValue),
            as: String?.self)
    }

    private struct PreferencesParams: Encodable, Sendable {
        let p_child_id: String
        let p_size: Double
        let p_line: Double
        let p_letter: Double
        let p_rate: Double
        let p_font: String
    }

    public func saveReadingPreferences(
        childId: String, preferences: ReadingPreferences
    ) async throws {
        /*
          LE THÈME N'EST PAS TRANSMIS, et c'est volontaire : un argument absent
          laisse sa clé où elle est (`set_reading_preferences`), et le thème est
          un réglage de l'appareil sur iOS. L'écrire ici ferait changer
          l'apparence au milieu d'une lecture.
        */
        let _: String? = try await rpcValue(
            "set_reading_preferences",
            PreferencesParams(
                p_child_id: childId, p_size: preferences.size, p_line: preferences.line,
                p_letter: preferences.letter, p_rate: preferences.rate,
                p_font: preferences.font.rawValue),
            as: String?.self)
    }
}
