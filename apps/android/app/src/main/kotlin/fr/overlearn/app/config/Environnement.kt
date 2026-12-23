package fr.overlearn.app.config

import fr.overlearn.app.BuildConfig

/**
 * L'ENVIRONNEMENT, LU UNE FOIS ET VALIDÉ UNE FOIS.
 *
 * L'URL et la clé publiable viennent de `BuildConfig`, qui les tient de
 * `local.properties` ou de l'environnement (voir `app/build.gradle.kts`). Elles
 * ne sont pas des secrets : la clé publiable est déjà dans le navigateur de
 * chaque visiteur du site. Elles ne sont pas pour autant dans le code, parce
 * que la recette et la production n'ont pas la même adresse.
 *
 * CE QUI SE PASSE QUAND ELLES MANQUENT : l'application compile, démarre, et
 * affiche un écran qui dit qu'elle n'est pas configurée. Elle ne plante pas et
 * ne se connecte pas à un serveur inventé. Un `error()` au démarrage rendrait
 * le projet inutilisable pour qui clone le dépôt sans avoir encore rempli
 * `local.properties`.
 */
public data class Environnement(
    val urlSupabase: String,
    val clePubliable: String,
    /** L'adresse du site. Facultative : voir `RetourVersLeSite`. */
    val urlDuSite: String = "",
) {
    public val estConfigure: Boolean
        get() = urlSupabase.isNotBlank() && clePubliable.isNotBlank()

    public companion object {
        public fun depuisLeBuild(): Environnement = Environnement(
            urlSupabase = BuildConfig.SUPABASE_URL.trim(),
            clePubliable = BuildConfig.SUPABASE_PUBLISHABLE_KEY.trim(),
            urlDuSite = BuildConfig.WEB_URL.trim(),
        )
    }
}
