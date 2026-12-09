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
              (`set_reading_preferences`, écran de la phase I4).

          La barrière des clés (`scripts/check-ios-keys.mjs`) lit CE jeu et
          exige `error.<code>` dans le repli : ajouter un code sans sa phrase
          fait échouer la construction. Les cinq phrases sont déjà là.
        */
        "OL067", "OL068", "OL069", "OL070", "OL071",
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
