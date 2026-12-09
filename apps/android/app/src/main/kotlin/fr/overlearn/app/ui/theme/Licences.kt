package fr.overlearn.app.ui.theme

import android.content.Context
import androidx.annotation.RawRes
import fr.overlearn.app.R

/**
 * LES TEXTES DE LICENCE DES POLICES, EMBARQUÉS DANS L'APK.
 *
 * POURQUOI UN ÉCRAN, ET NON UN LIEN VERS UN SITE : l'OFL l'exige — « each copy
 * contains the above copyright notice and this license ». Une copie, c'est
 * l'APK installé chez une famille. Un lien ne voyage pas avec lui, et une page
 * qui disparaît emporterait la licence. Un fichier Markdown dans le dépôt
 * n'accompagne pas davantage le paquet distribué. Les quatre textes sont donc
 * dans `res/raw/`, et cet écran les rend LISIBLES — ce qui est l'autre moitié
 * de la condition. C'est la solution d'iOS, reprise telle quelle
 * (`OverlearnKit/Fonts/Licences.swift`).
 *
 * LE TEXTE N'EST PAS TRADUIT, et ce n'est pas un oubli de la règle n° 1 de
 * `CLAUDE.md` : une licence est un document juridique, et sa version opposable
 * est celle que l'auteur a écrite. La traduire serait en produire une autre.
 * Tout ce qui l'ENTOURE — titre, intro, nom de la police — vient de
 * `ui_strings`.
 *
 * PAS DE LICENCE D'ICÔNES ICI, et c'est vérifié plutôt que supposé : Android
 * n'embarque aucune icône lucide (ni `res/drawable`, ni `Icons.*` de Material
 * dans le code). L'ISC de lucide, qu'iOS embarque, n'aurait rien couvert — et
 * annoncer une licence pour des fichiers absents serait faux. Le jour où une
 * icône arrive, son texte rejoint `res/raw` et la liste ci-dessous.
 */
public data class LicenceDePolice(
    /** Le nom de la famille, affiché tel quel : « Lexend ». */
    val famille: String,
    @RawRes val ressource: Int,
)

/**
 * Les quatre polices embarquées, dans l'ordre de la charte : les deux polices
 * de l'interface d'abord, les deux polices de confort de lecture ensuite.
 */
public val LICENCES_DE_POLICES: List<LicenceDePolice> = listOf(
    LicenceDePolice("Fraunces", R.raw.licence_fraunces_ofl),
    LicenceDePolice("Lexend", R.raw.licence_lexend_ofl),
    LicenceDePolice("Atkinson Hyperlegible", R.raw.licence_atkinson_hyperlegible_ofl),
    LicenceDePolice("OpenDyslexic", R.raw.licence_opendyslexic_ofl),
)

/**
 * Le texte d'une licence, lu depuis les ressources de l'application.
 *
 * UN FICHIER ILLISIBLE REND UNE CHAÎNE VIDE PLUTÔT QUE DE LEVER : un écran de
 * licences qui ferme l'application serait pire que la mention manquante. Mais
 * c'est une faute de construction, pas un cas à tolérer : `LicencesTest`
 * échoue si l'un des quatre fichiers manque ou est vide, et c'est là la vraie
 * barrière.
 */
public fun texteDeLaLicence(contexte: Context, licence: LicenceDePolice): String =
    runCatching {
        contexte.resources.openRawResource(licence.ressource).use { flux ->
            flux.readBytes().decodeToString()
        }
    }.getOrDefault("")
