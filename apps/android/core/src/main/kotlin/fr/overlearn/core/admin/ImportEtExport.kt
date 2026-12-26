package fr.overlearn.core.admin

import fr.overlearn.core.parent.TexteTraduit
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * IMPORT ET EXPORT EN MASSE (lot A4) — port de `app/admin/import`,
 * `app/admin/export` et `components/import-panel.tsx`.
 */

/** Les trois contenus qu'un fichier peut porter. */
public enum class GenreDeFichier(
    /** `p_kind`, et la fin du nom des fichiers. */
    public val code: String,
    public val table: String,
    /** Le titre de la carte, et l'onglet du classeur. */
    public val cleDuTitre: String,
) {
    TEXTE("text", "texts", "admin.texts.title"),
    EXERCICE("exercise", "exercises", "admin.exercises.title"),
    LECON("lesson", "lessons", "admin.lessons.title"),
    ;

    public val cleDuModele: String get() = "admin.import.template.$code"
    public val nomDuModele: String get() = "overlearn-modele-$code.csv"

    /** Ce qu'on demande à la base pour l'export, page par page. */
    public val lecture: RequeteDeListe
        get() = when (this) {
            TEXTE -> RequeteDeListe(
                table = table,
                colonnes = listOf(
                    "slug", "subject_code", "level_code", "theme_slug", "title", "body",
                ),
                ordre = "slug",
                croissant = true,
                plafond = PAGE,
            )

            LECON -> RequeteDeListe(
                table = table,
                colonnes = listOf("slug", "subject_code", "level_code", "title", "content"),
                ordre = "slug",
                croissant = true,
                plafond = PAGE,
            )

            // `id` départage les exercices nés au même instant, ceux d'un même import.
            EXERCICE -> RequeteDeListe(
                table = table,
                colonnes = listOf(
                    "id", "code", "type", "subject_code", "level_code", "content", "texts(slug)",
                ),
                ordre = "created_at",
                croissant = true,
                puis = "id",
                plafond = PAGE,
            )
        }

    private companion object {
        /** Loin sous les mille lignes auxquelles l'API coupe une réponse. */
        const val PAGE = 500
    }
}

public enum class FormatDExport(
    public val extension: String,
    public val typeMime: String,
    private val prefixe: String,
) {
    CLASSEUR(
        "xlsx",
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "admin.export.xlsx.",
    ),
    CSV("csv", "text/csv", "admin.export."),
    ;

    public fun cle(genre: GenreDeFichier): String = prefixe + genre.code
    public fun nom(genre: GenreDeFichier): String = "overlearn-export-${genre.code}.$extension"
}

// ------------------------------------------------------------------- export

/** Une ligne de `texts`, `lessons` ou `exercises`, telle que l'export la lit. */
@Serializable
public data class LigneAExporter(
    val id: String = "",
    val slug: String = "",
    val code: String = "",
    val type: String = "",
    @SerialName("subject_code") val matiere: String = "",
    @SerialName("level_code") val niveau: String = "",
    @SerialName("theme_slug") val theme: String? = null,
    val title: TexteTraduit? = null,
    val body: TexteTraduit? = null,
    val content: JsonObject? = null,
    @SerialName("texts") val texteLie: TexteLie? = null,
) {
    @Serializable
    public data class TexteLie(val slug: String)
}

/** Ce que l'export écrira, et ce qu'il laisse. */
public data class LignesDExport(
    val lignes: List<List<Cellule>>,
    /** Les exercices à plus de quatre propositions, qui n'y sont pas. */
    val laisses: Int = 0,
)

public object Export {
    /** Les colonnes `choice_1` à `choice_4` du modèle d'import. */
    private const val PROPOSITIONS = 4
    private const val PREFIXE_DE_COLONNE = "admin.export.column."
    private const val PREFIXE_DE_PROPOSITION = "choice_"

    /**
     * UN EXERCICE À CINQ OU SIX PROPOSITIONS N'ENTRE PAS DANS LE FICHIER.
     *
     * Le modèle a quatre colonnes. Coupé à quatre, l'exercice aurait l'air entier,
     * et le réimport avec « mettre à jour » effacerait les autres propositions,
     * même en ligne. On le laisse donc de côté, et l'écran dit combien AVANT de
     * remettre le fichier.
     *
     * [reponses] : le rang de la bonne proposition, par identifiant d'exercice.
     */
    public fun lignes(
        genre: GenreDeFichier,
        lues: List<LigneAExporter>,
        reponses: Map<String, Int> = emptyMap(),
    ): LignesDExport = when (genre) {
        GenreDeFichier.TEXTE -> LignesDExport(lues.map(::texte))
        GenreDeFichier.LECON -> LignesDExport(lues.flatMap(::lecon))
        GenreDeFichier.EXERCICE -> {
            val (longs, gardes) = lues
                .map { it to ContenuDExercice.lire(it.content, LangueDEdition.FRANCAIS) }
                .partition { (_, contenu) -> (contenu?.choix?.size ?: 0) > PROPOSITIONS }
            LignesDExport(
                gardes.map { (ligne, contenu) -> exercice(ligne, contenu, reponses[ligne.id]) },
                laisses = longs.size,
            )
        }
    }

    private fun texte(ligne: LigneAExporter): List<Cellule> = textes(
        ligne.slug, ligne.matiere, ligne.niveau, ligne.theme.orEmpty(),
        ligne.title.enFrancais(), ligne.body.enFrancais(),
    )

    /** Une ligne par section. Une leçon sans section sort quand même, sur une ligne. */
    private fun lecon(ligne: LigneAExporter): List<List<Cellule>> {
        val contenu = ContenuDeLecon.lire(ligne.content, LangueDEdition.FRANCAIS)
        val sections = contenu?.sections.orEmpty().ifEmpty { listOf(SectionDeLecon()) }
        return sections.map { section ->
            textes(
                ligne.slug, ligne.matiere, ligne.niveau, ligne.title.enFrancais(),
                contenu?.resume.orEmpty(), section.titre, section.corps, section.genre.orEmpty(),
            )
        }
    }

    private fun exercice(
        ligne: LigneAExporter,
        contenu: ContenuDExercice?,
        reponse: Int?,
    ): List<Cellule> {
        val propositions = List(PROPOSITIONS) { contenu?.choix?.getOrNull(it)?.libelle.orEmpty() }
        return textes(
            ligne.code, ligne.type, ligne.matiere, ligne.niveau,
            ligne.texteLie?.slug.orEmpty(), contenu?.consigne.orEmpty(),
        ) + propositions.map(Cellule::Texte) +
            // Une réponse qui manque n'est pas un zéro.
            (reponse?.takeIf { it > 0 }?.let(Cellule::Nombre) ?: Cellule.Texte("")) +
            Cellule.Texte(contenu?.explication.orEmpty())
    }

    /** Le CSV garde les noms techniques des colonnes : c'est lui qui se réimporte. */
    public fun csv(colonnes: List<String>, lignes: List<List<Cellule>>): String =
        FichierCsv.ecrire(
            listOf(colonnes) + lignes.map { ligne ->
                ligne.map { cellule ->
                    when (cellule) {
                        is Cellule.Texte -> cellule.valeur
                        is Cellule.Nombre -> cellule.valeur.toString()
                    }
                }
            },
        )

    /** Le classeur porte des en-têtes lisibles, dans la langue de l'écran. */
    public fun classeur(
        genre: GenreDeFichier,
        colonnes: List<String>,
        lignes: List<List<Cellule>>,
        texte: (cle: String, variables: Map<String, Any>) -> String,
    ): ByteArray = Classeur.ecrire(
        onglet = texte(genre.cleDuTitre, emptyMap()).ifBlank { genre.code },
        lignes = listOf(colonnes.map { Cellule.Texte(enTete(it, texte)) }) + lignes,
    )

    /** `choice_3` → « Proposition 3 ». Sans texte, le nom technique, jamais la clé. */
    private fun enTete(
        colonne: String,
        texte: (cle: String, variables: Map<String, Any>) -> String,
    ): String {
        val numero = colonne.removePrefix(PREFIXE_DE_PROPOSITION).toIntOrNull()
            ?.takeIf { colonne.startsWith(PREFIXE_DE_PROPOSITION) }
        val libelle = if (numero == null) {
            texte(PREFIXE_DE_COLONNE + colonne, emptyMap())
        } else {
            texte("${PREFIXE_DE_COLONNE}choice", mapOf("n" to numero))
        }
        return libelle.ifBlank { colonne }
    }

    private fun textes(vararg valeurs: String): List<Cellule> = valeurs.map(Cellule::Texte)

    private fun TexteTraduit?.enFrancais(): String = LangueDEdition.FRANCAIS.lire(this)
}

// ------------------------------------------------------------------ modèles

/**
 * LES MODÈLES À REMPLIR : les colonnes viennent de la base, les lignes d'exemple
 * sont celles du site (`app/admin/import/modele`). La leçon en a deux : un tableur
 * ne sait pas mettre une liste dans une cellule, et cela doit se voir.
 */
public object ModeleDImport {
    public fun ecrire(genre: GenreDeFichier, colonnes: List<String>): String = FichierCsv.ecrire(
        listOf(colonnes) + exemples(genre).map { ligne ->
            colonnes.indices.map { ligne.getOrElse(it) { "" } }
        },
    )

    private fun exemples(genre: GenreDeFichier): List<List<String>> = when (genre) {
        GenreDeFichier.TEXTE -> listOf(
            listOf(
                "les-abeilles-du-quartier",
                "francais",
                "ce2",
                "nature-et-environnement",
                "Les abeilles du quartier",
                "Au printemps, les abeilles reviennent sur le balcon de Sarah. Elle a posé " +
                    "un pot de lavande, et elles ne s'en lassent pas.",
            ),
        )

        GenreDeFichier.EXERCICE -> listOf(
            listOf(
                // Le code reste vide : qui part de zéro crée, et la base le pose.
                "",
                "reformulation",
                "francais",
                "ce2",
                "",
                "Consigne : « Relève deux indices du printemps. » Quelle reformulation est " +
                    "correcte ?",
                "Je dois trouver deux signes qui montrent que le printemps arrive.",
                "Je dois recopier le premier paragraphe.",
                "Je dois compter les abeilles.",
                "",
                "1",
                "« Relever des indices » veut dire trouver des signes dans le texte, pas " +
                    "recopier ni compter.",
            ),
        )

        GenreDeFichier.LECON -> listOf(
            LECON + listOf(
                "Ce qu'un pourcentage raconte",
                "Un pourcentage compare une partie à un tout ramené à cent. « 20 % des " +
                    "élèves » veut dire : sur cent élèves, vingt.",
                "notion",
            ),
            LECON + listOf(
                "Un exemple chiffré",
                "Un pull coûte 40 euros, soldé à 25 %. La remise vaut 10 euros, donc le pull " +
                    "coûte 30 euros.",
                "exemple",
            ),
        )
    }

    private val LECON = listOf(
        "lire-un-pourcentage",
        "maths",
        "ce2",
        "Lire un pourcentage",
        "À quoi sert un pourcentage, et comment le lire sans se tromper.",
    )
}

// ------------------------------------------------------------------- import

/** La réponse de `validate_content_import`. */
@Serializable
public data class RapportDImport(
    val total: Int,
    val valid: Int,
    val rejected: Int,
    /** Les contenus déjà en ligne qui seraient modifiés tout de suite. */
    @SerialName("published_updates") val enLigne: Int = 0,
    val rows: List<LigneDuRapport> = emptyList(),
) {
    public val refusees: List<LigneDuRapport> get() = rows.filterNot { it.ok }
}

@Serializable
public data class LigneDuRapport(
    val line: Int,
    val ok: Boolean = false,
    val errors: List<String> = emptyList(),
)

/** La réponse de `import_content`. */
@Serializable
public data class ResultatDImport(
    val imported: Int,
    val created: Int = 0,
    val updated: Int = 0,
    val rejected: List<LigneDuRapport> = emptyList(),
)

/** Un appel, et tout ce qu'il emporte. Les deux fonctions prennent les mêmes. */
public data class DemandeDImport(
    val genre: GenreDeFichier,
    val lignes: List<Map<String, String>>,
    val mettreAJour: Boolean,
) {
    public val parametres: JsonObject
        get() = JsonObject(
            mapOf(
                "p_kind" to JsonPrimitive(genre.code),
                "p_rows" to JsonArray(
                    lignes.map { ligne -> JsonObject(ligne.mapValues { JsonPrimitive(it.value) }) },
                ),
                "p_update_existing" to JsonPrimitive(mettreAJour),
            ),
        )
}

/**
 * OÙ EN EST L'IMPORT D'UN GENRE.
 *
 * CE QUI S'IMPORTE EST EXACTEMENT CE QUI A ÉTÉ VÉRIFIÉ : [confirmer] rend la
 * demande de la vérification, pas les lignes et la case du moment. Un rapport ne
 * peut donc pas décrire autre chose que ce qui va s'écrire.
 */
public data class EtatDImport(
    val genre: GenreDeFichier,
    /** Décochée au départ : un vieux fichier réimporté par mégarde n'écrase rien. */
    val mettreAJour: Boolean = false,
    val enCours: Boolean = false,
    val rapport: RapportDImport? = null,
    val resultat: ResultatDImport? = null,
    val cleDErreur: String? = null,
    /** Les lignes du fichier choisi, gardées pour vérifier à nouveau. */
    private val lignes: List<Map<String, String>> = emptyList(),
    private val verifiee: DemandeDImport? = null,
) {
    /** Un fichier est choisi : tout ce qui parlait du précédent s'efface. */
    public fun choisir(): EtatDImport =
        EtatDImport(genre = genre, mettreAJour = mettreAJour, enCours = true)

    /** Le contenu du fichier. Illisible ou vide, il n'y a rien à demander à la base. */
    public fun lire(octets: ByteArray): EtatDImport {
        val texte = FichierCsv.decoder(octets) ?: return echouer("admin.import.badEncoding")
        val lues = FichierCsv.enObjets(FichierCsv.lire(texte))
        return if (lues.isEmpty()) echouer("admin.import.empty") else copy(lignes = lues)
    }

    /**
     * La case change : le rapport décrivait l'autre choix, il disparaît. Le site
     * redemande le fichier ; ici on l'a gardé, et [aVerifier] le renvoie.
     */
    public fun changerLOption(coche: Boolean): EtatDImport =
        if (enCours || coche == mettreAJour) {
            this
        } else {
            copy(
                mettreAJour = coche,
                rapport = null,
                resultat = null,
                cleDErreur = null,
                verifiee = null,
                enCours = lignes.isNotEmpty(),
            )
        }

    /** Ce qui part à la vérification, ou `null` s'il n'y a pas de fichier. */
    public val aVerifier: DemandeDImport?
        get() = if (enCours && lignes.isNotEmpty() && verifiee == null) {
            DemandeDImport(genre, lignes, mettreAJour)
        } else {
            null
        }

    public fun verifier(demande: DemandeDImport, rapport: RapportDImport): EtatDImport =
        copy(enCours = false, rapport = rapport, verifiee = demande)

    public val peutConfirmer: Boolean
        get() = !enCours && verifiee != null && (rapport?.valid ?: 0) > 0

    /** Ce qui part à l'import. `null` au second appui : le premier est en cours. */
    public fun confirmer(): Pair<EtatDImport, DemandeDImport>? =
        verifiee?.takeIf { peutConfirmer }?.let { copy(enCours = true, cleDErreur = null) to it }

    /** Importé : le fichier est oublié, sinon la case le renverrait. */
    public fun reussir(resultat: ResultatDImport): EtatDImport =
        EtatDImport(genre = genre, mettreAJour = mettreAJour, resultat = resultat)

    /** Le refus reste affiché ; le rapport aussi, s'il y en avait un. */
    public fun echouer(cle: String): EtatDImport = copy(enCours = false, cleDErreur = cle)
}
