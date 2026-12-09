package fr.overlearn.app.ui.theme

import android.content.Context
import androidx.annotation.RawRes
import fr.overlearn.app.R

/**
 * LES TEXTES DE LICENCE DE CE QUI EST EMBARQUÉ DANS L'APK.
 *
 * POURQUOI UN ÉCRAN, ET NON UN LIEN VERS UN SITE : l'OFL l'exige — « each copy
 * contains the above copyright notice and this license ». Une copie, c'est
 * l'APK installé chez une famille. Un lien ne voyage pas avec lui, et une page
 * qui disparaît emporterait la licence. Un fichier Markdown dans le dépôt
 * n'accompagne pas davantage le paquet distribué. Les textes sont donc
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
 * L'ISC DE LUCIDE EST ARRIVÉE AVEC A5, et pas avant : jusque-là Android
 * n'embarquait aucune icône, et annoncer une licence pour des fichiers absents
 * aurait été faux. Les sept icônes de badge (`res/drawable/ic_badge_*.xml`)
 * sont converties depuis le paquet lucide par `scripts/icones-android.mjs`,
 * qui recopie aussi sa licence — c'est sa seule condition : « the above
 * copyright notice and this permission notice appear in all copies ».
 */
public data class LicenceEmbarquee(
    /** Ce qui est couvert, affiché tel quel : « Lexend », « lucide (icônes) ». */
    val famille: String,
    @RawRes val ressource: Int,
)

/**
 * CE QUE L'APK EMBARQUE : quatre polices et un jeu d'icônes.
 *
 * L'ordre est celui de la charte — les deux polices de l'interface, les deux
 * polices de confort de lecture, puis les icônes.
 */
public val LICENCES_EMBARQUEES: List<LicenceEmbarquee> = listOf(
    LicenceEmbarquee("Fraunces", R.raw.licence_fraunces_ofl),
    LicenceEmbarquee("Lexend", R.raw.licence_lexend_ofl),
    LicenceEmbarquee("Atkinson Hyperlegible", R.raw.licence_atkinson_hyperlegible_ofl),
    LicenceEmbarquee("OpenDyslexic", R.raw.licence_opendyslexic_ofl),
    LicenceEmbarquee("lucide", R.raw.licence_lucide_isc),
)

/**
 * Le texte d'une licence, lu depuis les ressources de l'application.
 *
 * UN FICHIER ILLISIBLE REND UNE CHAÎNE VIDE PLUTÔT QUE DE LEVER : un écran de
 * licences qui ferme l'application serait pire que la mention manquante. Mais
 * c'est une faute de construction, pas un cas à tolérer : `LicencesTest`
 * échoue si l'un des fichiers manque ou est vide, et c'est là la vraie
 * barrière.
 */
public fun texteDeLaLicence(contexte: Context, licence: LicenceEmbarquee): String =
    runCatching {
        contexte.resources.openRawResource(licence.ressource).use { flux ->
            flux.readBytes().decodeToString()
        }
    }.getOrDefault("")
