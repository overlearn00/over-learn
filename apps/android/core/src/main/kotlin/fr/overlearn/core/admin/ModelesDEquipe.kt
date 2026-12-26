package fr.overlearn.core.admin

import fr.overlearn.core.parent.TexteTraduit
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.intOrNull

/**
 * LE VOCABULAIRE DE L'ADMINISTRATION — port de `apps/web/lib/staff.ts`,
 * `lib/admin.ts` et `lib/content-coverage.ts` (ADR 0092). Le jumeau iOS est
 * `StaffModels.swift`.
 *
 * Rien ici n'accorde un droit. Ces types disent quel bouton MONTRER ; la base
 * relit le rôle, le second facteur et la transition à chaque écriture.
 */

/** Les quatre rôles de l'énumération `staff_role`. */
public enum class RoleDEquipe(public val code: String, public val cle: String) {
    ADMIN("admin", "admin.role.admin"),
    EDITEUR("editor", "admin.role.editor"),
    TUTEUR("tutor", "admin.role.tutor"),
    ASSISTANCE("support", "admin.role.support"),
    ;

    public companion object {
        /** Un rôle que l'application ne connaît pas n'ouvre rien. */
        public fun depuis(code: String?): RoleDEquipe? = entries.firstOrNull { it.code == code }
    }
}

/** Les quatre états d'un contenu, dans l'ordre où le site les compte. */
public enum class StatutDeContenu(public val code: String, public val cle: String) {
    BROUILLON("draft", "admin.status.draft"),
    RELECTURE("review", "admin.status.review"),
    PUBLIE("published", "admin.status.published"),
    ARCHIVE("archived", "admin.status.archived"),
}

/**
 * Ce que l'équipe publie : le nom que la base emploie (`p_entity`), la table, la
 * colonne qui l'identifie, et si la ligne porte son auteur (`created_by`). Port de
 * `writeStatus`.
 */
public enum class EntiteDeContenu(
    public val code: String,
    public val table: String,
    public val colonneId: String = "id",
    public val porteSonAuteur: Boolean = false,
) {
    EXERCICE("exercise", "exercises", porteSonAuteur = true),
    TEXTE("text", "texts", porteSonAuteur = true),
    LECON("lesson", "lessons", porteSonAuteur = true),
    THEME("theme", "themes", "slug"),
    BADGE("badge", "badges", "code"),
    ELEMENT_D_AVATAR("avatar_item", "avatar_items", "key"),
    MEDIA("media", "media", porteSonAuteur = true),
    QUESTION_FREQUENTE("faq_item", "faq_items"),
    FORMULE("plan", "plans"),

    /** N'a ni statut ni suppression : seul son nom de table sert. */
    TEXTE_LEGAL("legal_document", "legal_documents"),
    ;

    public companion object {
        /** Les trois contenus que le tableau de bord additionne. */
        public val COMPTEES: List<EntiteDeContenu> = listOf(EXERCICE, TEXTE, LECON)
    }
}

/**
 * LES TROIS RÉGLAGES DU CIRCUIT DE PUBLICATION, lus dans `app_settings`.
 *
 * Les valeurs de repli sont celles du site. Elles ne servent qu'à choisir les
 * boutons : la garde de statut de la base relit les mêmes réglages et refuse.
 */
public data class ReglagesDePublication(
    val relectureExigee: Boolean = false,
    val rolesQuiPublient: List<String> = listOf("admin", "editor"),
    val rolesQuiArchivent: List<String> = listOf("admin"),
) {
    /**
     * Les statuts vers lesquels un contenu peut aller, pour CE rôle. Port de
     * `allowedTransitions`, ordre des boutons compris.
     */
    public fun transitions(depuis: StatutDeContenu, role: RoleDEquipe): List<StatutDeContenu> {
        val peutPublier = role.code in rolesQuiPublient
        val peutArchiver = role.code in rolesQuiArchivent
        return when (depuis) {
            StatutDeContenu.BROUILLON ->
                if (peutPublier && !relectureExigee) {
                    listOf(StatutDeContenu.RELECTURE, StatutDeContenu.PUBLIE)
                } else {
                    listOf(StatutDeContenu.RELECTURE)
                }

            StatutDeContenu.RELECTURE ->
                if (peutPublier) {
                    listOf(StatutDeContenu.PUBLIE, StatutDeContenu.BROUILLON)
                } else {
                    listOf(StatutDeContenu.BROUILLON)
                }

            StatutDeContenu.PUBLIE ->
                if (peutArchiver) {
                    listOf(StatutDeContenu.BROUILLON, StatutDeContenu.ARCHIVE)
                } else {
                    listOf(StatutDeContenu.BROUILLON)
                }

            StatutDeContenu.ARCHIVE -> listOf(StatutDeContenu.BROUILLON)
        }
    }

    public companion object {
        /** Les lignes d'`app_settings`, toutes ; trois seulement servent. */
        public fun depuis(lignes: List<LigneDeReglageDEquipe>): ReglagesDePublication {
            val parCle = lignes.associateBy { it.cle }
            val repli = ReglagesDePublication()
            return ReglagesDePublication(
                relectureExigee = parCle["content_review_required"]?.drapeau == true,
                rolesQuiPublient = parCle["content_publish_roles"]?.liste
                    ?: repli.rolesQuiPublient,
                rolesQuiArchivent = parCle["content_archive_roles"]?.liste
                    ?: repli.rolesQuiArchivent,
            )
        }
    }
}

@Serializable
public data class LigneDeReglageDEquipe(
    @SerialName("key") val cle: String,
    @SerialName("value") val valeur: JsonElement? = null,
) {
    public val drapeau: Boolean?
        get() = (valeur as? JsonPrimitive)?.takeIf { !it.isString }?.contentOrNull
            ?.toBooleanStrictOrNull()

    public val liste: List<String>?
        get() = (valeur as? JsonArray)
            ?.map { (it as? JsonPrimitive)?.contentOrNull ?: return null }

    public val nombre: Int?
        get() = (valeur as? JsonPrimitive)?.takeIf { !it.isString }?.intOrNull
}

/** Le bouton d'une transition : son texte, et s'il retire quelque chose. */
public data class ActionDeTransition(val depuis: StatutDeContenu, val vers: StatutDeContenu) {
    public val destructive: Boolean get() = vers == StatutDeContenu.ARCHIVE
    public val cle: String
        get() = when (vers) {
            StatutDeContenu.RELECTURE -> "admin.action.review"
            StatutDeContenu.PUBLIE -> "admin.action.publish"
            StatutDeContenu.ARCHIVE -> "admin.action.archive"
            StatutDeContenu.BROUILLON ->
                if (depuis == StatutDeContenu.PUBLIE) {
                    "admin.action.unpublish"
                } else {
                    "admin.action.draft"
                }
        }
}

// ------------------------------------------------------------ tableau de bord

/**
 * UN COMPTE PAR STATUT, OÙ UN REFUS N'EST PAS UN ZÉRO.
 *
 * Un statut absent n'a pas été répondu. L'écran dit alors « non disponible » :
 * annoncer zéro quand la question n'a pas eu de réponse a déjà trompé l'équipe
 * une fois (revue de la phase D, `lib/admin.ts`).
 */
public data class ComptesParStatut(val valeurs: Map<StatutDeContenu, Int> = emptyMap()) {
    public operator fun get(statut: StatutDeContenu): Int? = valeurs[statut]

    public companion object {
        /** La somme. Une réponse manquante, et le total de ce statut manque. */
        public fun total(tous: List<ComptesParStatut>): ComptesParStatut {
            if (tous.isEmpty()) return ComptesParStatut()
            return ComptesParStatut(
                buildMap {
                    for (statut in StatutDeContenu.entries) {
                        val comptes = tous.mapNotNull { it[statut] }
                        if (comptes.size == tous.size) put(statut, comptes.sum())
                    }
                },
            )
        }
    }
}

/** Une ligne de `content_coverage` : une matière à un niveau. */
@Serializable
public data class LigneDeCouverture(
    @SerialName("subject_code") val matiere: String,
    @SerialName("subject_label") val nomDeLaMatiere: TexteTraduit? = null,
    @SerialName("level_code") val niveau: String,
    @SerialName("level_label") val nomDuNiveau: TexteTraduit? = null,
    @SerialName("published_exercises") val exercicesPublies: Int,
    @SerialName("published_resources") val ressourcesPubliees: Int,
    @SerialName("draft_exercises") val exercicesEnAttente: Int,
    @SerialName("draft_resources") val ressourcesEnAttente: Int,
) {
    /** Un trou : rien de publié, ni question ni ressource. */
    public val estUnTrou: Boolean get() = exercicesPublies + ressourcesPubliees == 0

    /** Ce qui est écrit et n'est pas en ligne. */
    public val enAttente: Int get() = exercicesEnAttente + ressourcesEnAttente
}

/**
 * La grille de couverture : une matière par rangée, un niveau par colonne, dans
 * l'ORDRE où la base les rend.
 */
public class Couverture(lignes: List<LigneDeCouverture>) {
    public data class EnTete(val code: String, val nom: TexteTraduit?)

    private val cases = lignes.associateBy { it.matiere to it.niveau }

    public val matieres: List<EnTete> =
        lignes.map { EnTete(it.matiere, it.nomDeLaMatiere) }.distinctBy { it.code }
    public val niveaux: List<EnTete> =
        lignes.map { EnTete(it.niveau, it.nomDuNiveau) }.distinctBy { it.code }

    public val estVide: Boolean get() = cases.isEmpty()
    public val trous: Int get() = cases.values.count { it.estUnTrou }

    public fun case(matiere: String, niveau: String): LigneDeCouverture? =
        cases[matiere to niveau]
}

/** Une ligne du journal (`admin_audit_log`). */
@Serializable
public data class ActionDuJournal(
    val id: String,
    @SerialName("actor_id") val auteur: String? = null,
    val action: String,
    @SerialName("entity_id") val entite: String? = null,
    /**
     * Le `jsonb` change de forme avec l'action : il reste brut, et seul son
     * titre est lu. Le décoder en entier casserait la liste au premier détail
     * nouveau.
     */
    @SerialName("details") val details: JsonElement? = null,
    @SerialName("occurred_at") val quand: String? = null,
) {
    /** Le titre du contenu touché, à défaut son identifiant. */
    public val sujet: String?
        get() {
            val titre = (details as? JsonObject)?.get("title") as? JsonPrimitive
            return titre?.contentOrNull?.trim()?.takeIf { titre.isString && it.isNotEmpty() }
                ?: entite
        }

    /** La phrase de l'action. Sa clé est écrite par la base, comme sur le site. */
    public val cle: String get() = "admin.journal.action.$action"

    /**
     * Ce que l'action a changé — port de `detail`, page du journal. `null` : rien à
     * ajouter. Le titre n'y est pas, il est déjà dans [sujet].
     */
    public val detail: DetailDuJournal?
        get() {
            val lus = details as? JsonObject ?: return null
            return when {
                "from" in lus && "to" in lus -> DetailDuJournal.Phrase(
                    "admin.journal.change",
                    mapOf("from" to lus["from"].enTexte(), "to" to lus["to"].enTexte()),
                )
                "role" in lus -> DetailDuJournal.Valeur(lus["role"].enTexte())
                "version" in lus -> DetailDuJournal.Valeur(lus["version"].enTexte())
                "revision" in lus -> DetailDuJournal.Phrase(
                    "admin.journal.revision",
                    mapOf("n" to ((lus["revision"] as? JsonPrimitive)?.intOrNull ?: 0)),
                )
                else -> null
            }
        }

    public companion object {
        /** Une action que cette version ne connaît pas : jamais sa clé brute. */
        public const val CLE_INCONNUE: String = "admin.journal.action.unknown"

        /** Les plus récentes d'abord. */
        public fun liste(plafond: Int): RequeteDeListe = RequeteDeListe(
            table = "admin_audit_log",
            colonnes = listOf(
                "id", "actor_id", "action", "entity_type", "entity_id", "details", "occurred_at",
            ),
            ordre = "occurred_at",
            plafond = plafond,
        )
    }
}

public sealed interface DetailDuJournal {
    public data class Phrase(val cle: String, val variables: Map<String, Any>) : DetailDuJournal
    public data class Valeur(val texte: String) : DetailDuJournal
}

/** Un membre de l'équipe (`staff_list()`). */
@Serializable
public data class MembreDEquipe(
    @SerialName("user_id") val id: String,
    @SerialName("email") val adresse: String? = null,
    val role: String,
    @SerialName("since") val depuis: String? = null,
) {
    /** Un membre dont l'adresse n'est plus lisible garde un nom. */
    public val nom: String get() = adresse ?: id

    public val cleDuRole: String get() = "admin.role.$role"
}

/** Tout ce que montre le tableau de bord. `null` : n'a pas été répondu. */
public data class TableauDeBord(
    val comptes: Map<EntiteDeContenu, ComptesParStatut> = emptyMap(),
    val couverture: Couverture? = null,
    /** `null` : refusé ou en panne. Vide : il ne s'est rien passé. */
    val journal: List<ActionDuJournal>? = null,
    val equipe: Map<String, String> = emptyMap(),
) {
    public val totaux: ComptesParStatut
        get() = ComptesParStatut.total(
            EntiteDeContenu.COMPTEES.map { comptes[it] ?: ComptesParStatut() },
        )

    /** Qui a agi : l'adresse, à défaut l'identifiant, et `null` pour le système. */
    public fun auteurDe(action: ActionDuJournal): String? =
        action.auteur?.let { equipe[it] ?: it }

    public companion object {
        /** Les huit dernières actions, comme `app/admin/page.tsx`. */
        public const val ACTIONS_RECENTES: Int = 8
    }
}
