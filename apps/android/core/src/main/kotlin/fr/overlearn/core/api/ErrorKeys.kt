package fr.overlearn.core.api

/**
 * TRADUCTION DES ERREURS — copie fidèle de `apps/web/lib/errors.ts`.
 *
 * Règle du projet : **jamais un message brut à l'écran.** Un message de
 * Postgres ou de GoTrue est écrit pour un développeur — en anglais, parfois
 * avec un nom de contrainte — et un parent n'a pas à le lire. On traduit donc
 * un CODE en clé `ui_strings`, et c'est la base qui porte la phrase.
 *
 * CE QUI DIFFÈRE DE SWIFT, et c'est l'écart n° 1 de l'ADR 0069 : en Kotlin, le
 * code `OLxxx` **n'est pas une propriété de l'exception**. PostgREST le rend
 * dans le CORPS JSON de la réponse (`{code, message, details, hint}`), et
 * `RestException` porte ce corps, pas un champ `code`. Il faut donc
 * désérialiser le corps AVANT de chercher la clé. Le lire dans le `message`
 * par expression régulière serait un piège : le message, lui, change.
 *
 * Les fonctions ci-dessous prennent donc un code déjà extrait, et restent
 * pures — donc testables sans réseau.
 */
public object ErrorKeys {
    /** Clé générique. Une erreur inconnue retombe TOUJOURS ici. */
    public const val GENERIC: String = "error.generic"
    public const val AUTH_GENERIC: String = "auth.error.generic"

    /**
     * Codes applicatifs levés par la base, chacun avec sa clé `error.OLxxx`.
     *
     * Un code faux à la suppression n'en a PAS : `delete_child` et
     * `delete_account` rendent un statut (`wrong_pin`, `locked`) au lieu de
     * lever, sinon l'annulation de la transaction effacerait le comptage des
     * échecs (ADR 0055). L'écran réemploie `pin.gate.wrong` et `error.OL001`.
     */
    public val OWN_CODES: Set<String> = setOf(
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
        // Suppressions de la famille (ADR 0055).
        "OL067", "OL068",
        // Une série ne s'ouvre pas sur un niveau qui n'est pas celui de l'enfant.
        "OL069",
        // Confort de lecture : police et thème sont des listes FERMÉES, donc une
        // valeur hors liste est refusée et non ramenée (ADR 0059).
        "OL070", "OL071",
        // Un prénom ou un nom affiché trop long (ADR 0096).
        "OL073",
        // La clé d'une ligne est figée ; le mot de suppression doit pouvoir se recopier.
        "OL074", "OL075",
    )

    /** Codes GoTrue (authentification) et leur clé de texte. */
    public val AUTH_CODES: Map<String, String> = mapOf(
        "invalid_credentials" to "auth.error.invalidCredentials",
        "email_not_confirmed" to "auth.error.emailNotConfirmed",
        "user_already_exists" to "auth.error.emailExists",
        "email_exists" to "auth.error.emailExists",
        "weak_password" to "auth.error.weakPassword",
        "validation_failed" to "auth.error.invalidEmail",
        "email_address_invalid" to "auth.error.invalidEmail",
        // Inscription publique fermée côté Supabase. Sans ces deux lignes, le
        // refus retombait sur « L'opération n'a pas abouti. Réessayez. » — un
        // message qui invite à refaire ce qui ne peut pas réussir.
        "signup_disabled" to "auth.error.signUpClosed",
        "email_provider_disabled" to "auth.error.signUpClosed",
        "over_email_send_rate_limit" to "auth.error.rateLimit",
        "over_request_rate_limit" to "auth.error.rateLimit",
        "same_password" to "auth.error.generic",
        "reauthentication_needed" to "error.OL004",
        "session_not_found" to "auth.error.invalidCredentials",
    )

    /** La clé d'une erreur de base de données, d'après son code. */
    public fun dbErrorKey(code: String?): String {
        if (code.isNullOrEmpty()) return GENERIC
        if (code in OWN_CODES) return "error.$code"
        // 42501 : refus de privilège ou de politique RLS. Côté parent, cela
        // veut dire « cet élément n'est pas à vous », et c'est ce qu'il faut
        // dire.
        if (code == "42501") return "error.forbidden"
        // PGRST116 : « aucune ligne » là où une seule était demandée. Ce n'est
        // pas un SQLSTATE mais un code de PostgREST, et c'est la réponse d'une
        // écriture qui a demandé à relire sa propre ligne et ne l'a pas
        // retrouvée. Une politique RLS l'a donc cachée, ou la ligne n'existe
        // plus : des deux côtés, « cet élément n'est pas à vous » est la phrase
        // juste, et surtout la seule qui ne mente pas.
        //
        // Sans cette ligne, le cas tombait dans le repli générique
        // (« Quelque chose n'a pas fonctionné »), ce qui aurait fait passer un
        // refus de la RLS pour une panne — iOS le traduit ainsi depuis son
        // lot D, et c'est le même serveur.
        if (code == "PGRST116") return "error.forbidden"
        if (code == "23514" || code == "22P02") return GENERIC
        // 23001 : restrict_violation. Le seul cas du produit est le garde-fou
        // du dernier administrateur.
        if (code == "23001") return "error.lastAdmin"
        return GENERIC
    }

    /**
     * La clé d'une erreur d'un appel `rpc` : PostgREST rend le SQLSTATE dans
     * `code`, donc les exceptions de nos fonctions arrivent ici avec
     * OL001…OL071 intacts.
     */
    public fun rpcErrorKey(code: String?): String = dbErrorKey(code)

    /** La clé d'une erreur d'authentification, d'après son code GoTrue. */
    public fun authErrorKey(code: String?): String {
        if (code.isNullOrEmpty()) return AUTH_GENERIC
        if (code in OWN_CODES) return "error.$code"
        return AUTH_CODES[code] ?: AUTH_GENERIC
    }
}
