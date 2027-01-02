import Foundation
import PostgREST

/**
 LA FRONTIÈRE DE L'ESPACE PARENT : un appel par geste, et Postgres décide.

 Ce fichier est long en commentaires et court en décisions, et c'est voulu : il
 ne contient AUCUNE règle. Il ne compte pas les enfants (un trigger le fait,
 OL002), ne compte pas les essais de code (`verify_parent_pin` le fait), ne
 compare pas le mot de confirmation (`delete_account` le fait, OL068), ne décide
 d'aucun droit d'accès (`access_state` le fait). Il traduit un refus en CLÉ
 `ui_strings`, et c'est tout ce qu'il ajoute.

 POURQUOI UN PROTOCOLE. Pas « au cas où » : il n'y aura jamais qu'une
 implémentation réelle, juste en dessous. Mais les modèles d'écran se testent
 alors sans réseau (ADR 0049), et la suite XCUITest peut jouer la porte du code
 et la confirmation de suppression sans projet Supabase joignable — ce qui est
 la seule façon de les jouer du tout.
 */

/// Un refus, réduit à sa clé de texte. Le message du serveur — anglais, parfois
/// avec un nom de contrainte — ne doit jamais atteindre un parent.
public struct OverlearnRequestFailure: Error, Sendable, Equatable {
    public let errorKey: String

    /**
     CE QUI A ÉCHOUÉ, ET AVEC QUEL CODE — EN DEBUG SEULEMENT.

     `error.generic` est muet par construction : il dit « quelque chose », pas
     « quoi ». Le 7 décembre, l'application s'est arrêtée sur cet écran contre
     la Recette, et il a fallu déduire la cause par élimination — un
     raisonnement sur un ensemble dont on ne savait pas qu'il était complet.

     Ce champ porte donc le nom de l'appel et le SQLSTATE revenu. Trois règles
     le bornent, et elles ne sont pas négociables :

     - il est **nul en Release**, et rien ne l'affiche ni ne le journalise ;
     - il ne contient **que** le nom de la méthode et un code technique —
       jamais un prénom, un identifiant, une adresse, ni le message du serveur,
       qui pourrait en porter ;
     - il explique un refus, il ne le décide pas : `errorKey` reste la seule
       chose qui gouverne l'écran.
     */
    public let diagnostic: String?

    /**
     LA DEMANDE N'EST JAMAIS ARRIVÉE — et l'écran a le droit de le savoir.

     `errorKey` dit QUOI afficher ; ce drapeau dit s'il est sensé de proposer de
     refaire l'appel. Refaire a un sens quand le réseau est revenu ; cela n'en a
     aucun quand le serveur a dit non, et un bouton « Réessayer » sous un refus
     invite à retaper le même mur.
     */
    public let isOffline: Bool

    public init(errorKey: String, diagnostic: String? = nil, isOffline: Bool = false) {
        self.errorKey = errorKey
        self.diagnostic = diagnostic
        self.isOffline = isOffline
    }

    /// Depuis une erreur de PostgREST : le SQLSTATE devient la clé, et nos
    /// codes OL001…OL068 arrivent intacts.
    ///
    /// `appel` prend sa valeur par défaut **chez l'appelant** — c'est la règle
    /// des arguments par défaut en Swift —, donc `#function` nomme la méthode
    /// de la passerelle qui a échoué, sans toucher aux dix sites d'appel.
    public init(postgrest error: any Error, appel: String = #function) {
        let nature: String
        if let error = error as? PostgrestError {
            self.errorKey = OverlearnErrorKeys.rpc(code: error.code)
            self.isOffline = false
            nature = "SQLSTATE \(error.code ?? "absent")"
        } else if OverlearnErrorKeys.isOffline(error) {
            /*
              LA PANNE DE RÉSEAU, RECONNUE AVANT LE FOURRE-TOUT.

              Elle était confondue avec « échec sans code » et tombait sur
              `error.generic`. L'ordre compte : ce test doit passer AVANT le
              `else` final, sinon il ne sert à rien. Et il passe APRÈS
              `PostgrestError`, parce qu'un refus du serveur reste un refus,
              quelle que soit la qualité du réseau qui l'a apporté.
            */
            self.errorKey = OverlearnErrorKeys.offline
            self.isOffline = true
            nature = "réseau indisponible (\((error as? URLError)?.code.rawValue ?? 0))"
        } else if error is DecodingError {
            // Une réponse qu'on ne sait pas lire est notre faute, pas celle du
            // parent : clé générique, et le détail reste dans le journal du
            // développeur.
            self.errorKey = OverlearnErrorKeys.generic
            self.isOffline = false
            nature = "réponse illisible (décodage)"
        } else {
            // CE QUI RESTE EST VRAIMENT INCONNU. Le libellé ne dit plus « réseau
            // ou transport » : le réseau a sa branche au-dessus, et laisser le
            // mot ici ferait relire un journal pour rien.
            self.errorKey = OverlearnErrorKeys.generic
            self.isOffline = false
            nature = "échec sans code"
        }
        #if DEBUG
            self.diagnostic = "\(appel) → \(nature)"
            // L'ÉCRAN NE SUFFIT PAS. `diagnostic` ne s'affiche que si la vue
            // qui a échoué le montre, et seulement pendant qu'on la regarde.
            // Le journal, lui, se relit après coup — c'est ce qui manquait la
            // nuit du 7 au 8 décembre.
            OverlearnLog.failure(
                call: appel,
                code: (error as? PostgrestError)?.code,
                message: (error as? PostgrestError)?.message
                    ?? String(describing: type(of: error)),
                hint: (error as? PostgrestError)?.hint,
                details: (error as? PostgrestError)?.details)
        #else
            self.diagnostic = nil
        #endif
    }
}

public protocol ParentGateway: Sendable {
    // ------------------------------------------------------------- lectures
    func accountState() async throws -> AccountState
    /// Dit le fuseau de l'appareil ; rend celui que la base garde (ADR 0100).
    func rememberTimezone(_ identifier: String) async throws -> String
    func children() async throws -> [ChildProfile]
    func child(id: String) async throws -> ChildProfile?
    func schoolLevels() async throws -> [SchoolLevel]
    func languages() async throws -> [AppLanguage]
    func legalDocuments(versions: [String]) async throws -> [LegalDocument]
    func pinState() async throws -> PinState
    func accessState() async throws -> AccessState

    // ------------------------------------------- les chiffres d'une carte
    //
    // Trois lectures par enfant, plus une lecture de matières partagée par
    // toutes les cartes. Elles sont séparées parce que la base les rend
    // séparées : la vue de synthèse qui les réunirait est le lot S3, et elle
    // n'est pas fusionnée. Aucune ne porte de règle — elles comptent en base.
    func subjects() async throws -> [Subject]
    func childMetrics(id: String) async throws -> ChildMetrics
    func childStreak(id: String) async throws -> Int
    /// Début de la dernière série de l'enfant, ou `nil` s'il n'a jamais joué.
    func lastActivity(childId: String) async throws -> Date?
    /// Combien de badges sont publiés — le dénominateur, partagé par les cartes.
    func publishedBadgeCount() async throws -> Int
    /// Combien l'enfant en a gagné.
    func earnedBadgeCount(childId: String) async throws -> Int
    /// Les derniers badges gagnés, le plus récent en tête.
    func recentBadges(childId: String, limit: Int, locale: OverlearnLocale) async throws
        -> [ChildBadge]

    // ---------------------------------------------- la progression détaillée
    /// Les questions qui ont résisté, choisies par `child_to_review`.
    func toReview(childId: String, limit: Int) async throws -> [ReviewItem]
    /// Le dernier test de positionnement PASSÉ, choisi par `last_placement` : clos,
    /// avec au moins une réponse. `nil` s'il n'y en a aucun.
    func lastPlacement(childId: String) async throws -> FinishedPlacement?

    // ----------------------------------------------------------- les messages
    func notifications() async throws -> [ParentNotification]
    /// Le parent reçoit-il les messages dans l'application ? Oui par défaut.
    func receivesNotifications() async throws -> Bool
    /// Les heures calmes et le plafond, pour les DIRE : c'est la base qui les
    /// applique (`queue_notification`).
    func notificationRules() async throws -> NotificationRules
    func markNotificationsRead() async throws
    func setReceivesNotifications(_ inApp: Bool) async throws

    // ------------------------------------------------------------- écritures
    func recordConsent(termsVersion: String, privacyVersion: String) async throws
    /// Rend un STATUT : `set_parent_pin` ne lève pas sur un code actuel faux.
    func setPin(newPin: String, currentPin: String?) async throws -> PinOutcome
    /// Rend un STATUT : `verify_parent_pin` ne lève pas sur un code faux.
    func verifyPin(_ pin: String) async throws -> PinOutcome
    /// Lève OL004 si la connexion a plus de cinq minutes ; aucun compteur ne
    /// bouge, donc une exception est ici le bon outil.
    func resetPin(newPin: String) async throws
    func createChild(firstName: String, levelCode: String) async throws -> String
    func updateChild(id: String, firstName: String, levelCode: String) async throws
    /// Rend un STATUT : `delete_child` ne lève pas sur un code faux (ADR 0055).
    func deleteChild(id: String, pin: String) async throws -> PinOutcome
    func updateProfile(displayName: String?, locale: String) async throws
    /// Rend un STATUT : `delete_account` ne lève pas sur un code faux.
    func deleteAccount(parentId: String, confirmation: String, pin: String) async throws
        -> PinOutcome
}

/**
 L'IMPLÉMENTATION RÉELLE : PostgREST, avec le jeton DU PARENT.

 Attention au piège : la passerelle des textes (`SupabaseUIStringsGateway`)
 parle avec la clé publiable, parce que `ui_strings` est lisible sans session.
 Ici, ce serait une faute — avec la clé publiable, `auth.uid()` est nul, la RLS
 ne rend rien, et `account_state()` lèverait « Connexion requise ». Chaque appel
 pose donc le jeton d'accès du parent, relu avant chaque requête.

 POURQUOI RELU À CHAQUE FOIS et non posé une fois à la construction : un jeton
 d'accès expire (une heure chez Supabase), et `supabase-swift` le rafraîchit
 tout seul. Un en-tête figé au lancement déconnecterait le parent au bout d'une
 heure, et le ferait au pire moment — au milieu d'un geste.
 */
public final class SupabaseParentGateway: ParentGateway {
    private let client: PostgrestClient
    private let tokens: any AuthGateway

    public init(config: OverlearnConfig, tokens: any AuthGateway) {
        self.client = PostgrestClient(
            url: config.supabaseURL.appendingPathComponent("rest/v1"),
            headers: ["apikey": config.publishableKey],
            logger: nil,
            fetch: OverlearnHTTP.fetch,
            // Voir ChildGateway : la bibliothèque refait seule les lectures GET
            // trois fois, ce qui portait une panne de réseau à ~47 secondes de
            // silence. La panne est dite tout de suite ; refaire est un geste.
            retryEnabled: false
        )
        self.tokens = tokens
    }

    /// Le client, avec le jeton du parent posé à l'instant.
    private func authorised() async throws -> PostgrestClient {
        guard let token = await tokens.accessToken() else {
            // Pas de session : ce n'est pas une panne, c'est une déconnexion.
            // La clé est celle que la base emploierait (`insufficient_privilege`
            // -> générique), et l'écran racine ramènera à la connexion.
            //
            // CE CHEMIN NE REMPLIT PAS `diagnostic` : l'écran d'échec reste
            // donc muet, et c'est l'un des deux candidats de la panne de la
            // Recette. D'où la trace.
            #if DEBUG
                OverlearnLog.refusal(
                    call: "authorised()", reason: "aucun jeton d'accès (session absente)")
            #endif
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }
        return client.setAuth(token)
    }

    /// Un `jsonb` rendu par une fonction, décodé.
    private func rpcValue<T: Decodable>(
        _ function: String, _ params: [String: String?] = [:], as type: T.Type = T.self
    ) async throws -> T {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<T> =
                params.isEmpty
                ? try await client.rpc(function).execute()
                : try await client.rpc(function, params: params).execute()
            return response.value
        } catch let failure as OverlearnRequestFailure {
            throw failure
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    // ------------------------------------------------------------- lectures

    public func accountState() async throws -> AccountState {
        try await rpcValue("account_state")
    }

    public func rememberTimezone(_ identifier: String) async throws -> String {
        try await rpcValue("remember_device_timezone", ["p_timezone": identifier])
    }

    public func children() async throws -> [ChildProfile] {
        try await rpcValue("children_for_device")
    }

    public func child(id: String) async throws -> ChildProfile? {
        // `child_for_device` rend `null` — et non une erreur — pour un profil
        // d'une autre famille. L'écran en fait un « introuvable », comme le web.
        try await rpcValue("child_for_device", ["p_child_id": id], as: ChildProfile?.self)
    }

    public func schoolLevels() async throws -> [SchoolLevel] {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<[SchoolLevel]> =
                try await client
                .from("school_levels")
                // SANS filtre `is_active` : la RLS rend les niveaux ouverts,
                // plus celui d'un enfant du compte s'il a été fermé
                // (`school_levels_read_own_child`). `LevelChoices` trie.
                .select("code,label,is_active")
                .order("sort_order")
                .execute()
            return response.value
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func languages() async throws -> [AppLanguage] {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<[AppLanguage]> =
                try await client
                .from("languages")
                .select("code,label")
                .eq("is_active", value: true)
                .order("sort_order")
                .execute()
            return response.value
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func legalDocuments(versions: [String]) async throws -> [LegalDocument] {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<[LegalDocument]> =
                try await client
                .from("legal_documents")
                .select("doc_type,version,title")
                .in("version", values: versions)
                .execute()
            return response.value
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func pinState() async throws -> PinState {
        try await rpcValue("parent_pin_state")
    }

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

    public func childMetrics(id: String) async throws -> ChildMetrics {
        try await rpcValue("child_metrics", ["p_child_id": id])
    }

    public func childStreak(id: String) async throws -> Int {
        try await rpcValue("child_streak", ["p_child_id": id])
    }

    /**
     COMPTER EST LE TRAVAIL DU SERVEUR, PAS CELUI DE L'APPLICATION.

     Les deux compteurs de badges lisaient TOUTES les lignes, puis appelaient
     `.count` sur le tableau décodé. Cela marche tant que la table est petite,
     et cesse de marcher SANS RIEN DIRE dès qu'elle grandit : PostgREST borne
     une réponse sans en-tête `Range` à **mille lignes** et rend ces mille
     lignes avec un 200. Le mille-et-unième badge n'aurait pas levé d'erreur —
     il aurait simplement disparu du total, sur un écran qui affiche « x / y ».

     `head: true, count: .exact` demande donc le NOMBRE et non les lignes : le
     corps revient vide, le total arrive dans `Content-Range`, et c'est Postgres
     qui compte — un `count(*)` sous la même RLS que la lecture, donc exactement
     le même périmètre de visibilité qu'avant. Au passage, on ne transporte plus
     des lignes pour les jeter.

     SI L'EN-TÊTE MANQUE, ON NE REND PAS ZÉRO. Zéro est une réponse crédible
     (« aucun badge gagné ») : la rendre ici inventerait un résultat au lieu de
     signaler une réponse qu'on ne sait pas lire. On lève, comme pour un
     décodage raté.
     */
    private func rowCount(_ query: PostgrestBuilder, appel: String) async throws -> Int {
        do {
            let response: PostgrestResponse<Void> = try await query.execute()
            guard let count = response.count else {
                #if DEBUG
                    let detail: String? = "\(appel) → en-tête Content-Range absent"
                #else
                    let detail: String? = nil
                #endif
                throw OverlearnRequestFailure(
                    errorKey: OverlearnErrorKeys.generic, diagnostic: detail)
            }
            return count
        } catch let failure as OverlearnRequestFailure {
            throw failure
        } catch {
            throw OverlearnRequestFailure(postgrest: error, appel: appel)
        }
    }

    public func publishedBadgeCount() async throws -> Int {
        let client = try await authorised()
        return try await rowCount(
            client.from("badges").select("code", head: true, count: .exact),
            appel: #function)
    }

    public func earnedBadgeCount(childId: String) async throws -> Int {
        let client = try await authorised()
        return try await rowCount(
            client
                .from("student_badges")
                .select("badge_code", head: true, count: .exact)
                .eq("child_id", value: childId),
            appel: #function)
    }

    public func recentBadges(childId: String, limit: Int, locale: OverlearnLocale) async throws
        -> [ChildBadge]
    {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<[EarnedWithBadgeRow]> =
                try await client
                .from("student_badges")
                .select("badge_code,awarded_at,badges(label,icon_name)")
                .eq("child_id", value: childId)
                .order("awarded_at", ascending: false)
                .limit(limit)
                .execute()
            return response.value.map { $0.badge(locale) }
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    // ---------------------------------------------- la progression détaillée

    private struct ReviewParams: Encodable, Sendable {
        let p_child_id: String
        let p_limit: Int
    }

    public func toReview(childId: String, limit: Int) async throws -> [ReviewItem] {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<[ReviewRow]> =
                try await client
                .rpc(
                    "child_to_review", params: ReviewParams(p_child_id: childId, p_limit: limit)
                )
                .execute()
            return response.value.compactMap { $0.item() }
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    private struct PlacementParams: Encodable, Sendable {
        let p_child_id: String
    }

    public func lastPlacement(childId: String) async throws -> FinishedPlacement? {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<PlacementRow?> =
                try await client
                .rpc("last_placement", params: PlacementParams(p_child_id: childId))
                .execute()
            return response.value?.placement
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    // ----------------------------------------------------------- les messages

    public func notifications() async throws -> [ParentNotification] {
        let client = try await authorised()
        do {
            // Cinquante au plus, comme le web. La RLS borne au compte.
            let response: PostgrestResponse<[ParentNotification]> =
                try await client
                .from("notifications")
                .select("id,kind,payload,created_at,read_at")
                .order("created_at", ascending: false)
                .limit(50)
                .execute()
            return response.value
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func receivesNotifications() async throws -> Bool {
        guard let parentId = await tokens.currentUserId() else {
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }
        let client = try await authorised()
        do {
            let response: PostgrestResponse<[NotificationPrefsRow]> =
                try await client
                .from("parents")
                .select("notification_prefs")
                .eq("id", value: parentId)
                .limit(1)
                .execute()
            return response.value.first?.prefs?.inApp ?? true
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func notificationRules() async throws -> NotificationRules {
        let client = try await authorised()
        do {
            let response: PostgrestResponse<[AppSettingRow]> =
                try await client
                .from("app_settings")
                .select("key,value")
                .in("key", values: NotificationRules.settingKeys)
                .execute()
            return NotificationRules(settings: response.value)
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func markNotificationsRead() async throws {
        let client = try await authorised()
        do {
            // La réponse n'est pas décodée : la fonction ne touche que
            // `read_at`, et l'écran relit la liste juste après.
            _ = try await client.rpc("mark_notifications_read").execute()
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    private struct NotificationPrefsUpdate: Encodable {
        struct Prefs: Encodable {
            let in_app: Bool
            /// Toujours faux, comme sur le web : aucun courriel n'est envoyé.
            let email: Bool
        }
        let notification_prefs: Prefs
    }

    public func setReceivesNotifications(_ inApp: Bool) async throws {
        guard let parentId = await tokens.currentUserId() else {
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }
        let client = try await authorised()
        do {
            // La ligne écrite est relue, pour la même raison que `updateChild`.
            let _: PostgrestResponse<IdRow> =
                try await client
                .from("parents")
                .update(
                    NotificationPrefsUpdate(
                        notification_prefs: .init(in_app: inApp, email: false)),
                    returning: .representation
                )
                .eq("id", value: parentId)
                .select("id")
                .single()
                .execute()
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func lastActivity(childId: String) async throws -> Date? {
        let client = try await authorised()
        do {
            // Une ligne au plus, la plus récente. La RLS décide de ce qui est
            // lisible : un parent ne voit que les séries de SES enfants, et le
            // détail des réponses reste fermé tant que la visibilité du compte
            // vaut « aggregate ».
            let response: PostgrestResponse<[AttemptSessionStart]> =
                try await client
                .from("attempt_sessions")
                .select("started_at")
                .eq("child_id", value: childId)
                .order("started_at", ascending: false)
                .limit(1)
                .execute()
            return response.value.first?.startedAt
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    // ------------------------------------------------------------- écritures

    public func recordConsent(termsVersion: String, privacyVersion: String) async throws {
        // Les deux versions sont RE-VÉRIFIÉES par la base : si un nouveau texte
        // est publié pendant que l'écran est ouvert, l'enregistrement est refusé
        // (OL005) au lieu de tracer un accord sur un texte que personne n'a lu.
        _ = try await rpcValue(
            "record_consent",
            ["p_terms_version": termsVersion, "p_privacy_version": privacyVersion],
            as: String.self)
    }

    public func setPin(newPin: String, currentPin: String?) async throws -> PinOutcome {
        let status: String = try await rpcValue(
            "set_parent_pin", ["p_new_pin": newPin, "p_current_pin": currentPin])
        return PinOutcome(status: status)
    }

    public func verifyPin(_ pin: String) async throws -> PinOutcome {
        let status: String = try await rpcValue("verify_parent_pin", ["p_pin": pin])
        return PinOutcome(status: status)
    }

    public func resetPin(newPin: String) async throws {
        let status: String = try await rpcValue("reset_parent_pin", ["p_new_pin": newPin])
        // La fonction ne rend que 'ok' ; tout autre retour est une anomalie, et
        // se taire serait dire au parent que son code a changé alors que non.
        guard status == "ok" else {
            #if DEBUG
                OverlearnLog.refusal(
                    call: "resetPin", reason: "reset_parent_pin a rendu « \(status) »")
            #endif
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }
    }

    private struct ChildInsert: Encodable {
        let parent_id: String
        let first_name: String
        let level_code: String
    }

    private struct ChildUpdate: Encodable {
        let first_name: String
        let level_code: String
    }

    private struct IdRow: Decodable { let id: String }

    public func createChild(firstName: String, levelCode: String) async throws -> String {
        guard let parentId = await tokens.currentUserId() else {
            #if DEBUG
                OverlearnLog.refusal(
                    call: #function, reason: "aucun identifiant d'utilisateur dans le jeton")
            #endif
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }
        let client = try await authorised()
        do {
            // `parent_id` est écrit, et la politique `children_owner_insert` le
            // revérifie (`parent_id = auth.uid()`). La LIMITE, elle, est un
            // trigger : l'application ne compte rien (OL002).
            let response: PostgrestResponse<IdRow> =
                try await client
                .from("children")
                .insert(
                    ChildInsert(
                        parent_id: parentId, first_name: firstName, level_code: levelCode),
                    returning: .representation
                )
                .select("id")
                .single()
                .execute()
            return response.value.id
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func updateChild(id: String, firstName: String, levelCode: String) async throws {
        let client = try await authorised()
        do {
            // Aucune clause sur `parent_id` : c'est `children_owner_update` qui
            // la porte, et l'écrire ici laisserait croire que c'est elle qui
            // protège.
            //
            // ON RELIT LA LIGNE ÉCRITE, ET C'EST TOUT L'INTÉRÊT. PostgREST
            // répond **204 No Content** à un UPDATE qui ne touche AUCUNE
            // ligne : pas d'erreur, pas de corps. Sans `select`, l'appel
            // réussissait donc quand la politique avait caché la ligne, et
            // l'application affichait « Profil enregistré. » pour un refus.
            // Une écriture qui ne lit pas son propre verdict est un mensonge
            // en attente.
            //
            // `single()` transforme « zéro ligne » en `PGRST116`, qu'on traduit
            // par « cet élément n'est pas à vous » (`ErrorKeys.database`).
            let _: PostgrestResponse<IdRow> =
                try await client
                .from("children")
                .update(
                    ChildUpdate(first_name: firstName, level_code: levelCode),
                    returning: .representation
                )
                .eq("id", value: id)
                .select("id")
                .single()
                .execute()
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func deleteChild(id: String, pin: String) async throws -> PinOutcome {
        // PAS de `delete from children` : le privilège DELETE a été retiré à
        // `authenticated` (ADR 0055), justement pour qu'il n'existe qu'un
        // chemin, et que ce chemin demande le code parental.
        let status: String = try await rpcValue(
            "delete_child", ["p_child_id": id, "p_pin": pin])
        return PinOutcome(status: status)
    }

    private struct ProfileUpdate: Encodable {
        let display_name: String?
        let locale: String
    }

    public func updateProfile(displayName: String?, locale: String) async throws {
        guard let parentId = await tokens.currentUserId() else {
            #if DEBUG
                OverlearnLog.refusal(
                    call: #function, reason: "aucun identifiant d'utilisateur dans le jeton")
            #endif
            throw OverlearnRequestFailure(errorKey: OverlearnErrorKeys.generic)
        }
        let client = try await authorised()
        do {
            // Les deux SEULES colonnes qu'un parent peut écrire : le privilège
            // UPDATE de `parents` est restreint à celles-là en base.
            //
            // Et on relit la ligne, pour la même raison que `updateChild` :
            // un UPDATE qui ne touche aucune ligne répond 204 sans erreur, et
            // « Enregistré. » s'afficherait sur un refus de `parents_update_self`.
            let _: PostgrestResponse<IdRow> =
                try await client
                .from("parents")
                .update(
                    ProfileUpdate(
                        display_name: (displayName?.isEmpty == false) ? displayName : nil,
                        locale: locale),
                    returning: .representation
                )
                .eq("id", value: parentId)
                .select("id")
                .single()
                .execute()
        } catch {
            throw OverlearnRequestFailure(postgrest: error)
        }
    }

    public func deleteAccount(parentId: String, confirmation: String, pin: String) async throws
        -> PinOutcome
    {
        let status: String = try await rpcValue(
            "delete_account",
            [
                "p_parent_id": parentId,
                "p_confirmation": confirmation,
                "p_pin": pin,
            ])
        return PinOutcome(status: status)
    }
}
