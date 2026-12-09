package fr.overlearn.core.i18n

/**
 * MESSAGES AVEC PLURIEL — port de `packages/i18n/src/message.ts`, un
 * sous-ensemble du format ICU.
 *
 * La forme est écrite DANS LE TEXTE, comme le fait tout l'outillage de
 * traduction du monde :
 *
 *     {count, plural, one {# question} other {# questions}}
 *
 * et la catégorie vient de [PluralRules], qui connaît la règle de la langue.
 * Aïda corrige un accord depuis l'administration, sans toucher au code.
 *
 * Ce qui est pris en charge, et rien de plus :
 *  - `{nom}` remplacé par sa valeur ;
 *  - `{nom, plural, =0 {…} one {…} other {…}}` — `=N` d'abord (valeur exacte),
 *    puis la catégorie de la langue, puis `other` ; `#` dans la branche
 *    choisie devient le nombre ;
 *  - des `{nom}` à l'intérieur d'une branche.
 *
 * Ce qui ne l'est pas : `select`, `selectordinal`, l'échappement par
 * apostrophe. Personne ne les emploie, et un format à moitié implémenté vaut
 * mieux qu'un format entièrement implémenté que personne ne relit.
 *
 * **Une variable absente laisse le texte tel quel** — `{nom}` comme le bloc
 * `{nom, plural, …}` entier : un trou visible vaut mieux qu'un nombre inventé.
 */
public typealias MessageVars = Map<String, Any>

private val PLURAL_HEAD = Regex("""^\s*(\w+)\s*,\s*plural\s*,([\s\S]*)$""")
private val NAME_ONLY = Regex("""^\w+$""")

/**
 * Le message, ses variables remplacées et ses pluriels résolus pour la langue.
 *
 * Pure : se teste sans base, sans réseau et sans appareil.
 */
public fun formatMessage(
    template: String,
    vars: MessageVars?,
    locale: OverlearnLocale,
): String {
    if (!template.contains('{')) return template

    val out = StringBuilder()
    var i = 0

    while (i < template.length) {
        val open = template.indexOf('{', i)
        if (open < 0) {
            out.append(template, i, template.length)
            break
        }

        out.append(template, i, open)
        val close = matchingBrace(template, open)
        if (close < 0) {
            // Accolade orpheline : on rend le reste tel quel plutôt que de
            // deviner.
            out.append(template, open, template.length)
            break
        }

        val inner = template.substring(open + 1, close)
        val plural = PLURAL_HEAD.find(inner)

        if (plural != null) {
            val name = plural.groupValues[1]
            val raw = own(vars, name)
            // Une variable de pluriel absente laisse le BLOC ENTIER intact :
            // c'est ce qui permet de passer un GABARIT à un écran qui le
            // remplira lui-même.
            val branch =
                if (raw == null) null
                else selectBranch(parseOptions(plural.groupValues[2]), raw, locale)

            if (raw == null || branch == null) {
                out.append(template, open, close + 1)
            } else {
                out.append(
                    formatMessage(
                        branch.replace("#", showCount(raw, locale)),
                        vars,
                        locale,
                    ),
                )
            }
        } else {
            val name = inner.trim()
            val value = if (NAME_ONLY.matches(name)) own(vars, name) else null
            if (value == null) out.append(template, open, close + 1) else out.append(show(value, locale))
        }

        i = close + 1
    }

    return out.toString()
}

/**
 * La valeur d'une variable, ou `null`.
 *
 * Une `Map` Kotlin n'a pas de chaîne de prototypes, donc le piège de
 * JavaScript — `{constructor}` ou `{toString}` résolus en code source — ne peut
 * pas se produire ici. Les vecteurs le vérifient quand même : c'est un défaut
 * corrigé une fois, et le seul moyen qu'il ne revienne pas est qu'un cas
 * l'interdise sur les trois clients.
 */
private fun own(vars: MessageVars?, name: String): Any? =
    if (vars != null && vars.containsKey(name)) vars[name] else null

/**
 * Une valeur affichée.
 *
 * Seuls les nombres passent par le formateur de la langue : une chaîne reste
 * telle que l'écran l'a donnée, parce qu'une version (« cgu-2026-01 ») ou un
 * code n'est pas une quantité.
 */
private fun show(value: Any, locale: OverlearnLocale): String =
    when (value) {
        is Int -> Numbers.format(value.toLong(), locale)
        is Long -> Numbers.format(value, locale)
        is Short, is Byte -> Numbers.format((value as Number).toLong(), locale)
        is Double -> if (value.isFinite()) Numbers.format(value, locale) else value.toString()
        is Float -> if (value.isFinite()) Numbers.format(value.toDouble(), locale) else value.toString()
        else -> value.toString()
    }

/** `#` est TOUJOURS une quantité : il passe par le formateur, même reçu en chaîne. */
private fun showCount(value: Any, locale: OverlearnLocale): String {
    val number = asNumber(value)
    return if (number != null) Numbers.format(number, locale) else value.toString()
}

/** Une valeur lue comme nombre, ou `null` si elle n'en est pas un. */
private fun asNumber(value: Any): Double? =
    when (value) {
        is Number -> value.toDouble().takeIf { it.isFinite() }
        is String -> value.trim().toDoubleOrNull()?.takeIf { it.isFinite() }
        else -> null
    }

/** L'indice de l'accolade fermante qui répond à celle de [start]. */
private fun matchingBrace(text: String, start: Int): Int {
    var depth = 0
    for (i in start until text.length) {
        when (text[i]) {
            '{' -> depth += 1
            '}' -> {
                depth -= 1
                if (depth == 0) return i
            }
        }
    }
    return -1
}

/** `one {…} other {…}` → `{ one: "…", other: "…" }` */
private fun parseOptions(body: String): Map<String, String> {
    val options = LinkedHashMap<String, String>()
    var i = 0

    while (i < body.length) {
        while (i < body.length && body[i].isWhitespace()) i += 1
        if (i >= body.length) break

        val selectorStart = i
        while (i < body.length && body[i] != '{' && !body[i].isWhitespace()) i += 1
        val selector = body.substring(selectorStart, i)

        while (i < body.length && body[i].isWhitespace()) i += 1
        if (i >= body.length || body[i] != '{') break

        val end = matchingBrace(body, i)
        if (end < 0) break
        options[selector] = body.substring(i + 1, end)
        i = end + 1
    }

    return options
}

/**
 * La branche choisie : `=N` exact, puis la catégorie de la langue, puis
 * `other`.
 */
private fun selectBranch(
    options: Map<String, String>,
    raw: Any,
    locale: OverlearnLocale,
): String? {
    val value = asNumber(raw)

    if (value != null) {
        val exact = options["=${Numbers.plain(value)}"]
        if (exact != null) return exact

        val category = PluralRules.selector(PluralRules.select(value, locale))
        val byCategory = options[category]
        if (byCategory != null) return byCategory
    }

    return options["other"]
}
