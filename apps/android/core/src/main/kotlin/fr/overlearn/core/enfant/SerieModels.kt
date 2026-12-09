package fr.overlearn.core.enfant

import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.applyTypography
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonPrimitive

/**
 * LA SÉRIE, TELLE QUE LA BASE LA REND — ET NON TELLE QUE CE FICHIER LA DÉDUIT.
 *
 * `practice_session_view(p_session_id)` (migration `20261209120000`) rend en un
 * seul appel la série, ses questions publiées DANS L'ORDRE, l'état de chacune,
 * et celle qui est en cours. Les trois conclusions qui vivaient dans le rendu
 * du web puis dans `PracticeSeries.swift` sont parties en SQL avant qu'Android
 * ne les écrive une troisième fois :
 *
 *   1. quelles questions la série pose, selon son genre et son texte ;
 *   2. si une question est RÉGLÉE : trouvée, écartée, ou essais épuisés ;
 *   3. laquelle est en cours : la première qui ne l'est pas.
 *
 * Ce fichier est donc un DÉCODEUR. Il lit la réponse et il choisit la langue.
 * Rien d'autre. Le jour où Aïda change le plafond d'essais dans `app_settings`,
 * les trois clients changent ensemble, parce qu'aucun des trois ne le connaît.
 */

// ---------------------------------------------------------------------------
// LE CONTENU D'UNE QUESTION, DANS UNE LANGUE
// ---------------------------------------------------------------------------

/** Une réponse proposée. Le libellé est déjà dans la langue de l'affichage. */
public data class ChoixDeReponse(val id: String, val libelle: String)

/**
 * Une question publiée, dans la langue de l'affichage.
 *
 * `slugDuTexte` existe pour la même raison que sur le web et sur iOS : une
 * question de compréhension rattachée à un texte peut arriver dans une série
 * qui n'est PAS rattachée à ce texte — c'est le cas de l'exercice du jour,
 * ouvert sur une matière. Sans l'adresse du texte, l'écran ne peut pas proposer
 * de le relire, et l'enfant lit la question sans avoir vu le passage. Le
 * LECTEUR de texte est le lot A4 : le champ est porté dès maintenant, et le
 * bouton viendra avec l'écran qu'il ouvre.
 */
public data class QuestionDExercice(
    val id: String,
    val type: TypeDExercice,
    val codeDeMatiere: String,
    val consigne: String,
    val explication: String,
    val choix: List<ChoixDeReponse>,
    val idDuTexte: String? = null,
    val slugDuTexte: String? = null,
)

// ---------------------------------------------------------------------------
// LA SÉRIE
// ---------------------------------------------------------------------------

/** La ligne de `attempt_sessions`, telle que la vue la rend. */
@Serializable
public data class SessionDeSerie(
    val id: String,
    @SerialName("child_id") val idEnfant: String = "",
    val kind: String = "practice",
    @SerialName("subject_code") val codeDeMatiere: String? = null,
    @SerialName("level_code") val codeDeNiveau: String? = null,
    @SerialName("text_id") val idDuTexte: String? = null,
    @SerialName("ended_at") val closeLe: String? = null,
) {
    /** La base a posé une date de fin. C'est elle qui le dit, pas un calcul. */
    public val close: Boolean get() = closeLe != null

    /** Un positionnement décide d'une PHRASE sur l'écran de fin, pas d'un
     *  calcul : le niveau reste celui que le parent a choisi. */
    public val positionnement: Boolean get() = kind == "placement"
}

/** Une question de la série, avec l'état que la base vient de rendre. */
public data class QuestionDeLaSerie(
    val question: QuestionDExercice,
    /** Les RÉPONSES, pas les lignes : un saut n'est pas un essai. */
    val essais: Int,
    val correcte: Boolean,
    /** La question a été écartée : elle est réglée, on ne la repose pas. */
    val sautee: Boolean,
    /**
     * RÉGLÉE — et c'est la base qui le dit.
     *
     * Trouvée, écartée, ou essais épuisés : les trois comptent, et le plafond
     * vient d'`app_settings`. Ce booléen n'est jamais recalculé ici.
     */
    val reglee: Boolean,
)

/**
 * Une série vue d'un écran : ses questions dans l'ordre de la base, leur état,
 * et celle qui est en cours.
 *
 * ELLE NE GARDE RIEN. Chaque instance vient d'une réponse fraîche de
 * `practice_session_view` : le modèle en reconstruit une après chaque réponse
 * au lieu de modifier celle qu'il tient. Un état local modifié est un état
 * qu'on finit par croire.
 */
public data class SerieDEntrainement(
    val session: SessionDeSerie,
    val plafondDEssais: Int,
    val montrerLeChrono: Boolean,
    val questions: List<QuestionDeLaSerie>,
    /** Le NUMÉRATEUR de « Question 3 sur 5 », compté par la base. */
    val nombreDeReglees: Int,
    /** La question en cours, DÉSIGNÉE par la base. Nulle sur une série close. */
    val idDeLaQuestionEnCours: String?,
) {
    /** La question en cours : une RECHERCHE de l'identifiant que la base a
     *  donné, et non la première non réglée recalculée ici. */
    public val enCours: QuestionDeLaSerie?
        get() = idDeLaQuestionEnCours?.let { id -> questions.firstOrNull { it.question.id == id } }

    /**
     * Le DÉNOMINATEUR de « Question 3 sur 5 » : les questions AFFICHABLES.
     *
     * Il compte les questions décodées, pas le `total` de la base, parce qu'une
     * question sans contenu dans aucune langue est écartée au décodage.
     * Afficher « sur 5 » en n'ayant que quatre questions à poser serait un
     * compte qui ne tombe jamais juste. C'est la même raison que
     * `compterLesQuestions`, et le même choix que le web et iOS.
     */
    public val total: Int get() = questions.size

    /** Finie : soit la base l'a close, soit elle ne désigne plus de question. */
    public val finie: Boolean get() = session.close || enCours == null

    /** La part réglée, entre 0 et 1. Une série vide ne divise pas par zéro. */
    public val avancement: Float
        get() = if (total == 0) 0f else nombreDeReglees.toFloat() / total.toFloat()

    public fun question(id: String): QuestionDeLaSerie? =
        questions.firstOrNull { it.question.id == id }
}

// ---------------------------------------------------------------------------
// LE DÉCODAGE
// ---------------------------------------------------------------------------

/**
 * UNE QUESTION DE LA VUE : la forme de la table `exercises`, à plat, PLUS son
 * état.
 *
 * La fonction rend volontairement les mêmes noms de champs que la table,
 * jointure `texts` comprise, pour qu'aucun client n'ait à écrire un second
 * décodeur. Une forme à part aurait été un endroit de plus où la lecture du
 * contenu peut diverger.
 */
@Serializable
public data class LigneDeQuestion(
    val id: String,
    val type: String,
    @SerialName("subject_code") val codeDeMatiere: String = "",
    @SerialName("text_id") val idDuTexte: String? = null,
    /**
     * LA JOINTURE `texts`, QUI ARRIVE SOUS DEUX FORMES.
     *
     * PostgREST rend un objet pour une relation « un vers un » et un tableau
     * quand il ne peut pas la prouver unique ; la vue, elle, rend un objet ou
     * `null`. Exiger une seule des deux formes ferait disparaître TOUTE la
     * question — pas seulement le bouton « relire le texte ». On lit donc
     * l'élément brut, et on accepte les trois cas.
     */
    @SerialName("texts") val texte: JsonElement? = null,
    val content: Map<String, ContenuDExercice>? = null,
    val tries: Int = 0,
    val correct: Boolean = false,
    val skipped: Boolean = false,
    /**
     * `settled` N'A PAS DE VALEUR DE REPLI, ET C'EST VOULU.
     *
     * C'est la conclusion que la migration a déplacée en SQL. Un repli écrit
     * ici (« faux si le champ manque ») reposerait une question déjà réglée, et
     * surtout il recréerait côté client la règle qu'on vient d'enlever. Une
     * réponse sans ce champ est une réponse qu'on ne sait pas lire, et le
     * décodage le dira.
     */
    val settled: Boolean,
) {
    /** Le slug du texte, quel que soit la forme rendue. */
    private fun slug(): String? {
        val objet = when (val brut = texte) {
            is JsonObject -> brut
            is JsonArray -> brut.firstOrNull() as? JsonObject
            else -> null
        }
        return objet?.get("slug")?.jsonPrimitive?.contentOrNullSafe()
    }

    /**
     * La question dans une langue, ou `null` quand elle n'est pas montrable.
     *
     * Le choix de la langue est TOUT OU RIEN : si la langue demandée manque, la
     * consigne ET les réponses viennent du français. Les mélanger donnerait une
     * consigne anglaise avec des réponses françaises. Une consigne vide ou une
     * liste de réponses vide rend `null`, comme sur le web et sur iOS : une
     * question sans réponse n'est pas une question, et l'afficher mènerait à un
     * écran où rien n'est cochable.
     */
    public fun localisee(locale: OverlearnLocale): QuestionDExercice? {
        val choisi = content?.get(locale.code)
            ?: content?.get(OverlearnLocale.DEFAULT.code)
            ?: return null
        val consigne = choisi.prompt?.takeIf { it.isNotBlank() } ?: return null
        val choix = choisi.choices?.takeIf { it.isNotEmpty() } ?: return null
        val typo: (String) -> String = { applyTypography(it, locale) }
        return QuestionDExercice(
            id = id,
            type = TypeDExercice.depuis(type) ?: return null,
            codeDeMatiere = codeDeMatiere,
            consigne = typo(consigne),
            explication = typo(choisi.explanation.orEmpty()),
            choix = choix.map { ChoixDeReponse(it.id, typo(it.label)) },
            idDuTexte = idDuTexte,
            // La jointure ne rend le texte que s'il est publié : un brouillon
            // laisse donc `null`, et l'écran ne proposera pas de relire une page
            // qui n'existe pas encore.
            slugDuTexte = slug(),
        )
    }
}

private fun kotlinx.serialization.json.JsonPrimitive.contentOrNullSafe(): String? =
    if (this is kotlinx.serialization.json.JsonNull) null else content.takeIf { it.isNotBlank() }

/**
 * LA RÉPONSE BRUTE DE `practice_session_view`, avant le choix de la langue.
 */
@Serializable
public data class VueDeSerie(
    val session: SessionDeSerie,
    /**
     * LE PLAFOND N'A PAS DE VALEUR DE REPLI INVENTÉE, ET C'EST VOULU.
     *
     * `app_setting_int('attempts_max_tries_per_item', 2)` répond toujours : la
     * fonction porte elle-même son défaut. Un repli écrit ici serait un SECOND
     * réglage, qui divergerait le jour où Aïda change le premier.
     */
    @SerialName("max_tries") val plafondDEssais: Int,
    @SerialName("show_timer") val montrerLeChrono: Boolean = false,
    val items: List<LigneDeQuestion> = emptyList(),
    @SerialName("settled_count") val nombreDeReglees: Int = 0,
    val total: Int = 0,
    @SerialName("current_exercise_id") val idDeLaQuestionEnCours: String? = null,
) {
    /** La série dans une langue. Une question non montrable est écartée. */
    public fun dansLaLangue(locale: OverlearnLocale): SerieDEntrainement =
        SerieDEntrainement(
            session = session,
            plafondDEssais = plafondDEssais,
            montrerLeChrono = montrerLeChrono,
            questions = items.mapNotNull { ligne ->
                val question = ligne.localisee(locale) ?: return@mapNotNull null
                QuestionDeLaSerie(
                    question = question,
                    essais = ligne.tries,
                    correcte = ligne.correct,
                    sautee = ligne.skipped,
                    reglee = ligne.settled,
                )
            },
            nombreDeReglees = nombreDeReglees,
            idDeLaQuestionEnCours = idDeLaQuestionEnCours,
        )
}

// ---------------------------------------------------------------------------
// CE QUE `record_attempt` RÉPOND
// ---------------------------------------------------------------------------

/**
 * Le `jsonb` de `record_attempt`. C'est la BASE qui dit ce qui s'est passé : le
 * client envoie le choix coché, jamais « j'ai bon ».
 */
@Serializable
public data class ResultatDeTentative(
    @SerialName("is_correct") val correcte: Boolean = false,
    @SerialName("tries_left") val essaisRestants: Int = 0,
    /** `answered` ou `skipped`. C'est CETTE clé que l'écran lit, et non
     *  l'absence d'erreur. */
    val outcome: String = "answered",
    /** Vrai quand la BASE a décidé seule de sauter : l'exercice a été dépublié
     *  pendant que l'enfant était dessus. */
    @SerialName("auto_skipped") val sautAutomatique: Boolean = false,
) {
    public val sautee: Boolean get() = outcome == "skipped"
}

// ---------------------------------------------------------------------------
// LES CHIFFRES DE LA FIN
// ---------------------------------------------------------------------------

/**
 * `child_metrics(p_child_id, p_session_id)` — et c'est la MÊME fonction que la
 * progression du parent.
 *
 * Avant elle, l'écran de fin comptait les bonnes réponses côté client et la
 * page de progression comptait des lignes de `attempts` : pour une même série,
 * l'un disait « 2 sur 2 », l'autre « 3 questions répondues ». Les deux avaient
 * raison de leur point de vue, et c'est bien le problème. Ces nombres sont donc
 * LUS, jamais additionnés ici.
 */
@Serializable
public data class ChiffresDeLEnfant(
    @SerialName("exercises_attempted") val questionsCommencees: Int = 0,
    val solved: Int = 0,
    // LES QUATRE AUTRES CHIFFRES QUE LA FONCTION REND, lus depuis la migration
    // `20261110180000_child_metrics.sql` : l'écran de fin de série n'en montre
    // que deux, la progression en montre davantage, et la fonction est la même.
    // Les déclarer tous ici évite qu'un deuxième modèle apparaisse le jour où
    // un écran a besoin d'un chiffre de plus — c'est ainsi que deux écrans
    // finissent par compter différemment.
    @SerialName("solved_first_try") val trouveesDuPremierCoup: Int = 0,
    @SerialName("solved_without_hints") val trouveesSansAide: Int = 0,
    @SerialName("hints_used") val aidesUtilisees: Int = 0,
    val abandoned: Int = 0,
    // `round(... / 60000.0, 1)` en SQL : un nombre à une décimale, donc un
    // `Double`. Le lire en `Int` perdrait « 2,5 minutes » sans rien dire.
    @SerialName("minutes_spent") val minutes: Double = 0.0,
    /**
     * `by_subject` : un objet dont les clés sont des codes de matière. La
     * fonction rend `{}` quand rien n'a été fait, jamais `null`.
     */
    @SerialName("by_subject") val parMatiere: Map<String, ChiffresParMatiere> = emptyMap(),
) {
    public val trouvees: Int get() = solved

    /** Tout juste, du début à la fin — et seulement si quelque chose a été
     *  commencé : « 0 sur 0 » n'est pas un sans-faute. */
    public val sansFaute: Boolean
        get() = questionsCommencees > 0 && solved == questionsCommencees
}

/**
 * UNE MATIÈRE DANS `by_subject` : deux nombres, et rien de plus.
 *
 * `attempted` et `solved`, comptés par question comme le reste de
 * `child_metrics`. La PART (la barre de l'écran) se calcule à l'affichage et
 * n'est une règle de rien : aucun badge, aucun niveau, aucun droit ne pend à ce
 * rapport.
 */
@Serializable
public data class ChiffresParMatiere(
    val attempted: Int = 0,
    val solved: Int = 0,
)
