package fr.overlearn.core.enfant

import fr.overlearn.core.i18n.OverlearnLocale
import java.time.OffsetDateTime
import java.time.format.DateTimeParseException
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * LA PROGRESSION, LES BADGES ET L'AVATAR — lus, jamais décidés ici.
 *
 * CE FICHIER NE GAGNE AUCUN BADGE. `award_badges` le fait en base, sur un
 * déclencheur après chaque tentative. Ici, un badge est une ligne lue et un
 * drapeau que la base a posé. La différence n'est pas théorique : la règle d'un
 * badge est une DONNÉE (`badges.rule`, qu'Aïda modifie depuis l'administration
 * sans migration), et un client qui la relirait pour décider afficherait un
 * badge que le compte n'a pas.
 *
 * IL NE COMPTE RIEN NON PLUS : `child_metrics` compte par question,
 * `child_streak` compte les jours dans le fuseau de la famille, et
 * `child_to_review` nomme les questions qui ont résisté. Trois fonctions, trois
 * réponses, aucune arithmétique de ce côté-ci — pas même un seuil de série,
 * puisque « aujourd'hui » est le jour de la FAMILLE et non celui de l'appareil
 * (`app_now`, règle 3 de `CLAUDE.md`).
 *
 * ET IL NE VÉRIFIE AUCUN DÉBLOCAGE : `set_child_avatar` refuse une pièce non
 * gagnée, inconnue ou rangée dans la mauvaise catégorie. [PieceDAvatar.ouverte]
 * ne sert qu'à griser un bouton et à nommer le badge qui l'ouvre — c'est de
 * l'affichage, et la base reste la barrière.
 *
 * LA FORME DES LIGNES EST CELLE DES MIGRATIONS, pas celle qu'on suppose : les
 * décodeurs de ce fichier ont été écrits en lisant `child_metrics`,
 * `child_to_review`, `avatar_message_today` et `set_child_avatar` dans
 * `supabase/migrations/`, et les tests portent le JSON brut de ces fonctions.
 * La leçon est celle du lot A4 : un test qui encode un objet Kotlin puis le
 * décode ne vérifie que l'aller-retour du client.
 */

// ---------------------------------------------------------------------------
// LES BADGES
// ---------------------------------------------------------------------------

/**
 * UN BADGE, VU PAR UN ENFANT : son nom, sa condition, et s'il est gagné.
 *
 * La condition est écrite en clair ([condition], depuis `badges.description`) :
 * un badge dont on ignore la règle n'est pas un objectif, c'est une surprise —
 * et une surprise ne fait travailler personne.
 *
 * [nomDIcone] est une DONNÉE (`badges.icon_name`) choisie par Aïda : la liste
 * n'est pas fermée, et un nom sans dessin embarqué retombe sur une médaille
 * générique plutôt que de laisser un trou (ADR 0051).
 */
public data class BadgeDeLEnfant(
    val code: String,
    val nom: String,
    val condition: String,
    val nomDIcone: String,
    val gagne: Boolean,
    /** Quand il a été gagné, pour ranger les plus récents devant. */
    val gagneLe: OffsetDateTime? = null,
) {
    /** La clé `ui_strings` de l'état, écrit en MOTS et jamais en couleur seule. */
    val cleDeLEtat: String get() = if (gagne) "badges.earned" else "badges.to.earn"
}

/**
 * UNE QUESTION À REVOIR — une invitation, pas un bulletin.
 *
 * `child_to_review` choisit : une question est à revoir si, dans la PREMIÈRE
 * série où elle a été posée, elle n'a pas été trouvée du premier coup. Cette
 * règle est en SQL et elle y reste ; l'écran n'en connaît même pas l'énoncé.
 */
public data class QuestionARevoir(
    val idDeLExercice: String,
    val codeDeMatiere: String,
    val consigne: String,
)

/**
 * Une ligne de `badges` (code, label, description, icon_name).
 *
 * `label` et `description` sont des `jsonb` PAR LANGUE — la règle du projet
 * pour un champ traduisible —, à la différence de `prompt` dans
 * [LigneARevoir] : ce n'est pas une incohérence, c'est que la fonction SQL
 * choisit la langue quand elle doit découper ou trier, et rend l'objet entier
 * quand elle ne fait que lire une table.
 */
@Serializable
public data class LigneDeBadge(
    val code: String,
    val label: Map<String, String>? = null,
    val description: Map<String, String>? = null,
    @SerialName("icon_name") val nomDIcone: String = "",
)

/** Une ligne de `student_badges` : le badge gagné et sa date. */
@Serializable
public data class LigneDeBadgeGagne(
    @SerialName("badge_code") val code: String,
    @SerialName("awarded_at") val gagneLe: String? = null,
)

/**
 * LA LIGNE DE `child_to_review`, telle que la fonction la rend.
 *
 * `prompt` arrive EN FRANÇAIS, et ce n'est pas un oubli à rattraper ici : la
 * fonction lit `e.content #>> '{fr,prompt}'`. Traduire demanderait de changer
 * la fonction, pas l'écran — et le web affiche exactement la même chose. Un
 * repli construit ici ferait diverger deux clients sur la même liste.
 */
@Serializable
public data class LigneARevoir(
    @SerialName("exercise_id") val idDeLExercice: String,
    @SerialName("subject_code") val codeDeMatiere: String? = null,
    val prompt: String? = null,
    @SerialName("last_seen_at") val vueLe: String? = null,
) {
    public fun question(): QuestionARevoir? {
        val matiere = codeDeMatiere ?: return null
        val consigne = prompt?.takeIf { it.isNotBlank() } ?: return null
        return QuestionARevoir(idDeLExercice, matiere, consigne)
    }
}

/**
 * L'HORODATAGE D'UN BADGE, LU LARGEMENT.
 *
 * Postgres rend un `timestamptz` avec ou sans fraction de seconde selon la
 * ligne. N'accepter qu'une des deux formes perdrait la date d'un badge sur
 * deux — sans erreur visible, puisque le badge resterait affiché et ne serait
 * que mal rangé. C'est la même précaution qu'iOS (`OverlearnTimestamp`), prise
 * ici pour la même raison.
 *
 * Une date illisible rend `null` : un badge sans date passe derrière les
 * autres, il ne disparaît pas.
 */
public fun horodatageDeBadge(texte: String?): OffsetDateTime? {
    val brut = texte?.trim().orEmpty()
    if (brut.isEmpty()) return null
    return try {
        OffsetDateTime.parse(brut)
    } catch (_: DateTimeParseException) {
        // PostgREST peut rendre « 2026-12-09 10:00:00+00 » (espace, décalage
        // court) selon la vue traversée : on le ramène à la forme ISO plutôt
        // que de perdre la date.
        val isoE = brut.replace(' ', 'T')
        val avecMinutes =
            if (Regex("""[+-]\d{2}$""").containsMatchIn(isoE)) "$isoE:00" else isoE
        try {
            OffsetDateTime.parse(avecMinutes)
        } catch (_: DateTimeParseException) {
            null
        }
    }
}

/**
 * LE CATALOGUE CROISÉ AVEC CE QUE L'ENFANT A GAGNÉ, DANS L'ORDRE DE L'ÉCRAN.
 *
 * Les gagnés d'abord, le plus récent devant ; puis les autres dans l'ordre
 * d'Aïda (`badges.sort_order`, que la requête a déjà appliqué). L'ordre vit ici
 * et non dans chaque écran : la carte de l'accueil annonçait « À gagner » pour
 * un badge qui venait d'être gagné, parce que deux écrans rangeaient la même
 * liste de deux façons (revue de la phase D côté iOS).
 *
 * LA DETTE EST NOMMÉE, et elle est partagée avec iOS : ce rangement serait
 * mieux en base, dans une vue `child_badges` qui rendrait la liste déjà rangée
 * aux trois clients (`docs/ios/logique-a-deplacer.md`). Tant qu'elle n'existe
 * pas, la recopier à l'identique est le moindre mal — et c'est testé des deux
 * côtés.
 */
public fun badgesDeLEnfant(
    catalogue: List<LigneDeBadge>,
    gagnes: List<LigneDeBadgeGagne>,
    locale: OverlearnLocale,
): List<BadgeDeLEnfant> {
    val dates: Map<String, OffsetDateTime?> =
        gagnes.associate { it.code to horodatageDeBadge(it.gagneLe) }

    val tous = catalogue.mapIndexed { rang, ligne ->
        rang to BadgeDeLEnfant(
            code = ligne.code,
            nom = ligne.label.dansLaLangueOuDefaut(locale, ligne.code),
            condition = ligne.description.dansLaLangueOuDefaut(locale, ""),
            nomDIcone = ligne.nomDIcone,
            gagne = dates.containsKey(ligne.code),
            gagneLe = dates[ligne.code],
        )
    }

    return tous.sortedWith(
        compareByDescending<Pair<Int, BadgeDeLEnfant>> { it.second.gagne }
            // Deux gagnés : le plus récent devant. Une date absente — la ligne
            // existe mais `awarded_at` est illisible — passe derrière, sans
            // faire disparaître le badge.
            .thenByDescending { (_, badge) ->
                if (badge.gagne) badge.gagneLe else null
            }
            .thenBy { it.first },
    ).map { it.second }
}

/** Un champ traduisible, avec le repli français du projet puis un dernier mot. */
private fun Map<String, String>?.dansLaLangueOuDefaut(
    locale: OverlearnLocale,
    defaut: String,
): String =
    this?.get(locale.code)?.takeIf { it.isNotBlank() }
        ?: this?.get(OverlearnLocale.DEFAULT.code)?.takeIf { it.isNotBlank() }
        ?: defaut

// ---------------------------------------------------------------------------
// L'AVATAR
// ---------------------------------------------------------------------------

/**
 * LES CINQ CATÉGORIES, dans l'ordre où l'éditeur les présente.
 *
 * L'ordre est celui du web et d'iOS : on choisit un teint avant une casquette.
 * Les catégories elles-mêmes viennent de la contrainte
 * `avatar_items_category_known` — ce n'est pas une liste d'écran, c'est le
 * vocabulaire de la base.
 */
public enum class CategorieDAvatar(public val code: String) {
    TEINT("skin"),
    CHEVEUX("hair"),
    TENUE("outfit"),
    ACCESSOIRE("accessory"),
    FOND("background"),
    ;

    /** La clé `ui_strings` du nom de la catégorie. */
    public val cleDuNom: String get() = "avatar.category.$code"

    /**
     * LA CATÉGORIE PORTE-T-ELLE TOUJOURS UNE VALEUR ?
     *
     * Teint et fond, oui : sans eux il n'y a pas d'avatar, il y a un trou. Les
     * trois autres peuvent rester vides — ne pas porter de chapeau est une
     * décision, et l'éditeur propose donc « Aucune ».
     */
    public val toujoursRemplie: Boolean get() = this == TEINT || this == FOND

    public companion object {
        public fun depuis(code: String?): CategorieDAvatar? =
            entries.firstOrNull { it.code == code }
    }
}

/**
 * LE CHOIX D'UN ENFANT : une clé de pièce par catégorie, ou rien.
 *
 * C'est la forme exacte de `children.avatar` (un `jsonb`) et ce que
 * `set_child_avatar` attend. Teint et fond portent toujours une valeur à
 * l'écran, mais ce défaut est posé par l'éditeur : ce type dit ce que la base
 * CONTIENT, pas ce qu'on souhaite y voir.
 *
 * UNE CLÉ ABSENTE N'EST PAS UNE CLÉ NULLE. `set_child_avatar` parcourt
 * `jsonb_each_text(p_avatar)` : une valeur nulle y entre comme une pièce
 * inconnue et la fonction refuse tout l'enregistrement (`OL016`). C'est
 * pourquoi [entrees] ne rend que ce qui est choisi, et c'est à partir d'elle
 * que la passerelle compose l'objet envoyé.
 */
@Serializable
public data class ChoixDAvatar(
    val skin: String? = null,
    val hair: String? = null,
    val outfit: String? = null,
    val accessory: String? = null,
    val background: String? = null,
) {
    public operator fun get(categorie: CategorieDAvatar): String? = when (categorie) {
        CategorieDAvatar.TEINT -> skin
        CategorieDAvatar.CHEVEUX -> hair
        CategorieDAvatar.TENUE -> outfit
        CategorieDAvatar.ACCESSOIRE -> accessory
        CategorieDAvatar.FOND -> background
    }

    public fun avec(categorie: CategorieDAvatar, cle: String?): ChoixDAvatar = when (categorie) {
        CategorieDAvatar.TEINT -> copy(skin = cle)
        CategorieDAvatar.CHEVEUX -> copy(hair = cle)
        CategorieDAvatar.TENUE -> copy(outfit = cle)
        CategorieDAvatar.ACCESSOIRE -> copy(accessory = cle)
        CategorieDAvatar.FOND -> copy(background = cle)
    }

    /** Les pièces choisies, par code de catégorie. Les absentes ne sortent pas. */
    public fun entrees(): Map<String, String> =
        CategorieDAvatar.entries.mapNotNull { categorie ->
            get(categorie)?.takeIf { it.isNotBlank() }?.let { categorie.code to it }
        }.toMap()
}

/**
 * UNE PIÈCE DU CATALOGUE, telle qu'`avatar_items` la publie.
 *
 * [ouverte] est calculée à partir des badges GAGNÉS lus en base, et ne sert
 * qu'à l'affichage : une pièce verrouillée reste VISIBLE et désactivée, avec le
 * badge qui l'ouvre (ADR 0051). La cacher ferait disparaître l'objectif ; la
 * laisser touchable mentirait, puisque `set_child_avatar` refuserait.
 *
 * `cleDeLaPiece` et non `cle` : dans cette application « clé » désigne une clé
 * de texte d'interface, et une barrière de CI lit ces noms-là.
 */
public data class PieceDAvatar(
    val cleDeLaPiece: String,
    val categorie: CategorieDAvatar,
    val nom: String,
    val cleDeForme: String,
    val codeDuBadge: String? = null,
    val ouverte: Boolean = true,
    /** Le NOM du badge qui l'ouvre, pour l'écrire à côté. Vide si libre. */
    val nomDuBadge: String = "",
)

/** Une ligne d'`avatar_items`, avant d'être croisée avec les badges gagnés. */
@Serializable
public data class LigneDePieceDAvatar(
    val key: String,
    val category: String,
    val label: Map<String, String>? = null,
    @SerialName("shape_key") val cleDeForme: String = "",
    @SerialName("unlock_badge_code") val codeDuBadge: String? = null,
)

/**
 * LE CATALOGUE CROISÉ AVEC LES BADGES — et une catégorie inconnue est IGNORÉE.
 *
 * La contrainte de la base ferme la liste des catégories ; le jour où elle
 * s'ouvrirait, une application d'avant ne doit pas montrer un sixième onglet
 * vide qu'elle ne sait pas présenter.
 */
public fun piecesDAvatar(
    lignes: List<LigneDePieceDAvatar>,
    badges: List<BadgeDeLEnfant>,
    locale: OverlearnLocale,
): List<PieceDAvatar> {
    val ouverts = badges.filter { it.gagne }.map { it.code }.toSet()
    val noms = badges.associate { it.code to it.nom }

    return lignes.mapNotNull { ligne ->
        val categorie = CategorieDAvatar.depuis(ligne.category) ?: return@mapNotNull null
        val verrou = ligne.codeDuBadge
        PieceDAvatar(
            cleDeLaPiece = ligne.key,
            categorie = categorie,
            nom = ligne.label.dansLaLangueOuDefaut(locale, ligne.key),
            cleDeForme = ligne.cleDeForme,
            codeDuBadge = verrou,
            ouverte = verrou == null || ouverts.contains(verrou),
            nomDuBadge = verrou?.let { noms[it] } ?: "",
        )
    }
}

/**
 * LE MESSAGE DE LA BULLE — choisi par la base, affiché par l'écran.
 *
 * `avatar_message_today` rend TOUJOURS une clé, le message neutre compris : le
 * choix est entièrement en SQL, parce qu'« aujourd'hui » est le jour de la
 * FAMILLE, pris dans son fuseau et sur l'heure applicative. Calculé ici, ce
 * serait le jour de l'appareil — et « Bravo, tu viens de gagner un badge »
 * resterait affiché le lendemain.
 *
 * Les paramètres arrivent en texte et partent tels quels dans le traducteur :
 * un message ICU peut nommer un badge, et c'est la base qui dit lequel.
 */
@Serializable
public data class MessageDAvatar(
    val key: String = NEUTRE,
    val params: Map<String, String> = emptyMap(),
) {
    /** La clé affichable : jamais vide, parce qu'une bulle vide est une panne. */
    val cle: String get() = key.takeIf { it.isNotBlank() } ?: NEUTRE

    public companion object {
        public const val NEUTRE: String = "avatar.message.neutral"
        public val DEFAUT: MessageDAvatar = MessageDAvatar(NEUTRE)
    }
}
