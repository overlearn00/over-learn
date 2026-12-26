package fr.overlearn.core.admin

import fr.overlearn.core.parent.TexteTraduit
import fr.overlearn.core.parent.traduire
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

/**
 * EXERCICES, TEXTES ET LEÇONS, VUS DE L'ÉQUIPE (lot A2) — port des lectures de
 * `apps/web/lib/admin.ts`.
 *
 * Tous les statuts, brouillons compris : c'est la RLS qui les ouvre à l'équipe,
 * pas un filtre écrit ici.
 */

/**
 * UNE LIGNE D'`exercises`, DE `texts` OU DE `lessons`.
 *
 * Un seul type pour les trois : elles partagent le statut, le rangement et la
 * date de mise en ligne, et l'écran qui les liste est le même. Un champ que sa
 * table n'a pas reste `null`.
 *
 * LA BONNE RÉPONSE N'Y EST PAS : la colonne n'est lisible par aucun client, et
 * la demander ferait refuser la ligne entière. Elle passe par
 * `staff_exercise_answer`.
 */
@Serializable
public data class FicheDeContenu(
    val id: String,
    val slug: String? = null,
    /** `exercise_type`, pour un exercice. */
    val type: String? = null,
    @SerialName("subject_code") val matiere: String = "",
    @SerialName("level_code") val niveau: String = "",
    @SerialName("theme_slug") val theme: String? = null,
    @SerialName("text_id") val texteLie: String? = null,
    @SerialName("media_id") val image: String? = null,
    val status: String,
    val title: TexteTraduit? = null,
    /** Le corps d'un texte. */
    val body: TexteTraduit? = null,
    /** Le contenu d'un exercice ou d'une leçon, une entrée par langue. */
    val content: JsonObject? = null,
    @SerialName("updated_at") val modifieLe: String? = null,
    @SerialName("publish_at") val publierLe: String? = null,
) {
    /** Un statut que l'application ne connaît pas n'offre aucune transition. */
    public val statut: StatutDeContenu?
        get() = StatutDeContenu.entries.firstOrNull { it.code == status }

    /**
     * Le titre dans les listes, et ses replis. Un exercice n'a pas de titre : sa
     * consigne en français en tient lieu, comme sur le site.
     */
    public fun titre(langue: String): String =
        ContenuDExercice.lire(content, LangueDEdition.FRANCAIS)?.consigne
            ?.takeIf { title == null && it.isNotEmpty() }
            ?: traduire(title, langue, slug ?: id)

    /** Le nombre de sections en français, pour la colonne des leçons. */
    public val sections: Int
        get() = ContenuDeLecon.lire(content, LangueDEdition.FRANCAIS)?.sections?.size ?: 0

    /** Cette langue n'a encore rien pour ce contenu. */
    public fun estVide(langue: LangueDEdition): Boolean =
        if (content != null) {
            content[langue.code] == null
        } else {
            langue.lire(title).isEmpty() && langue.lire(body).isEmpty()
        }
}

/** Les colonnes nommées de chaque table : jamais `*`, qui serait refusé. */
public object RequetesDeContenu {
    private val EXERCICES = listOf(
        "id", "type", "subject_code", "level_code", "text_id", "status", "schema_version",
        "content", "updated_at", "publish_at",
    )
    private val TEXTES = listOf(
        "id", "slug", "subject_code", "level_code", "theme_slug", "status", "title", "body",
        "media_id", "updated_at", "publish_at",
    )
    private val LECONS = listOf(
        "id", "slug", "subject_code", "level_code", "status", "title", "content", "media_id",
        "updated_at", "publish_at",
    )

    private fun colonnes(entite: EntiteDeContenu): List<String> = when (entite) {
        EntiteDeContenu.EXERCICE -> EXERCICES
        EntiteDeContenu.TEXTE -> TEXTES
        EntiteDeContenu.LECON -> LECONS
        else -> error("${entite.code} n'est pas un contenu du lot A2")
    }

    /** Les deux cents dernières modifiées, filtres compris. */
    public fun liste(
        entite: EntiteDeContenu,
        filtres: FiltresDeContenu = FiltresDeContenu(),
    ): RequeteDeListe = RequeteDeListe(
        table = entite.table,
        colonnes = colonnes(entite),
        filtres = filtres.colonnes,
    )

    public fun fiche(entite: EntiteDeContenu, id: String): RequeteDeListe = RequeteDeListe(
        table = entite.table,
        colonnes = colonnes(entite),
        filtres = mapOf(entite.colonneId to id),
        plafond = 1,
    )

    public fun revisions(entite: EntiteDeContenu, id: String): RequeteDeListe = RequeteDeListe(
        table = "content_revisions",
        colonnes = listOf("id", "revision", "changed_at", "changed_by", "snapshot"),
        filtres = mapOf("entity_type" to entite.code, "entity_id" to id),
        ordre = "revision",
        plafond = PLAFOND_REVISIONS,
    )

    /** `listRevisions`. */
    private const val PLAFOND_REVISIONS = 100
}

// -------------------------------------------------------------- référentiels

/**
 * UNE VALEUR D'UNE LISTE DÉROULANTE : matière, niveau, thème ou image.
 *
 * La clé s'appelle `code`, `slug` ou `id` selon la table ; l'image n'a pas de
 * libellé mais une description.
 */
@Serializable
public data class ReferenceDeContenu(
    val code: String? = null,
    val slug: String? = null,
    val id: String? = null,
    val label: TexteTraduit? = null,
    val alt: TexteTraduit? = null,
    /** Le fichier d'une image, pour l'aperçu. */
    val path: String? = null,
    /** Un niveau fermé se propose encore à l'équipe, et le dit. */
    @SerialName("is_active") val estOuvert: Boolean = true,
) {
    public val valeur: String get() = code ?: slug ?: id.orEmpty()

    public fun libelle(langue: String): String =
        traduire(label ?: alt, langue, path ?: valeur)
}

/** Tout ce que les listes et les formulaires de contenu proposent. */
public data class ReferencesDeContenu(
    val matieres: List<ReferenceDeContenu> = emptyList(),
    val niveaux: List<ReferenceDeContenu> = emptyList(),
    val themes: List<ReferenceDeContenu> = emptyList(),
    val images: List<ReferenceDeContenu> = emptyList(),
    /** Les textes qu'un exercice peut citer. */
    val textes: List<FicheDeContenu> = emptyList(),
)

// ---------------------------------------------------------------- exercices

public data class ChoixDeProposition(val id: String, val libelle: String)

/**
 * LE CONTENU D'UN EXERCICE DANS UNE LANGUE, et son écriture.
 *
 * La base exige que toutes les langues portent LES MÊMES identifiants de
 * proposition (`exercise_choices_consistent`), et que la bonne réponse en soit
 * un. C'est ce qui commande les deux règles d'[ecrire].
 */
public data class ContenuDExercice(
    val consigne: String = "",
    val explication: String = "",
    val choix: List<ChoixDeProposition> = emptyList(),
) {
    public companion object {
        /** Au-delà de quatre, l'enfant lit une liste, pas une question. */
        private const val PROPOSITIONS = 4

        /** Fixes et positionnels : les mêmes dans toutes les langues. Six au plus. */
        public val IDENTIFIANTS: List<String> = listOf("a", "b", "c", "d", "e", "f")

        /**
         * Les champs que montre le français : quatre, ou autant que l'exercice en a
         * déjà. Un champ absent serait une proposition effacée à l'enregistrement.
         */
        public fun emplacements(existantes: Int): Int =
            existantes.coerceIn(PROPOSITIONS, IDENTIFIANTS.size)

        public fun lire(contenu: JsonObject?, langue: LangueDEdition): ContenuDExercice? {
            val corps = contenu?.get(langue.code) as? JsonObject ?: return null
            return ContenuDExercice(
                consigne = corps.texte("prompt"),
                explication = corps.texte("explanation"),
                choix = (corps["choices"] as? JsonArray).orEmpty()
                    .filterIsInstance<JsonObject>()
                    .map { ChoixDeProposition(it.texte("id"), it.texte("label")) },
            )
        }

        /**
         * L'identifiant de la bonne réponse APRÈS le tassement, ou `null` si la
         * position cochée est vide. C'est la position qui compte, pas la lettre :
         * la troisième proposition devient `b` quand la deuxième est vide.
         */
        public fun bonneReponse(libelles: List<String>, position: Int): String? {
            if (libelles.getOrNull(position).isNullOrBlank()) return null
            return IDENTIFIANTS.getOrNull(libelles.take(position).count { it.isNotBlank() })
        }

        /**
         * Réécrit une langue en gardant les autres.
         *
         * EN FRANÇAIS, les propositions vides disparaissent et les suivantes se
         * tassent. Les autres langues SUIVENT : la traduction de l'ancienne
         * proposition `c` devient celle de `b`. Sans cela, elle désignerait une
         * autre phrase, ou la base refuserait l'enregistrement.
         *
         * AILLEURS, on traduit des étiquettes : les identifiants sont ceux du
         * français, et une langue entièrement vidée est retirée.
         */
        public fun ecrire(
            contenu: JsonObject?,
            langue: LangueDEdition,
            consigne: String,
            explication: String,
            libelles: List<String>,
        ): JsonObject {
            val toutes = contenu.orEmpty()
            val anciens = lire(contenu, LangueDEdition.FRANCAIS)?.choix.orEmpty()
            if (!langue.exigee) {
                val traduits = anciens.mapIndexedNotNull { position, reference ->
                    libelles.getOrNull(position)?.trim()?.takeIf { it.isNotEmpty() }
                        ?.let { ChoixDeProposition(reference.id, it) }
                }
                val vide = consigne.isBlank() && explication.isBlank() && traduits.isEmpty()
                val reste = toutes - langue.code
                return JsonObject(
                    if (vide) {
                        reste
                    } else {
                        reste + (langue.code to enJson(consigne, explication, traduits))
                    },
                )
            }

            val gardees = libelles.indices.filter { libelles[it].isNotBlank() }
            val nouveaux = gardees.mapIndexed { rang, position ->
                ChoixDeProposition(IDENTIFIANTS[rang], libelles[position].trim())
            }
            val renommes = gardees.mapIndexedNotNull { rang, position ->
                anciens.getOrNull(position)?.let { it.id to IDENTIFIANTS[rang] }
            }.toMap()
            val autres = (toutes - langue.code).mapValues { (_, corps) -> renommer(corps, renommes) }
            return JsonObject(autres + (langue.code to enJson(consigne, explication, nouveaux)))
        }

        private fun renommer(corps: JsonElement, noms: Map<String, String>): JsonElement {
            val objet = corps as? JsonObject ?: return corps
            val choix = (objet["choices"] as? JsonArray ?: return corps)
                .filterIsInstance<JsonObject>()
                .mapNotNull { un ->
                    noms[un.texte("id")]?.let { JsonObject(un + ("id" to JsonPrimitive(it))) }
                }
            return JsonObject(objet + ("choices" to JsonArray(choix)))
        }

        private fun enJson(
            consigne: String,
            explication: String,
            choix: List<ChoixDeProposition>,
        ): JsonObject = JsonObject(
            mapOf(
                "prompt" to JsonPrimitive(consigne.trim()),
                "explanation" to JsonPrimitive(explication.trim()),
                "choices" to JsonArray(
                    choix.map {
                        JsonObject(
                            mapOf(
                                "id" to JsonPrimitive(it.id),
                                "label" to JsonPrimitive(it.libelle),
                            ),
                        )
                    },
                ),
            ),
        )
    }
}

// ------------------------------------------------------------------- leçons

/** Une section : une page à l'écran de l'élève. */
public data class SectionDeLecon(
    val titre: String = "",
    val corps: String = "",
    /** `notion`, `exemple`, `astuce`, ou `null`. */
    val genre: String? = null,
) {
    /** Le schéma refuse une section sans titre ou sans corps. */
    public val estComplete: Boolean get() = titre.isNotBlank() && corps.isNotBlank()
    public val estEntamee: Boolean get() = titre.isNotBlank() || corps.isNotBlank()
}

public data class ContenuDeLecon(
    val resume: String = "",
    val sections: List<SectionDeLecon> = emptyList(),
) {
    public companion object {
        /** Plafond du schéma : au-delà, la leçon se découpe en plusieurs. */
        public const val MAXIMUM: Int = 20
        private const val MINIMUM_AFFICHE = 6
        private const val AVANCE = 2

        public val GENRES: List<String> = listOf("notion", "exemple", "astuce")

        /**
         * Le nombre d'emplacements montrés : deux après la dernière section
         * entamée, six au minimum. Remplir le suivant en fait apparaître un.
         */
        public fun emplacements(sections: List<SectionDeLecon>): Int =
            (sections.indexOfLast { it.estEntamee } + 1 + AVANCE)
                .coerceIn(MINIMUM_AFFICHE, MAXIMUM)

        public fun lire(contenu: JsonObject?, langue: LangueDEdition): ContenuDeLecon? {
            val corps = contenu?.get(langue.code) as? JsonObject ?: return null
            // Un exercice a lui aussi un `content` : il n'a pas de sections.
            val sections = corps["sections"] as? JsonArray ?: return null
            return ContenuDeLecon(
                resume = corps.texte("summary"),
                sections = sections.map { brute ->
                    val section = brute as? JsonObject ?: JsonObject(emptyMap())
                    SectionDeLecon(
                        titre = section.texte("heading"),
                        corps = section.texte("body"),
                        genre = section.texte("kind").takeIf { it in GENRES },
                    )
                },
            )
        }

        /**
         * Réécrit une langue en gardant les autres. Les emplacements vides sont
         * retirés ; une section à moitié remplie n'arrive pas ici, elle est refusée
         * avant ([RedactionDeContenu]). Sans résumé ou sans section, la langue
         * entière est retirée, pour que le repli serve le français.
         */
        public fun ecrire(
            contenu: JsonObject?,
            langue: LangueDEdition,
            resume: String,
            sections: List<SectionDeLecon>,
        ): JsonObject {
            val reste = contenu.orEmpty() - langue.code
            val completes = sections.filter { it.estComplete }.take(MAXIMUM)
            if (resume.isBlank() || completes.isEmpty()) return JsonObject(reste)
            val corps = JsonObject(
                mapOf(
                    "summary" to JsonPrimitive(resume.trim()),
                    "sections" to JsonArray(
                        completes.map { section ->
                            JsonObject(
                                buildMap {
                                    put("heading", JsonPrimitive(section.titre.trim()))
                                    put("body", JsonPrimitive(section.corps.trim()))
                                    section.genre?.let { put("kind", JsonPrimitive(it)) }
                                },
                            )
                        },
                    ),
                ),
            )
            return JsonObject(reste + (langue.code to corps))
        }
    }
}

// --------------------------------------------------------------- historique

/** Une version enregistrée : la ligne telle qu'elle était AVANT la modification. */
@Serializable
public data class RevisionDeContenu(
    val id: String,
    @SerialName("revision") val numero: Int,
    @SerialName("changed_at") val quand: String? = null,
    @SerialName("changed_by") val auteur: String? = null,
    /** Brut : la forme d'une ligne change avec les migrations. */
    val snapshot: JsonElement? = null,
) {
    /**
     * CE QU'ON VERRA SI ON RESTAURE : le titre, puis le début du corps. Un repère
     * pour reconnaître une version, pas une lecture.
     */
    public fun apercu(langue: String): String {
        val ligne = snapshot as? JsonObject ?: return ""
        val contenu = ligne["content"] as? JsonObject
        val titre = traduire(ligne.traduit("title"), langue, ligne.texte("slug"))
        val corps = ContenuDeLecon.lire(contenu, LangueDEdition.FRANCAIS)?.resume
            ?: ContenuDExercice.lire(contenu, LangueDEdition.FRANCAIS)?.consigne
            ?: traduire(ligne.traduit("body"), langue)
        val phrase = listOf(titre, corps).filter { it.isNotEmpty() }.joinToString(" — ")
        return if (phrase.length > LONGUEUR) phrase.take(LONGUEUR - 1) + "…" else phrase
    }

    private companion object {
        const val LONGUEUR = 160
    }
}

// ------------------------------------------------------------------- outils

private fun JsonObject.texte(cle: String): String =
    (get(cle) as? JsonPrimitive)?.takeIf { it.isString }?.contentOrNull.orEmpty()

private fun JsonObject.traduit(cle: String): TexteTraduit? =
    (get(cle) as? JsonObject)?.let { objet -> objet.keys.associateWith { objet.texte(it) } }
