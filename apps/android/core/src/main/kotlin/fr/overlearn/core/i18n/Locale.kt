package fr.overlearn.core.i18n

/**
 * LANGUES ET SENS D'ÉCRITURE — port de `packages/i18n/src/locale.ts`.
 *
 * L'arabe n'est pas livré, mais il figure ici dès maintenant : c'est ce qui
 * force le code à passer par [directionOf] au lieu de supposer « de gauche à
 * droite », et donc à rester compatible RTL. Même raison que côté web.
 */
public enum class OverlearnLocale(public val code: String) {
    FR("fr"),
    EN("en"),
    ;

    public companion object {
        public val DEFAULT: OverlearnLocale = FR

        /**
         * Lit une langue non fiable (réglage de profil, en-tête, argument de
         * navigation) et retombe sur le français.
         */
        public fun resolve(value: String?): OverlearnLocale =
            entries.firstOrNull { it.code == value } ?: DEFAULT
    }
}

public enum class TextDirection { LTR, RTL }

/**
 * Le sens d'écriture d'une langue, `ar` comprise avant qu'elle soit proposée.
 *
 * Prend une chaîne et non un [OverlearnLocale] : c'est précisément pour les
 * langues qui ne sont pas encore dans l'énumération que cette fonction existe.
 */
public fun directionOf(locale: String): TextDirection =
    if (locale == "ar") TextDirection.RTL else TextDirection.LTR
