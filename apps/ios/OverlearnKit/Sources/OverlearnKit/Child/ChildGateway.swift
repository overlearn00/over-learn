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

    // ------------------------------------------- progression et récompenses
    /// Les jours d'affilée, comptés par `child_streak` dans le fuseau de la
    /// famille et sur l'heure applicative. Jamais une soustraction de dates
    /// faite ici.
    func streak(childId: String) async throws -> Int
    /**
     LES BADGES, GAGNÉS ET À GAGNER, DANS L'ORDRE DE L'ÉCRAN.

     Deux lectures (`badges` publiés, `student_badges` de cet enfant) croisées
     ici, exactement comme `listChildBadges` le fait sur le web : les gagnés
     d'abord, les plus récents en tête, puis l'ordre d'Aïda. Ce croisement est
     de l'AFFICHAGE — aucun badge n'est décerné ici, `award_badges` le fait sur
     un déclencheur après chaque tentative.
     */
    func badges(childId: String, locale: OverlearnLocale) async throws -> [ChildBadge]
    /**
     LES BADGES TOMBÉS PENDANT UNE SÉRIE — et seulement ceux-là.

     Le filtre est posé par la REQUÊTE (`awarded_at >= started_at`), jamais par
     l'appareil : trier la liste entière ici reviendrait à décider en Swift ce
     qui est « d'aujourd'hui », et l'heure de l'appareil n'est pas l'heure
     applicative de la famille. C'est la lecture exacte du web
     (`gte('awarded_at', session.started_at)`).
     */
    func badgesEarned(
        childId: String, since: Date, locale: OverlearnLocale
    ) async throws -> [ChildBadge]
    /// Les questions qui ont résisté, choisies par `child_to_review`. L'écran
    /// ne sait même pas quelle est la règle.
    func toReview(childId: String, limit: Int) async throws -> [ReviewItem]

    // ------------------------------------------------------------- l'avatar
    /**
     LA TABLE DES FORMES, ET RIEN D'AUTRE — pour DESSINER l'avatar.

     Clé de pièce → clé de forme, deux colonnes. C'est la lecture de l'accueil,
     et c'est celle du web (`getAvatarState` lit `select('key, shape_key')`) :
     dessiner ne demande pas de savoir ce qui est débloqué, et croiser les
     badges pour un dessin ferait deux lectures de plus sur chaque affichage de
     l'accueil.
     */
    func avatarShapes() async throws -> [String: String]
    /// Le catalogue publié, croisé avec les badges gagnés pour savoir ce qui
    /// est ouvert — la lecture de l'ÉDITEUR, celle qui a besoin du verrou. Le
    /// déblocage affiché ici est de l'affichage : `set_child_avatar` est la
    /// barrière.
    func avatarItems(childId: String, locale: OverlearnLocale) async throws -> [AvatarItem]
    /// Le choix enregistré dans `children.avatar`.
    func avatarChoice(childId: String) async throws -> AvatarChoice
    /// Le message de la bulle, CHOISI PAR LA BASE (`avatar_message_today`).
    func avatarMessage(childId: String) async throws -> AvatarMessage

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
     LES LECTURES COMMENCÉES, celles qu'on propose de reprendre.

     `resume_reading` ne rend que ce qui est commencé et non fini, borné par
     `app_setting_int('resume_reading_count', 3)` — le nombre est un réglage de
     la base, pas une constante de l'application. Elle écarte aussi une
     ressource dépubliée depuis : proposer de reprendre une lecture devenue
     invisible mènerait à une page introuvable.

     Le NIVEAU n'est pas rendu par la fonction, et il est passé par l'appelant :
     c'est celui de l'enfant qui lit, le même que partout ailleurs
     (`children.level_code`). Il ne sert qu'à compter les questions d'un texte,
     et il n'est donc l'objet d'aucune décision ici.
     */
    func resumeReading(
        childId: String, levelCode: String, locale: OverlearnLocale
    ) async throws -> [LibraryEntry]
    /**
     LA FICHE D'UNE RESSOURCE : SES PAGES ET SON ILLUSTRATION, EN UN APPEL.

     Le découpage n'est pas de la mise en page égarée au mauvais endroit : le
     numéro de page est ENREGISTRÉ avec l'avancement, et les trois clients
     doivent découper à l'identique — sinon « page 2 sur 3 » ne désigne pas le
     même passage d'un appareil à l'autre, et l'enfant qui reprend ne retrouve
     pas où il en était.

     L'illustration arrive par la MÊME réponse (lot H). Il n'y a donc pas de
     seconde porte vers les pages : `resource_pages` existe toujours en base,
     `resource_detail` s'en sert, et un client qui redemanderait les pages seules
     se priverait du filtre qui n'ouvre que les images dont la fiche est publiée.

     `nil` quand la ressource n'est pas lisible : dépubliée depuis, d'un autre
     niveau, ou jamais publiée. Ce n'est pas une erreur à afficher comme une
     panne.
     */
    func resourceDetail(
        type: ResourceType, slug: String, locale: OverlearnLocale
    ) async throws -> ResourceDetail?
    /**
     LES OCTETS D'UNE ILLUSTRATION — et pourquoi l'adresse ne sort pas d'ici.

     La base rend un CHEMIN ; l'adresse signée est demandée ici, employée tout
     de suite, et jamais rendue à l'appelant. Une adresse signée vit une heure :
     la laisser remonter dans un état d'écran, c'est accepter qu'elle soit
     gardée plus longtemps qu'elle n'est valable, affichée dans un journal, ou
     écrite dans une sauvegarde d'état. Les octets, eux, ne donnent accès à rien.

     Rien n'est écrit sur le disque : `OverlearnHTTP.session` est éphémère et
     sans cache d'URL, ce qui vaut pour cette image comme pour le reste.
     */
    func illustrationBytes(path: String) async throws -> Data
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

    /// Enregistre l'avatar. AUCUN CONTRÔLE DE DÉBLOCAGE ICI :
    /// `set_child_avatar` refuse une pièce non gagnée, inconnue ou rangée dans
    /// la mauvaise catégorie — et un badge qui s'obtient en trichant ne vaut
    /// plus rien.
    func saveAvatar(childId: String, choice: AvatarChoice) async throws

    /// Ouvre une série. Le NIVEAU vient de l'enfant, en base : on ne l'annonce
    /// pas (OL069 refuserait un désaccord). `textId` rattache la série au texte
    /// qu'on vient de lire : c'est ce qui fait de « Passer aux questions » la
    /// suite d'une lecture et non une série de plus.
    func startSession(
        childId: String, kind: AttemptSessionKind, subjectCode: String?, textId: String?
    ) async throws -> String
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
    /// Le stockage n'a pas de client dédié dans cette trousse : deux requêtes
    /// suffisent (signer, puis lire), et elles ont besoin de l'adresse du projet
    /// et de la clé publiable — d'où ces deux champs, que PostgREST portait
    /// déjà pour son compte.
    private let storageURL: URL
    private let publishableKey: String

    public init(config: OverlearnConfig, tokens: any AuthGateway) {
        self.client = PostgrestClient(
            url: config.supabaseURL.appendingPathComponent("rest/v1"),
            headers: ["apikey": config.publishableKey],
            logger: nil,
            fetch: OverlearnHTTP.fetch,
            /*
              PAS DE NOUVELLE TENTATIVE DANS NOTRE DOS (lot I9).

              Par défaut, ce client REFAIT seul les lectures GET qui échouent
              sur le réseau : trois fois, avec une attente de 1, 2 puis 4
              secondes. Combiné à notre délai de 10 secondes par demande
              (`OverlearnHTTP.session`), un appareil hors ligne mettait donc
              jusqu'à ~47 secondes avant de montrer quoi que ce soit — un
              tourniquet sans explication, exactement ce que ce lot corrige.

              Pire, c'était INCOHÉRENT : un appel `rpc` est un POST, que ce
              client ne réessaie jamais. Le même réseau coupé rendait la main en
              10 secondes sur un écran et en 47 sur un autre.

              La panne est donc dite tout de suite, et refaire devient un
              GESTE : un bouton, une tentative, et l'enfant décide. Ce qu'on
              perd est la reprise silencieuse d'un 503 passager ; un appui la
              remplace.
            */
            retryEnabled: false
        )
        self.tokens = tokens
        self.storageURL = config.supabaseURL.appendingPathComponent("storage/v1")
        self.publishableKey = config.publishableKey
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
            // série : `created_at`, puis `code`, puis `id` — le MÊME départage
            // que `practice_session_view` depuis la migration `20261209150000`.
            //
            // Les trois niveaux comptent : un import écrit tout un lot dans le
            // même instant, donc `created_at` seul ne décide de rien, et
            // Postgres rendait alors l'ordre physique des lignes — stable par
            // accident. `code` est la clé éditoriale d'Aïda. Trié autrement, cet
            // écran compterait les questions d'une série dans un ordre que la
            // série elle-même ne suit pas.
            let response: PostgrestResponse<[ExerciseRow]> =
                try await query.order("created_at").order("code").order("id").execute()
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

    // ------------------------------------------- progression et récompenses

    public func streak(childId: String) async throws -> Int {
        try await rpcValue("child_streak", ChildParam(p_child_id: childId))
    }

    /**
     LES BADGES : DEUX LECTURES, UN CROISEMENT, AUCUNE RÈGLE.

     `badges` ne rend que les publiés (RLS), `student_badges` que ceux de cet
     enfant (RLS). Le croisement et l'ordre sont de l'affichage, et ils sont
     écrits ICI plutôt que dans chaque écran : l'accueil et la galerie doivent
     ranger le même badge à la même place, sinon « Premier pas » est en tête
     d'un côté et en queue de l'autre.

     L'ORDRE, mot pour mot celui de `listChildBadges` : les gagnés d'abord, les
     plus récemment gagnés en tête, puis l'ordre d'Aïda (`sort_order`, qui est
     celui de la lecture) pour ceux qui restent à gagner. C'est la correction de
     la revue de la phase D — la carte annonçait « À gagner » pour un badge qui
     venait d'être gagné.

     Ce tri est la SEULE chose que ce fichier ajoute, et c'est une candidate
     déclarée pour la base : une vue `child_badges` rendrait la liste déjà
     rangée aux trois clients (`docs/ios/logique-a-deplacer.md`).
     */
    public func badgesEarned(
        childId: String, since: Date, locale: OverlearnLocale
    ) async throws -> [ChildBadge] {
        let client = try await authorised()
        do {
            let horodatage = ISO8601DateFormatter()
            horodatage.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let réponse: PostgrestResponse<[EarnedWithBadgeRow]> =
                try await client
                .from("student_badges")
                .select("badge_code,awarded_at,badges(label,icon_name)")
                .eq("child_id", value: childId)
                .gte("awarded_at", value: horodatage.string(from: since))
                .order("awarded_at")
                .execute()
            return réponse.value.map { $0.badge(locale) }
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func badges(childId: String, locale: OverlearnLocale) async throws -> [ChildBadge] {
        let client = try await authorised()
        do {
            async let publies: PostgrestResponse<[BadgeRow]> =
                client
                .from("badges")
                .select("code,label,description,icon_name")
                .order("sort_order")
                .execute()
            async let gagnes: PostgrestResponse<[EarnedBadgeRow]> =
                client
                .from("student_badges")
                .select("badge_code,awarded_at")
                .eq("child_id", value: childId)
                .execute()

            let (lignes, obtenus) = try await (publies.value, gagnes.value)
            let dates = Dictionary(
                obtenus.map { ($0.badgeCode, $0.awardedAt) }, uniquingKeysWith: { gauche, _ in
                    gauche
                })

            let tous = lignes.enumerated().map { rang, ligne in
                (
                    rang: rang,
                    badge: ChildBadge(
                        code: ligne.code,
                        label: localised(ligne.label, locale, fallback: ligne.code),
                        description: localised(ligne.description, locale),
                        iconName: ligne.iconName,
                        isEarned: dates.keys.contains(ligne.code),
                        awardedAt: dates[ligne.code] ?? nil)
                )
            }

            return
                tous
                .sorted { gauche, droite in
                    if gauche.badge.isEarned != droite.badge.isEarned {
                        return gauche.badge.isEarned
                    }
                    if gauche.badge.isEarned, droite.badge.isEarned {
                        // Deux badges gagnés : le plus récent d'abord. Une date
                        // absente — la ligne existe mais `awarded_at` est nul —
                        // passe derrière, sans faire disparaître le badge.
                        switch (gauche.badge.awardedAt, droite.badge.awardedAt) {
                        case let (g?, d?) where g != d: return g > d
                        case (nil, _?): return false
                        case (_?, nil): return true
                        default: return gauche.rang < droite.rang
                        }
                    }
                    return gauche.rang < droite.rang
                }
                .map(\.badge)
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    private struct ReviewParams: Encodable, Sendable {
        let p_child_id: String
        let p_limit: Int
    }

    public func toReview(childId: String, limit: Int) async throws -> [ReviewItem] {
        // LA BORNE EST RAMENÉE PAR LA BASE (1 à 50) : l'envoyer telle quelle est
        // volontaire, pour que le client n'ait pas une seconde borne à tenir.
        let lignes: [ReviewRow] = try await rpcValue(
            "child_to_review", ReviewParams(p_child_id: childId, p_limit: limit))
        return lignes.compactMap { $0.item() }
    }

    // ------------------------------------------------------------- l'avatar

    /**
     LE CATALOGUE, CROISÉ AVEC LES BADGES GAGNÉS.

     Les pièces verrouillées sont RENDUES, avec le badge qui les ouvre : les
     cacher ferait disparaître l'objectif, et un enfant ne travaille pas pour
     quelque chose qu'il ignore (ADR 0051).

     `isUnlocked` calculé ici ne protège rien, et ne prétend pas le faire :
     `set_child_avatar` refuse la pièce, et le réglage `avatar_unlock_mode`
     — qui peut tout ouvrir — vit en base. Ce drapeau sert à griser un bouton.
     */
    /// Les deux colonnes qui suffisent à dessiner. La RLS ne rend que les
    /// pièces publiées, ici comme pour le catalogue de l'éditeur.
    private struct AvatarShapeRow: Decodable, Sendable {
        let key: String
        let shapeKey: String

        enum CodingKeys: String, CodingKey {
            case key
            case shapeKey = "shape_key"
        }
    }

    public func avatarShapes() async throws -> [String: String] {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<[AvatarShapeRow]> =
                try await client
                .from("avatar_items")
                .select("key,shape_key")
                .execute()
            return Dictionary(
                response.value.map { ($0.key, $0.shapeKey) }, uniquingKeysWith: { g, _ in g })
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func avatarItems(childId: String, locale: OverlearnLocale) async throws
        -> [AvatarItem]
    {
        let client = try await authorised()
        async let catalogue: [AvatarItemRow] = {
            do {
                let response: PostgrestResponse<[AvatarItemRow]> =
                    try await client
                    .from("avatar_items")
                    .select("key,category,label,shape_key,unlock_badge_code")
                    .order("sort_order")
                    .execute()
                return response.value
            } catch {
                throw OverlearnRequestFailure(postgrest: error)
            }
        }()
        async let gagnes = badges(childId: childId, locale: locale)

        let (lignes, badges) = try await (catalogue, gagnes)
        let ouverts = Set(badges.filter(\.isEarned).map(\.code))
        let noms = Dictionary(badges.map { ($0.code, $0.label) }, uniquingKeysWith: { g, _ in g })

        return lignes.compactMap { ligne in
            // Une catégorie inconnue de cette version est IGNORÉE, pas affichée
            // dans un sixième onglet vide : la contrainte de la base ferme la
            // liste, et un jour où elle s'ouvrirait, l'app d'avant ne doit pas
            // montrer une catégorie qu'elle ne sait pas présenter.
            guard let category = AvatarCategory(rawValue: ligne.category) else { return nil }
            let verrou = ligne.unlockBadgeCode
            let ouvert = verrou == nil || ouverts.contains(verrou!)
            return AvatarItem(
                itemKey: ligne.key,
                category: category,
                label: localised(ligne.label, locale, fallback: ligne.key),
                shapeKey: ligne.shapeKey,
                unlockBadgeCode: verrou,
                isUnlocked: ouvert,
                unlockBadgeLabel: verrou.flatMap { noms[$0] } ?? "")
        }
    }

    /// La ligne `children.avatar`, seule colonne lue : la RLS vérifie la
    /// filiation, et le reste du profil n'a rien à faire ici.
    private struct AvatarRow: Decodable, Sendable {
        let avatar: AvatarChoice?
    }

    public func avatarChoice(childId: String) async throws -> AvatarChoice {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<[AvatarRow]> =
                try await client
                .from("children")
                .select("avatar")
                .eq("id", value: childId)
                .limit(1)
                .execute()
            return response.value.first?.avatar ?? AvatarChoice()
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func avatarMessage(childId: String) async throws -> AvatarMessage {
        try await rpcValue("avatar_message_today", ChildParam(p_child_id: childId))
    }

    // ------------------------------------------------------------ écritures

    private struct AvatarParams: Encodable, Sendable {
        let p_child_id: String
        let p_avatar: AvatarChoice
    }

    public func saveAvatar(childId: String, choice: AvatarChoice) async throws {
        // `set_child_avatar` est `void` : PostgREST répond `null`, que `String?`
        // lit sans broncher. Même raison que `endSession`.
        let _: String? = try await rpcValue(
            "set_child_avatar", AvatarParams(p_child_id: childId, p_avatar: choice),
            as: String?.self)
    }

    private struct StartParams: Encodable, Sendable {
        let p_child_id: String
        let p_kind: String
        let p_subject_code: String?
        let p_text_id: String?
    }

    public func startSession(
        childId: String, kind: AttemptSessionKind, subjectCode: String?, textId: String?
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
                p_subject_code: (subjectCode?.isEmpty == false) ? subjectCode : nil,
                // LE TEXTE EST ANNONCÉ, LUI, et ce n'est pas une contradiction
                // avec le niveau : le niveau, la base le SAIT (il est sur le
                // profil), tandis que le texte qu'on vient de lire, elle ne
                // peut pas le devenir. La série rattachée à un texte est ce qui
                // fait que l'enfant retrouve le texte sous les yeux pendant les
                // questions de compréhension.
                p_text_id: (textId?.isEmpty == false) ? textId : nil))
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

    private struct ResumeParams: Encodable, Sendable {
        let p_child_id: String
    }

    public func resumeReading(
        childId: String, levelCode: String, locale: OverlearnLocale
    ) async throws -> [LibraryEntry] {
        let rows: [ResumeRow] = try await rpcValue(
            "resume_reading", ResumeParams(p_child_id: childId))
        return rows.compactMap { $0.localised(locale, levelCode: levelCode) }
    }

    private struct DetailParams: Encodable, Sendable {
        let p_resource_type: String
        let p_slug: String
        let p_lang: String
    }

    public func resourceDetail(
        type: ResourceType, slug: String, locale: OverlearnLocale
    ) async throws -> ResourceDetail? {
        /*
          L'ADRESSE DE LA RESSOURCE, PAS SON IDENTIFIANT.

          `resource_detail` prend le `slug`, comme le web : c'est ce que porte
          une entrée de bibliothèque, et c'est ce qu'un lien de « relire le
          texte » désigne. La fonction refait elle-même la fenêtre de
          publication, donc un slug gardé par l'appareil depuis hier ne rend
          rien si Aïda a dépublié entre-temps.
        */
        let row: ResourceDetailRow? = try await rpcValue(
            "resource_detail",
            DetailParams(
                p_resource_type: type.rawValue, p_slug: slug, p_lang: locale.rawValue),
            as: ResourceDetailRow?.self)
        return row?.localised(locale)
    }

    /// Le seau des images, et la durée de vie d'une adresse signée : les deux
    /// mêmes valeurs que le web (`apps/web/lib/media.ts`). Une heure suffit pour
    /// lire un texte, et c'est trop court pour qu'une adresse circule hors du
    /// produit.
    private static let mediaBucket = "media"
    private static let signedURLSeconds = 3600

    public func illustrationBytes(path: String) async throws -> Data {
        guard let token = await tokens.accessToken() else {
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }

        /*
          SIGNER, PUIS LIRE. Deux requêtes, et la première est celle qui compte.

          La signature est demandée AVEC LE JETON DU PARENT : la politique du
          seau n'ouvre que les fichiers dont la fiche est publiée, et la
          signature ne contourne pas cette politique. Un chemin deviné ne rend
          donc rien, et c'est pour cela que l'adresse peut ensuite être employée
          sans en-tête.
        */
        let encoded =
            path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        var sign = URLRequest(
            url: storageURL
                .appendingPathComponent("object/sign")
                .appendingPathComponent(Self.mediaBucket)
                .appendingPathComponent(encoded))
        sign.httpMethod = "POST"
        sign.setValue(publishableKey, forHTTPHeaderField: "apikey")
        sign.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        sign.setValue("application/json", forHTTPHeaderField: "Content-Type")
        sign.httpBody = try JSONEncoder().encode(
            SignRequest(expiresIn: Self.signedURLSeconds))

        let (signed, signResponse) = try await OverlearnHTTP.session.data(for: sign)
        guard
            let http = signResponse as? HTTPURLResponse, (200..<300).contains(http.statusCode),
            let relative = try? JSONDecoder().decode(SignedURL.self, from: signed).signedURL,
            // L'adresse rendue est relative au stockage (« /object/sign/… ») :
            // la recoller à la main plutôt que d'en deviner la forme.
            let full = URL(string: storageURL.absoluteString + relative)
        else {
            #if DEBUG
                OverlearnLog.refusal(
                    call: "illustrationBytes", reason: "signature refusée par le stockage")
            #endif
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }

        let (bytes, readResponse) = try await OverlearnHTTP.session.data(from: full)
        guard
            let http = readResponse as? HTTPURLResponse, (200..<300).contains(http.statusCode),
            !bytes.isEmpty
        else {
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }
        return bytes
    }

    private struct SignRequest: Encodable, Sendable {
        let expiresIn: Int
    }

    private struct SignedURL: Decodable, Sendable {
        let signedURL: String?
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
