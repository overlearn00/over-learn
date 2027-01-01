import Foundation

/**
 TRADUCTION DES ERREURS — port de `apps/web/lib/errors.ts`.

 Règle du projet : JAMAIS un message brut à l'écran. Un message de Postgres ou
 de GoTrue est écrit pour un développeur — en anglais, parfois avec un nom de
 contrainte — et un parent n'a pas à le lire. On traduit donc un CODE en clé
 `ui_strings`, et c'est la base qui porte la phrase.

 Ce fichier est la COPIE FIDÈLE de la table de correspondance du web, y compris
 le fait qu'un code inconnu retombe sur une clé générique et jamais sur le
 message du serveur. Deux tables qui divergeraient donneraient deux messages
 différents pour la même panne, sur deux clients.

 Les codes OL001…OL066 sont les nôtres : ils viennent des fonctions et des
 triggers de la base, et ont chacun leur clé `error.OLxxx`.
 */
public enum OverlearnErrorKeys {
    /// Codes applicatifs levés par la base. Un code inconnu retombe sur
    /// `error.generic`.
    public static let ownCodes: Set<String> = [
        "OL001", "OL002", "OL003", "OL004", "OL005", "OL006", "OL007",
        "OL010", "OL011", "OL012", "OL013", "OL014", "OL015", "OL016", "OL017", "OL018",
        "OL020",
        "OL030", "OL031", "OL032", "OL033", "OL034", "OL035", "OL036", "OL037",
        "OL040",
        "OL050", "OL051", "OL052", "OL053", "OL054", "OL055", "OL056",
        // Formules : la clé du prix Stripe est gelée une fois un prix créé.
        "OL060",
        // Textes d'interface : la syntaxe ICU est vérifiée à l'écriture.
        "OL061", "OL062", "OL063",
        // Questions fréquentes : déplacement impossible.
        "OL064", "OL065", "OL066",
        /*
          LES CINQ CODES QUE CETTE TABLE AVAIT LAISSÉS DEHORS.

          Ils existent en base, avec leur phrase française et anglaise dans
          `ui_strings`, et ils n'étaient pas déclarés ici : un refus arrivait
          donc à l'écran sous « L'opération n'a pas abouti. Réessayez. », qui
          invite à refaire ce qui vient d'échouer.

            - OL067 : le profil enfant n'appartient pas à ce compte
              (`delete_child`) ;
            - OL068 : le mot de confirmation ne correspond pas
              (`delete_account`) — le cas le plus coûteux, puisque la
              suppression de compte est une exigence de l'App Store et que le
              parent n'apprenait pas ce qu'il devait corriger ;
            - OL069 : le niveau demandé n'est pas celui de l'enfant
              (`start_attempt_session`). L'application ne l'ANNONCE pas — donc
              elle ne peut pas le provoquer —, mais la table décrit la base, pas
              ce que l'application ose appeler ;
            - OL070 et OL071 : police ou thème de lecture inconnus
              (`set_reading_preferences`, écran de la phase I4) ;
            - OL073 : un prénom ou un nom affiché trop long (ADR 0096) ;
            - OL074 et OL075 : la clé d'une ligne ne change pas, et le mot qui
              confirme la suppression du compte doit pouvoir se recopier.

          La barrière des clés (`scripts/check-ios-keys.mjs`) lit CE jeu et
          exige `error.<code>` dans le repli : ajouter un code sans sa phrase
          fait échouer la construction. Les phrases sont déjà là.
        */
        "OL067", "OL068", "OL069", "OL070", "OL071", "OL073", "OL074", "OL075",
    ]

    /// Codes GoTrue (authentification) et leur clé de texte.
    public static let authCodes: [String: String] = [
        "invalid_credentials": "auth.error.invalidCredentials",
        "email_not_confirmed": "auth.error.emailNotConfirmed",
        "user_already_exists": "auth.error.emailExists",
        "email_exists": "auth.error.emailExists",
        "weak_password": "auth.error.weakPassword",
        "validation_failed": "auth.error.invalidEmail",
        "email_address_invalid": "auth.error.invalidEmail",
        // Inscription publique fermée côté Supabase. Sans cette ligne, le refus
        // retomberait sur « L'opération n'a pas abouti. Réessayez. » — un
        // message qui invite à refaire ce qui vient d'échouer.
        "signup_disabled": "auth.error.signUpClosed",
        "email_provider_disabled": "auth.error.signUpClosed",
        "over_email_send_rate_limit": "auth.error.rateLimit",
        "over_request_rate_limit": "auth.error.rateLimit",
        "same_password": "auth.error.generic",
        "reauthentication_needed": "error.OL004",
        "session_not_found": "auth.error.invalidCredentials",
    ]

    public static let generic = "error.generic"
    public static let authGeneric = "auth.error.generic"

    /**
     LA PANNE DE RÉSEAU N'EST PAS UN REFUS DU SERVEUR.

     Un appareil en mode avion, un Wi-Fi d'hôtel qui ne répond plus, un train
     qui entre en tunnel : la demande n'est JAMAIS ARRIVÉE. Le serveur n'a rien
     refusé, l'application n'a rien cassé, et l'enfant encore moins. Jusqu'ici
     tout cela tombait sur `error.generic` — « Quelque chose n'a pas
     fonctionné. Réessayez. » —, c'est-à-dire sur un texte qui invite à refaire ce qui vient
     d'échouer sans dire que le problème est ailleurs.

     CETTE CLÉ EXISTE EN BASE DEPUIS LE 2026-12-10 (migration
     `20261210020000_ui_strings_english_parity_and_offline.sql`) : elle n'est
     donc plus une clé attendue, et le traducteur ordinaire la rend. La valeur
     posée est une valeur INITIALE — Aïda la reformule depuis l'administration,
     sans migration et sans déploiement. Le texte du dépôt ne dit plus
     « L'application n'arrive pas à joindre Internet » : la clé est partagée
     avec le site, où cette phrase serait fausse, et elle paraît dans les deux
     modes, où « vous » et « tu » seraient tous deux déplacés.
     */
    public static let offline = "error.offline"

    /// Le bouton qui refait l'appel. Même situation que `offline` : demandée
    /// avec repli tant qu'elle n'est pas en base.
    public static let retry = "common.retry"

    /**
     LES CLÉS ATTENDUES DE LA BASE, ET LE TEXTE QUI TIENT LEUR PLACE.

     Cette table existe parce qu'un écran affiche souvent une clé qu'il n'a pas
     choisie : `StatusMessage` reçoit `errorKey` et ne sait pas laquelle c'est.
     Sans elle, `error.offline` partait au traducteur ordinaire et sortait
     VIDE en Release — exactement ce que la barrière « clés iOS » existe pour
     empêcher, contournée par notre propre déclaration. La première capture du
     lot l'a montrée en toutes lettres à l'écran.

     POURQUOI `site.sample.again` POUR LE BOUTON, et non `common.back` : le
     repli d'un bouton doit dire ce que le bouton FAIT. « Retour » sous un
     bouton qui recharge est un mensonge, et la capture en montrait deux côte à
     côte. `site.sample.again` est le seul texte du corpus qui dit exactement
     « Réessayer ». L'emprunt est assumé et TEMPORAIRE : il disparaît le jour où
     Aïda pose `common.retry`, et la barrière fait alors échouer la déclaration
     pour qu'on n'oublie pas de le retirer.

     Elle est tenue en phase avec `apps/ios/cles-dynamiques.json` par la
     barrière, dans les deux sens : une entrée ici sans déclaration là-bas
     échoue, et l'inverse aussi.
     */
    public static let awaited: [String: String] = [
        "common.retry": "site.sample.again",
    ]

    /// Le repli d'une clé attendue, ou la clé elle-même si elle n'en est pas
    /// une — l'appelant peut alors demander sans rien savoir.
    public static func fallback(for key: String) -> String {
        awaited[key] ?? key
    }

    /**
     CE QUI COMPTE COMME UNE PANNE DE RÉSEAU — mesuré, pas supposé.

     Les clients Supabase de cette trousse passent par `OverlearnHTTP.fetch`,
     c'est-à-dire `URLSession.data(for:)`. Une panne de transport remonte donc
     en `URLError` NON EMBALLÉE : `HTTPClient.send` ne la rattrape pas, et
     `PostgrestBuilder.execute` la relance telle quelle. C'est vérifié dans les
     sources du paquet, pas déduit.

     La liste est VOLONTAIREMENT COURTE. N'y entre que ce qui signifie « la
     demande n'est pas arrivée », parce que se tromper dans ce sens est grave :
     annoncer une panne de réseau alors que le serveur a refusé ferait chercher
     un problème de Wi-Fi à un parent dont l'abonnement a expiré.

     `cancelled` n'y est pas : une tâche annulée est un geste de
     l'application — l'enfant a tourné la page, fermé l'écran — et n'a aucun
     message à produire.
     */
    public static func isOffline(_ error: any Error) -> Bool {
        guard let error = error as? URLError else { return false }
        switch error.code {
        case .notConnectedToInternet,
            .networkConnectionLost,
            .cannotConnectToHost,
            .cannotFindHost,
            .dnsLookupFailed,
            .timedOut,
            .dataNotAllowed,
            .internationalRoamingOff,
            .callIsActive:
            return true
        default:
            return false
        }
    }

    /// La clé d'une erreur PostgREST (lecture ou écriture d'une table).
    public static func database(code: String?) -> String {
        guard let code, !code.isEmpty else { return generic }
        if ownCodes.contains(code) { return "error.\(code)" }
        // 42501 : refus de privilège ou de politique RLS. Côté parent, cela
        // veut dire « cet élément n'est pas à vous », et c'est ce qu'il faut
        // dire.
        if code == "42501" { return "error.forbidden" }
        // PGRST116 : « aucune ligne » là où une seule était demandée. Ce n'est
        // pas un SQLSTATE mais un code de PostgREST, et c'est la réponse d'une
        // écriture qui a demandé à relire sa propre ligne et ne l'a pas
        // retrouvée. Une politique RLS l'a donc cachée, ou la ligne n'existe
        // plus : des deux côtés, « cet élément n'est pas à vous » est la
        // phrase juste, et surtout la seule qui ne mente pas.
        //
        // Le refus par POLITIQUE ne ressemble pas au refus par PRIVILÈGE :
        // 42501 arrive quand le rôle n'a pas le droit sur la table, PGRST116
        // quand il l'a mais que la ligne lui est invisible. Deux chemins, une
        // seule chose à dire au parent.
        if code == "PGRST116" { return "error.forbidden" }
        if code == "23514" || code == "22P02" { return generic }
        // 23001 : restrict_violation. Le seul cas du produit est le garde-fou
        // du dernier administrateur.
        if code == "23001" { return "error.lastAdmin" }
        return generic
    }

    /// La clé d'une erreur d'authentification.
    public static func auth(code: String?) -> String {
        guard let code, !code.isEmpty else { return generic }
        if ownCodes.contains(code) { return "error.\(code)" }
        return authCodes[code] ?? authGeneric
    }

    /**
     La clé d'une erreur levée par un appel `rpc`.

     PostgREST rend le SQLSTATE dans `code` : les exceptions de nos fonctions
     arrivent donc ici avec OL001…OL066 intacts.

     ATTENTION, ET C'EST LE PIÈGE LE PLUS GRAVE DU PORTAGE (ADR 0048) :
     `verify_parent_pin` et `set_parent_pin` rendent `ok` / `wrong` / `locked`
     SANS lever d'exception — une exception annulerait la transaction, donc
     l'échec qu'elles viennent de compter. Un code Swift qui ne regarderait que
     « est-ce que l'appel a réussi ? » ouvrirait l'espace parent sur un mauvais
     code. Ces fonctions se lisent par leur VALEUR DE RETOUR, et non par
     l'absence d'erreur. (Elles arrivent en phase I2 ; la note est ici parce que
     c'est ici qu'on la cherchera.)
     */
    public static func rpc(code: String?) -> String {
        database(code: code)
    }
}
