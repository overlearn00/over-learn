package fr.overlearn.core.i18n

/**
 * TRADUCTION DE L'INTERFACE — port de `packages/i18n/src/strings.ts`.
 *
 * Trois niveaux, dans cet ordre : langue demandée → français de la base →
 * fichier de repli français embarqué (généré depuis la base par
 * `pnpm i18n:pull`). Le dernier niveau existe pour le **premier lancement** et
 * le **hors-ligne** : sans lui, une application lancée avant la réponse du
 * réseau afficherait des clés brutes à un enfant.
 *
 * LE REPLI EST PASSÉ EN PARAMÈTRE, et ce n'est pas un détail d'architecture :
 * ce module est du Kotlin pur et ne sait pas lire les ressources d'une
 * application Android. C'est `:app` qui lit `fallback.fr.json` dans ses
 * `assets` et le donne ici. Le module reste donc testable sans appareil, avec
 * un repli écrit dans le test.
 *
 * CE QUE L'APPLICATION N'EMBARQUE PAS, et la tentation sera grande : tout
 * `ui_strings`. Le corpus vivant reste en base, parce qu'Aïda corrige un texte
 * sans déploiement — et une application ne se redéploie pas, elle se
 * re-soumet.
 */
public typealias UiStrings = Map<String, String>

public class Translator(
    /** Textes de la langue demandée, tels que lus dans `ui_strings`. */
    private val strings: UiStrings,
    public val locale: OverlearnLocale,
    /** Textes français issus de la base, employés avant le repli embarqué. */
    private val frenchStrings: UiStrings = emptyMap(),
    /** Le repli français généré, embarqué dans l'application. */
    private val bundledFallback: UiStrings = emptyMap(),
    /** Appelé pour chaque clé introuvable : la page de preuve et les tests le lisent. */
    private val onMissing: ((key: String, locale: OverlearnLocale) -> Unit)? = null,
) {
    private val missingKeys = LinkedHashSet<String>()

    /** Clés demandées et introuvables. */
    public val missing: Set<String> get() = missingKeys

    public operator fun invoke(key: String, vars: MessageVars? = null): String = get(key, vars)

    public fun get(key: String, vars: MessageVars? = null): String {
        val value = strings[key] ?: frenchStrings[key] ?: bundledFallback[key]

        if (value == null) {
            missingKeys.add(key)
            onMissing?.invoke(key, locale)
            // JAMAIS la clé brute à l'écran : une chaîne vide est moins pire
            // qu'un « home.cta.start » affiché à un élève. Le trou se voit dans
            // `missing`, et la barrière des clés le voit en CI.
            return ""
        }

        // LA TYPOGRAPHIE EST POSÉE ICI, au dernier moment, et pour tout le
        // monde : après l'interpolation, pour que « Série : {days} jours » et
        // le prénom inséré passent par la même règle.
        return applyTypography(formatMessage(value, vars, locale), locale)
    }
}

/** Fusionne les lignes de `ui_strings` : le français d'abord, la langue demandée par-dessus. */
public fun mergeStrings(french: UiStrings, requested: UiStrings): UiStrings =
    buildMap {
        putAll(french)
        putAll(requested)
    }
