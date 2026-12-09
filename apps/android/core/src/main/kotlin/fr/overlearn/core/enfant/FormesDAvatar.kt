package fr.overlearn.core.enfant

/**
 * LE VOCABULAIRE DES FORMES D'AVATAR — lu, jamais inventé.
 *
 * `avatar_items.shape_key` est une DONNÉE en base (ADR 0020) : Aïda publie une
 * pièce sans migration et sans déploiement. Ce fichier ne décide donc pas
 * quelles pièces existent ; il dit ce que CETTE application sait dessiner, et
 * comment lire une clé.
 *
 * Pourquoi le découpage de la clé vit dans `:core` et non dans l'écran : une
 * clé est un petit langage (`hair-long-t2` = une forme et une nuance), et un
 * langage se teste. Le dessin, lui, est de la présentation et vit dans
 * `ui/enfant/AvatarDessin.kt`.
 *
 * UNE CLÉ INCONNUE NE DESSINE RIEN, et ne casse rien : une pièce mal saisie
 * laisse un trou, exactement comme sur le web et sur iOS. C'est pourquoi tout
 * rend un nullable plutôt que de lever.
 *
 * LA DETTE EST NOMMÉE : la géométrie existe désormais en TROIS langages, et
 * l'ADR 0051 décide qu'elle devienne une donnée partagée
 * (`packages/avatar/shapes.json`). Tant que ce fichier n'existe pas, la
 * barrière `avatar-vocabulaire` (`scripts/check-avatar-shapes.mjs`) compare les
 * trois vocabulaires et échoue sur un écart : une coiffure ajoutée d'un seul
 * côté ne peut pas passer en silence. Ce qu'elle ne voit PAS : un tracé
 * retouché.
 */

/** Les cinq formes de coiffure de la charte. L'ordre est celui du web. */
public enum class FormeDeCheveux {
    COURT,
    LONG,
    BOUCLE,
    TRESSES,
    FOULARD,
    ;

    /** Le mot de la clé, en minuscules : `hair-boucle`. */
    public val code: String get() = name.lowercase()

    public companion object {
        public fun depuis(code: String): FormeDeCheveux? =
            entries.firstOrNull { it.code == code }
    }
}

/** Les cinq palettes vestimentaires de la charte, trois couleurs chacune. */
public enum class StyleDeTenue {
    STREETWEAR,
    GOTHIQUE,
    CLASSIQUE,
    BOHEME,
    SPORTIF,
    ;

    public val code: String get() = name.lowercase()

    public companion object {
        public fun depuis(code: String): StyleDeTenue? = entries.firstOrNull { it.code == code }
    }
}

/**
 * Les accessoires dessinés. `acc-medaille` est celui que le badge des sept
 * jours ouvre : une pièce dont la forme n'existerait pas s'afficherait comme
 * une absence, et l'enfant croirait avoir gagné le vide.
 */
public enum class AccessoireDAvatar {
    LUNETTES,
    CASQUETTE,
    ETOILE,
    MEDAILLE,
    ;

    public val code: String get() = name.lowercase()

    public companion object {
        public fun depuis(code: String): AccessoireDAvatar? =
            entries.firstOrNull { it.code == code }
    }
}

/** Les deux fonds. */
public enum class FondDAvatar {
    UNI,
    CERCLES,
    ;

    public val code: String get() = name.lowercase()

    public companion object {
        public fun depuis(code: String): FondDAvatar? = entries.firstOrNull { it.code == code }
    }
}

/**
 * Une coiffure : sa forme et sa nuance de 1 à 4. `hair-long` vaut
 * `hair-long-t1`, comme sur le web.
 */
public data class CoiffureDAvatar(val forme: FormeDeCheveux, val nuance: Int)

/**
 * LA LECTURE D'UNE CLÉ DE FORME.
 *
 * Quatre familles, quatre expressions, et les mêmes bornes que le web :
 *
 * - `skin-1` … `skin-8` — huit nuances, numérotées et jamais nommées par une
 *   référence ethnique (décision de la charte). Hors bornes, rien : une clé
 *   `skin-12` ne doit pas se voir comme une tête transparente ;
 * - `hair-<forme>` ou `hair-<forme>-t<1..4>` ;
 * - `outfit-<style>`, style parmi les cinq palettes ;
 * - `acc-<nom>` et `bg-<nom>`, listes fermées.
 */
public object FormeDAvatar {
    public const val TEINTS: Int = 8
    public const val NUANCES_DE_CHEVEUX: Int = 4

    /** Le numéro de teint d'une clé, ou `null`. Bornes 1-8. */
    public fun teint(cle: String?): Int? {
        val reste = cle?.removePrefixOuNull("skin-") ?: return null
        return reste.toIntOrNull()?.takeIf { it in 1..TEINTS }
    }

    /** La coiffure d'une clé, ou `null`. */
    public fun cheveux(cle: String?): CoiffureDAvatar? {
        val reste = cle?.removePrefixOuNull("hair-") ?: return null
        val morceaux = reste.split("-")
        val forme = morceaux.firstOrNull()?.let(FormeDeCheveux::depuis) ?: return null
        return when (morceaux.size) {
            // Sans nuance : la première, comme sur le web.
            1 -> CoiffureDAvatar(forme, 1)
            2 -> {
                val suffixe = morceaux[1]
                if (!suffixe.startsWith("t")) return null
                val nuance = suffixe.drop(1).toIntOrNull() ?: return null
                if (nuance !in 1..NUANCES_DE_CHEVEUX) return null
                CoiffureDAvatar(forme, nuance)
            }
            else -> null
        }
    }

    /** Le style de tenue d'une clé, ou `null`. */
    public fun tenue(cle: String?): StyleDeTenue? =
        cle?.removePrefixOuNull("outfit-")?.let(StyleDeTenue::depuis)

    /** L'accessoire d'une clé, ou `null`. */
    public fun accessoire(cle: String?): AccessoireDAvatar? =
        cle?.removePrefixOuNull("acc-")?.let(AccessoireDAvatar::depuis)

    /** Le fond d'une clé, ou `null`. */
    public fun fond(cle: String?): FondDAvatar? =
        cle?.removePrefixOuNull("bg-")?.let(FondDAvatar::depuis)

    /**
     * TOUTES LES CLÉS QUE CETTE VERSION SAIT DESSINER.
     *
     * Elle sert à la barrière de vocabulaire et aux tests. Ce n'est PAS la
     * liste des pièces publiées — celle-là vit en base, et elle peut être plus
     * courte (une pièce non publiée) comme plus longue (une pièce dont la forme
     * n'est pas encore dessinée, qui laissera un trou et que la barrière
     * signale).
     */
    public val clesConnues: List<String>
        get() = buildList {
            addAll((1..TEINTS).map { "skin-$it" })
            FormeDeCheveux.entries.forEach { forme ->
                add("hair-${forme.code}")
                addAll((1..NUANCES_DE_CHEVEUX).map { "hair-${forme.code}-t$it" })
            }
            addAll(StyleDeTenue.entries.map { "outfit-${it.code}" })
            addAll(AccessoireDAvatar.entries.map { "acc-${it.code}" })
            addAll(FondDAvatar.entries.map { "bg-${it.code}" })
        }

    /**
     * Cette clé est-elle dessinée ? Pour griser une pièce que l'application ne
     * saurait pas montrer — et pour que les tests le disent avant la recette.
     */
    public fun estDessinee(cle: String): Boolean =
        teint(cle) != null || cheveux(cle) != null || tenue(cle) != null ||
            accessoire(cle) != null || fond(cle) != null
}

/** `removePrefix` qui dit non quand le préfixe n'y est pas. */
private fun String.removePrefixOuNull(prefixe: String): String? =
    if (startsWith(prefixe)) drop(prefixe.length) else null
