package fr.overlearn.core.admin

import java.io.ByteArrayOutputStream
import java.util.Calendar
import java.util.GregorianCalendar
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream

/** Une cellule. Le site sait aussi écrire une date ; aucun export n'en contient. */
public sealed interface Cellule {
    public data class Texte(val valeur: String) : Cellule
    public data class Nombre(val valeur: Int) : Cellule
}

/**
 * UN VRAI CLASSEUR `.xlsx` (lot A4) — port de `apps/web/lib/xlsx.ts`.
 *
 * Le format est une archive ZIP de sept fichiers XML, et l'archive vient du JDK :
 * aucune bibliothèque. Une cellule qui commence par `=` reste un TEXTE, parce que
 * son type est écrit dans la cellule : il n'y a pas d'apostrophe à ajouter ici.
 */
public object Classeur {
    private const val LARGEUR_MINIMUM = 10
    private const val LARGEUR_MAXIMUM = 60
    private const val LARGEUR_D_UN_NOMBRE = 6
    private const val LETTRES = 26
    private const val LONGUEUR_D_UN_ONGLET = 31
    private const val ANNEE_DES_ENTREES = 1980
    private const val MIDI = 12

    /** La première ligne est l'en-tête : grasse, figée, avec les filtres. */
    public fun ecrire(onglet: String, lignes: List<List<Cellule>>): ByteArray {
        val chaines = ChainesPartagees()
        // La feuille d'abord : elle numérote les chaînes au passage.
        val feuille = feuille(lignes, chaines)
        return archive(
            listOf(
                "[Content_Types].xml" to TYPES,
                "_rels/.rels" to RELATIONS,
                "xl/workbook.xml" to classeur(onglet),
                "xl/_rels/workbook.xml.rels" to RELATIONS_DU_CLASSEUR,
                "xl/styles.xml" to STYLES,
                "xl/sharedStrings.xml" to chaines.xml(),
                "xl/worksheets/sheet1.xml" to feuille,
            ),
        )
    }

    /** `0` → `A`, `26` → `AA`. */
    public fun nomDeColonne(rang: Int): String {
        var nom = ""
        var reste = rang
        while (reste >= 0) {
            nom = ('A' + reste % LETTRES) + nom
            reste = reste / LETTRES - 1
        }
        return nom
    }

    /** Trente et un caractères, et sans `[ ] : * ? / \` : au-delà, le tableur « répare ». */
    public fun nomDOnglet(nom: String): String =
        nom.map { if (it in "[]:*?/\\") ' ' else it }.joinToString("").trim()
            .take(LONGUEUR_D_UN_ONGLET).trim()
            .ifEmpty { "Export" }

    // ------------------------------------------------------------- la feuille

    private fun feuille(lignes: List<List<Cellule>>, chaines: ChainesPartagees): String {
        val largeurs = largeurs(lignes)
        val etendue = if (lignes.isEmpty()) {
            "A1"
        } else {
            "A1:${nomDeColonne((largeurs.size - 1).coerceAtLeast(0))}${lignes.size}"
        }
        return buildString {
            append(ENTETE)
            append("""<worksheet xmlns="$ESPACE">""")
            append("""<dimension ref="$etendue"/>""")
            append("""<sheetViews><sheetView workbookViewId="0">""")
            append("""<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>""")
            append("""</sheetView></sheetViews><sheetFormatPr defaultRowHeight="15"/>""")
            if (largeurs.isNotEmpty()) {
                append("<cols>")
                largeurs.forEachIndexed { rang, largeur ->
                    val numero = rang + 1
                    append("""<col min="$numero" max="$numero" width="$largeur" customWidth="1"/>""")
                }
                append("</cols>")
            }
            append("<sheetData>")
            lignes.forEachIndexed { rang, ligne ->
                append("""<row r="${rang + 1}">""")
                ligne.forEachIndexed { colonne, cellule ->
                    val style = if (rang == 0) """ s="1"""" else ""
                    append("""<c r="${nomDeColonne(colonne)}${rang + 1}"$style""")
                    when (cellule) {
                        is Cellule.Nombre -> append("><v>${cellule.valeur}</v></c>")
                        is Cellule.Texte ->
                            append(""" t="s"><v>${chaines.numero(cellule.valeur)}</v></c>""")
                    }
                }
                append("</row>")
            }
            append("</sheetData>")
            if (lignes.size > 1) append("""<autoFilter ref="$etendue"/>""")
            append("</worksheet>")
        }
    }

    /** En caractères de la police du tableur, pas en points d'écran. */
    private fun largeurs(lignes: List<List<Cellule>>): List<Int> {
        val largeurs = mutableListOf<Int>()
        for (ligne in lignes) {
            ligne.forEachIndexed { rang, cellule ->
                val longueur = when (cellule) {
                    is Cellule.Texte -> cellule.valeur.length
                    is Cellule.Nombre -> LARGEUR_D_UN_NOMBRE
                }
                if (rang == largeurs.size) largeurs += LARGEUR_MINIMUM
                largeurs[rang] = maxOf(largeurs[rang], minOf(longueur + 2, LARGEUR_MAXIMUM))
            }
        }
        return largeurs
    }

    /** La table des textes : une cellule porte le numéro du sien. */
    private class ChainesPartagees {
        private val numeros = LinkedHashMap<String, Int>()
        private var occurrences = 0

        fun numero(valeur: String): Int {
            occurrences++
            return numeros.getOrPut(valeur) { numeros.size }
        }

        fun xml(): String = buildString {
            append(ENTETE)
            append("""<sst xmlns="$ESPACE" count="$occurrences" uniqueCount="${numeros.size}">""")
            // `preserve` : sans lui, une espace en début ou en fin de texte se perd.
            for (valeur in numeros.keys) {
                append("""<si><t xml:space="preserve">${echapper(valeur)}</t></si>""")
            }
            append("</sst>")
        }
    }

    /** XML interdit les caractères de contrôle, même échappés : on les retire. */
    private fun echapper(valeur: String): String = buildString(valeur.length) {
        for (lettre in valeur) {
            when {
                lettre == '&' -> append("&amp;")
                lettre == '<' -> append("&lt;")
                lettre == '>' -> append("&gt;")
                lettre == '"' -> append("&quot;")
                lettre < ' ' && lettre != '\t' && lettre != '\n' && lettre != '\r' -> Unit
                else -> append(lettre)
            }
        }
    }

    // -------------------------------------------------------------- l'archive

    /**
     * Les entrées portent toutes la même date : deux exports du même contenu
     * donnent deux fichiers identiques, et l'heure de l'appareil n'a rien à y faire.
     */
    private fun archive(parties: List<Pair<String, String>>): ByteArray {
        val date = GregorianCalendar(ANNEE_DES_ENTREES, Calendar.JANUARY, 1, MIDI, 0).timeInMillis
        val sortie = ByteArrayOutputStream()
        ZipOutputStream(sortie).use { zip ->
            for ((chemin, contenu) in parties) {
                zip.putNextEntry(ZipEntry(chemin).apply { time = date })
                zip.write(contenu.toByteArray(Charsets.UTF_8))
                zip.closeEntry()
            }
        }
        return sortie.toByteArray()
    }

    private const val ENTETE = """<?xml version="1.0" encoding="UTF-8" standalone="yes"?>"""
    private const val ESPACE = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
    private const val DOCUMENT = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
    private const val PAQUET = "http://schemas.openxmlformats.org/package/2006"
    private const val GENRE = "application/vnd.openxmlformats-officedocument.spreadsheetml"

    private fun classeur(onglet: String): String =
        """$ENTETE<workbook xmlns="$ESPACE" xmlns:r="$DOCUMENT"><sheets>""" +
            """<sheet name="${echapper(nomDOnglet(onglet))}" sheetId="1" r:id="rId1"/>""" +
            "</sheets></workbook>"

    /** Le minimum qu'un tableur ouvre sans proposer de réparer le fichier. */
    private const val STYLES =
        """$ENTETE<styleSheet xmlns="$ESPACE">""" +
            """<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>""" +
            """<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>""" +
            """<fills count="2"><fill><patternFill patternType="none"/></fill>""" +
            """<fill><patternFill patternType="gray125"/></fill></fills>""" +
            """<borders count="1"><border/></borders>""" +
            """<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>""" +
            """</cellStyleXfs><cellXfs count="2">""" +
            """<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>""" +
            """<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>""" +
            """</cellXfs><cellStyles count="1">""" +
            """<cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>"""

    private const val TYPES =
        """$ENTETE<Types xmlns="$PAQUET/content-types">""" +
            """<Default Extension="rels" """ +
            """ContentType="application/vnd.openxmlformats-package.relationships+xml"/>""" +
            """<Default Extension="xml" ContentType="application/xml"/>""" +
            """<Override PartName="/xl/workbook.xml" ContentType="$GENRE.sheet.main+xml"/>""" +
            """<Override PartName="/xl/worksheets/sheet1.xml" """ +
            """ContentType="$GENRE.worksheet+xml"/>""" +
            """<Override PartName="/xl/styles.xml" ContentType="$GENRE.styles+xml"/>""" +
            """<Override PartName="/xl/sharedStrings.xml" """ +
            """ContentType="$GENRE.sharedStrings+xml"/></Types>"""

    private const val RELATIONS =
        """$ENTETE<Relationships xmlns="$PAQUET/relationships">""" +
            """<Relationship Id="rId1" Type="$DOCUMENT/officeDocument" """ +
            """Target="xl/workbook.xml"/></Relationships>"""

    private const val RELATIONS_DU_CLASSEUR =
        """$ENTETE<Relationships xmlns="$PAQUET/relationships">""" +
            """<Relationship Id="rId1" Type="$DOCUMENT/worksheet" """ +
            """Target="worksheets/sheet1.xml"/>""" +
            """<Relationship Id="rId2" Type="$DOCUMENT/styles" Target="styles.xml"/>""" +
            """<Relationship Id="rId3" Type="$DOCUMENT/sharedStrings" """ +
            """Target="sharedStrings.xml"/></Relationships>"""
}
