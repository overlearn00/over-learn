package fr.overlearn.core.admin

import java.nio.ByteBuffer
import java.nio.charset.CharacterCodingException

/**
 * LIRE ET ÉCRIRE UN CSV (lot A4) — port de `apps/web/lib/csv.ts`, règle pour règle.
 *
 * Un fichier qui se lirait autrement ici que sur le site donnerait deux rapports
 * pour les mêmes lignes. Rien n'est jugé : c'est la base qui dit si une ligne est
 * bonne (`validate_content_import`).
 */
public object FichierCsv {
    /** Au-delà, le fichier ne se lit même pas : deux mille lignes en sont loin. */
    public const val POIDS_MAXIMUM: Int = 10 * 1024 * 1024

    private const val MARQUE = '\uFEFF'
    private const val SEPARATEUR = ';'
    private const val DEBUTS_DE_FORMULE = "=+-@\t\r"

    /** Ce que JavaScript appelle un blanc : l'espace insécable en est un. */
    private const val BLANCS =
        "\t\n\u000B\u000C\r \u00A0\u1680\u2000\u2001\u2002\u2003\u2004\u2005\u2006" +
            "\u2007\u2008\u2009\u200A\u2028\u2029\u202F\u205F\u3000\uFEFF"

    /**
     * Le texte du fichier, ou `null` au premier octet qui n'est pas de l'UTF-8.
     *
     * Décodé quand même, chaque accent deviendrait un caractère de remplacement,
     * écrit dans un contenu publié si « mettre à jour » est coché. L'encodage
     * d'origine ne se devine pas : on refuse.
     */
    public fun decoder(octets: ByteArray): String? = try {
        // Un décodeur neuf refuse ce qu'il ne comprend pas, au lieu de remplacer.
        Charsets.UTF_8.newDecoder().decode(ByteBuffer.wrap(octets)).toString()
            .removePrefix(MARQUE.toString())
    } catch (_: CharacterCodingException) {
        null
    }

    /**
     * Les lignes et leurs cellules. Un automate à deux états : une cellule entre
     * guillemets peut contenir le séparateur et des retours à la ligne.
     */
    public fun lire(contenu: String): List<List<String>> {
        val texte = contenu.removePrefix(MARQUE.toString())
        if (texte.estBlanc()) return emptyList()
        val separateur = separateurDe(texte.substringBefore('\n'))

        val lignes = mutableListOf<List<String>>()
        var ligne = mutableListOf<String>()
        val cellule = StringBuilder()
        var entreGuillemets = false

        fun finirLaCellule() {
            ligne.add(sansApostrophe(cellule.toString()))
            cellule.setLength(0)
        }

        var rang = 0
        while (rang < texte.length) {
            val lu = texte[rang]
            when {
                entreGuillemets && lu != '"' -> cellule.append(lu)
                // Deux guillemets de suite : un guillemet littéral.
                entreGuillemets && texte.getOrNull(rang + 1) == '"' -> {
                    cellule.append('"')
                    rang++
                }
                entreGuillemets -> entreGuillemets = false
                lu == '"' -> entreGuillemets = true
                lu == separateur -> finirLaCellule()
                lu == '\n' -> {
                    finirLaCellule()
                    lignes.add(ligne)
                    ligne = mutableListOf()
                }
                lu != '\r' -> cellule.append(lu)
            }
            rang++
        }
        // La dernière ligne n'est pas forcément terminée par un retour.
        if (cellule.isNotEmpty() || ligne.isNotEmpty()) {
            finirLaCellule()
            lignes.add(ligne)
        }
        // Une ligne entièrement vide n'est pas une donnée.
        return lignes.filter { cellules -> cellules.any { !it.estBlanc() } }
    }

    /**
     * Chaque ligne sous les noms de la première. « Subject code » et
     * « subject-code » valent `subject_code` ; une colonne sans nom disparaît, une
     * cellule absente est vide.
     */
    public fun enObjets(lignes: List<List<String>>): List<Map<String, String>> {
        val cles = lignes.firstOrNull().orEmpty().map(::cle)
        return lignes.drop(1).map { ligne ->
            buildMap {
                cles.forEachIndexed { rang, cle ->
                    if (cle.isNotEmpty()) put(cle, ligne.getOrElse(rang) { "" })
                }
            }
        }
    }

    /** Un fichier prêt pour Excel : marque en tête, point-virgule, CRLF. */
    public fun ecrire(lignes: List<List<String>>): String = lignes.joinToString(
        separator = "\r\n",
        prefix = MARQUE.toString(),
        postfix = "\r\n",
    ) { ligne -> ligne.joinToString(SEPARATEUR.toString()) { entreGuillemets(avecApostrophe(it)) } }

    // -------------------------------------------------------------- le détail

    private fun separateurDe(premiere: String): Char {
        val pointsVirgules = premiere.count { it == ';' }
        val virgules = premiere.count { it == ',' }
        val tabulations = premiere.count { it == '\t' }
        return when {
            tabulations > pointsVirgules && tabulations > virgules -> '\t'
            virgules > pointsVirgules -> ','
            else -> SEPARATEUR
        }
    }

    private fun cle(nom: String): String = buildString {
        var precedentRemplace = false
        for (lettre in nom.trim { it in BLANCS }.lowercase()) {
            val remplace = lettre == '-' || lettre in BLANCS
            when {
                !remplace -> append(lettre)
                !precedentRemplace -> append('_')
            }
            precedentRemplace = remplace
        }
    }

    private fun String.estBlanc(): Boolean = all { it in BLANCS }

    private fun commenceUneFormule(valeur: String): Boolean =
        valeur.isNotEmpty() && valeur[0] in DEBUTS_DE_FORMULE

    /** Le tableur exécute une cellule qui commence par `=` : l'apostrophe l'en empêche. */
    private fun avecApostrophe(valeur: String): String =
        if (commenceUneFormule(valeur)) "'$valeur" else valeur

    /** La relecture la retire, sinon chaque aller-retour en ajouterait une. */
    private fun sansApostrophe(valeur: String): String =
        if (valeur.startsWith("'") && commenceUneFormule(valeur.drop(1))) valeur.drop(1) else valeur

    private fun entreGuillemets(valeur: String): String =
        if (valeur.any { it == '"' || it == '\n' || it == '\r' || it == SEPARATEUR }) {
            "\"${valeur.replace("\"", "\"\"")}\""
        } else {
            valeur
        }
}
