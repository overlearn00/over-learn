package fr.overlearn.core.i18n

/**
 * TYPOGRAPHIE FRANÇAISE, À L'AFFICHAGE — port de
 * `packages/i18n/src/typography.ts`.
 *
 * Le français met une espace avant `: ; ! ?`, avant un guillemet fermant et
 * avant `%`, et une espace après un guillemet ouvrant. Si cette espace est
 * ordinaire, le rendu peut couper la ligne dessus : on lit alors une ligne qui
 * commence par `» mot` ou par `?`, et un lecteur débutant trébuche exactement
 * là. L'espace correcte est donc une ESPACE FINE INSÉCABLE (U+202F) : même
 * rôle, mais la ligne ne se coupe plus.
 *
 * POURQUOI À L'AFFICHAGE ET NON EN BASE. Le texte stocké reste tel qu'Aïda l'a
 * écrit : elle tape une espace ordinaire au clavier, comme tout le monde, et
 * personne ne doit lui demander de connaître U+202F.
 *
 * UN SEUL ENDROIT. La fonction est appelée par le traducteur, donc par tout ce
 * qui finit à l'écran. Deux implémentations auraient voulu dire deux
 * comportements, et un jour un écran sans fines.
 *
 * CE QU'ELLE NE TOUCHE PAS : les adresses web et électroniques (une fine dans
 * une URL la casse), `12:30` (deux points entre chiffres ne sont pas une
 * ponctuation de phrase), `%` qui ne suit pas un nombre (le `%s` d'un
 * gabarit), et les autres langues.
 */

/** Espace fine insécable. */
public const val NARROW_NBSP: Char = ' '

/** Les espaces qu'on remplace par une fine : ordinaire, insécable, déjà fine. */
private const val SPACES = "   "

/** Adresses web et électroniques : protégées telles quelles. */
private val PROTECTED =
    Regex("""(?:https?://|mailto:|tel:|www\.)\S+|[^\s@]+@[^\s@]+\.[^\s@]+""")

/**
 * Ponctuation qui réclame une fine AVANT elle.
 *
 * `[!?]+` en un seul groupe : « Quoi ?! » prend une fine, pas deux.
 */
private val BEFORE = Regex("""([$SPACES]*)([;»]|[!?]+|%|:)""")

/** Guillemet ouvrant : la fine va APRÈS lui. */
private val AFTER_OPENING = Regex("""(«)([$SPACES]*)""")

private fun isDigit(char: Char?): Boolean = char != null && char in '0'..'9'

private fun charAtOrNull(text: String, index: Int): Char? =
    if (index in text.indices) text[index] else null

/** Applique les fines à un fragment déjà débarrassé des adresses. */
private fun spaceFragment(fragment: String): String {
    val withBefore = BEFORE.replace(fragment) { match ->
        val space = match.groupValues[1]
        val punctuation = match.groupValues[2]
        val offset = match.range.first
        val before = charAtOrNull(fragment, offset - 1)
        val after = charAtOrNull(fragment, offset + match.value.length)

        when {
            // Rien devant quoi poser la fine : la ponctuation ouvre le fragment.
            before == null && space.isEmpty() -> match.value
            // `12:30`, et `::` d'un sélecteur recopié dans un texte.
            punctuation == ":" && isDigit(before) && isDigit(after) -> match.value
            punctuation == ":" && (after == '/' || after == ':') -> match.value
            // `%` est un pourcentage quand il suit un nombre, et seulement là.
            punctuation == "%" && !isDigit(before) -> match.value
            else -> "$NARROW_NBSP$punctuation"
        }
    }

    return AFTER_OPENING.replace(withBefore) { match ->
        "${match.groupValues[1]}$NARROW_NBSP"
    }
}

/**
 * Le texte, avec les espaces fines insécables du français.
 *
 * Idempotente : une fine déjà posée est simplement conservée, donc appliquer la
 * fonction deux fois ne double jamais l'espace.
 */
public fun frenchTypography(text: String): String {
    if (text.isEmpty()) return text

    val result = StringBuilder()
    var cursor = 0

    // Les adresses sont recopiées sans y toucher ; tout le reste passe par la
    // règle. Un remplacement global sur la chaîne entière ne saurait pas faire
    // la différence entre le `:` de « Voir : » et celui de « https:// ».
    for (match in PROTECTED.findAll(text)) {
        result.append(spaceFragment(text.substring(cursor, match.range.first)))
        result.append(match.value)
        cursor = match.range.last + 1
    }

    result.append(spaceFragment(text.substring(cursor)))
    return result.toString()
}

/**
 * Le texte tel qu'il doit s'afficher dans la langue demandée.
 *
 * Seul le français a ces espaces. L'anglais colle sa ponctuation au mot, et
 * l'appliquer là-bas ajouterait un blanc que personne n'écrit.
 */
public fun applyTypography(text: String, locale: OverlearnLocale): String =
    if (locale == OverlearnLocale.DEFAULT) frenchTypography(text) else text
