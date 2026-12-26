package fr.overlearn.core.i18n

/**
 * UNE ÉNUMÉRATION DE CHOIX, ÉCRITE PAR LA LANGUE — `formatList` du web, en
 * `disjunction`. Android ne sait le faire qu'à partir de l'API 33 ; la table est donc
 * ici, comme pour [Numbers] et [PluralRules], et une langue ajoutée y apporte sa ligne.
 */
public object Lists {
    private data class Liaison(val deux: String, val dernier: String)

    private val LIAISONS: Map<OverlearnLocale, Liaison> = mapOf(
        OverlearnLocale.FR to Liaison(deux = " ou ", dernier = " ou "),
        OverlearnLocale.EN to Liaison(deux = " or ", dernier = ", or "),
    )

    public fun choix(valeurs: List<String>, locale: OverlearnLocale): String {
        val liaison = LIAISONS.getValue(locale)
        return when (valeurs.size) {
            0 -> ""
            1 -> valeurs.single()
            2 -> valeurs.joinToString(liaison.deux)
            else -> valeurs.dropLast(1).joinToString(", ") + liaison.dernier + valeurs.last()
        }
    }
}
