package fr.overlearn.core.enfant

import fr.overlearn.core.parent.TexteTraduit
import fr.overlearn.core.parent.traduire
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * CE QUE LA BASE DIT DU MODE ENFANT, ET RIEN DE PLUS.
 *
 * Même règle que `ParentModels.kt` : chaque type de ce fichier est la forme
 * exacte d'un `jsonb` rendu par une fonction SQL, ou d'une ligne lue par
 * PostgREST. Aucune propriété ne décide. `faitAujourdHui` n'est pas « a-t-il
 * répondu aujourd'hui ? » recalculé en Kotlin : c'est le champ `done_today` que
 * `daily_exercise()` a rempli, avec le jour de la FAMILLE, dans son fuseau et
 * sur l'heure applicative — ce qu'un client ne peut pas connaître.
 */

// ---------------------------------------------------------------------------
// L'EXERCICE DU JOUR
// ---------------------------------------------------------------------------

/**
 * `daily_exercise(p_child_id)` — la matière du jour, sa taille, et l'état
 * « fait ».
 *
 * TROIS ÉTATS, ET ILS NE DISENT PAS LA MÊME CHOSE (parité avec
 * `apps/web/app/enfant/page.tsx` et avec iOS) : il y a une série à faire, elle
 * est déjà faite et on en propose une autre, ou rien n'est publié pour ce
 * niveau.
 *
 * `codeDeMatiere`, `nombreDeQuestions` et `minutes` sont ABSENTS quand
 * `disponible` est faux : la fonction ne rend alors que `available` et
 * `done_today`. D'où les nullables — un zéro inventé ferait afficher
 * « 0 question · environ 0 min ».
 *
 * Les deux booléens ont une valeur par défaut, et c'est voulu : une réponse
 * tronquée doit donner « rien aujourd'hui », jamais une carte qui promet une
 * série vide.
 */
@Serializable
public data class ExerciceDuJour(
    @SerialName("available") val disponible: Boolean = false,
    @SerialName("done_today") val faitAujourdHui: Boolean = false,
    @SerialName("subject_code") val codeDeMatiere: String? = null,
    @SerialName("item_count") val nombreDeQuestions: Int? = null,
    val minutes: Int? = null,
)

// ---------------------------------------------------------------------------
// LES MATIÈRES
// ---------------------------------------------------------------------------

/** Une ligne de `subjects`, telle que la base la rend. */
@Serializable
public data class Matiere(
    val code: String,
    val label: TexteTraduit? = null,
    @SerialName("short_label") val etiquetteCourte: TexteTraduit? = null,
) {
    public fun nom(langue: String): String = traduire(label, langue, defaut = code)

    /** Le nom court, pour une pastille. Il retombe sur le nom long. */
    public fun nomCourt(langue: String): String =
        traduire(etiquetteCourte, langue, defaut = nom(langue))
}

/**
 * CE QU'ON PEUT COMMENCER DANS UNE MATIÈRE, AU NIVEAU DE CET ENFANT.
 *
 * `nombre` est un CONSTAT de la base — les questions publiées, dans la fenêtre
 * de publication, pour ce niveau et cette matière —, jamais une estimation.
 */
public data class OffreDeMatiere(
    val matiere: Matiere,
    val nombre: Int,
) {
    /** Y a-t-il quelque chose à faire ? Un bouton qui ouvre une série vide est
     *  une promesse en l'air. */
    public val jouable: Boolean get() = nombre > 0
}

/**
 * L'écran de choix, tel que la base vient de le rendre.
 *
 * POURQUOI MONTRER UNE MATIÈRE VIDE plutôt que la cacher : c'est la règle du
 * web (`apps/web/app/enfant/entrainement/page.tsx`). Cacher l'anglais laisserait
 * croire que l'anglais n'existe pas dans le produit ; le laisser cliquable
 * mènerait à un écran vide sans explication. On l'affiche donc, avec sa phrase.
 *
 * `positionnementDisponible` n'est pas un réglage : c'est l'existence d'au
 * moins un exercice `positioning` publié pour ce niveau. Ces exercices ont
 * existé en base pendant des mois sans qu'aucun écran ne les propose.
 */
public data class ChoixDEntrainement(
    val offres: List<OffreDeMatiere>,
    val positionnementDisponible: Boolean,
    val filtreeSur: String? = null,
)

/**
 * LE TYPE D'UN EXERCICE, tel que l'enum `public.exercise_type` le fixe.
 *
 * Trois valeurs et pas de cas « inconnu » : le filtre de type est posé CÔTÉ
 * SERVEUR, donc la base ne rend jamais qu'un type demandé.
 */
public enum class TypeDExercice(public val code: String) {
    REFORMULATION("reformulation"),
    COMPREHENSION("comprehension"),
    POSITIONNEMENT("positioning"),
    ;

    public companion object {
        /** Le type tel que la base l'écrit. `null` pour une valeur inconnue :
         *  mieux vaut écarter une question que d'en inventer le type. */
        public fun depuis(code: String?): TypeDExercice? =
            entries.firstOrNull { it.code == code }

        /** Les types d'un entraînement ordinaire. Le positionnement est à part :
         *  il ne dépend d'aucune matière. */
        public val ENTRAINEMENT: List<TypeDExercice> = listOf(REFORMULATION, COMPREHENSION)
    }
}

/**
 * UNE QUESTION PUBLIÉE, RÉDUITE À CE QU'A3a A BESOIN DE SAVOIR : est-elle
 * MONTRABLE ?
 *
 * A3a ne livre pas le lecteur d'exercice (c'est A3b, après la fonction SQL de
 * la série). Mais pour dire honnêtement « trois questions en français », il faut
 * compter les questions qu'on pourrait réellement afficher — pas les lignes de
 * la table.
 *
 * Une consigne vide ou une liste de réponses vide ne compte pas, exactement
 * comme sur le web et sur iOS : une question sans réponse n'est pas une
 * question, et l'inclure ferait annoncer une série plus longue qu'elle ne l'est.
 * Le choix de la langue est TOUT OU RIEN — si la langue demandée manque, la
 * consigne et les réponses viennent du français ; les mélanger donnerait une
 * consigne anglaise avec des réponses françaises.
 */
@Serializable
public data class LigneDExercice(
    val id: String,
    val content: Map<String, ContenuDExercice>? = null,
) {
    public fun montrable(langue: String, langueParDefaut: String = "fr"): Boolean {
        val choisi = content?.get(langue) ?: content?.get(langueParDefaut) ?: return false
        return !choisi.prompt.isNullOrBlank() && !choisi.choices.isNullOrEmpty()
    }
}

@Serializable
public data class ContenuDExercice(
    val prompt: String? = null,
    val explanation: String? = null,
    val choices: List<ChoixDExercice>? = null,
)

@Serializable
public data class ChoixDExercice(val id: String, val label: String)
