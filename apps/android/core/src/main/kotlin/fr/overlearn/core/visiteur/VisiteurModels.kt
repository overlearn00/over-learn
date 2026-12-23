package fr.overlearn.core.visiteur

import fr.overlearn.core.parent.LigneDeReglage
import fr.overlearn.core.parent.TexteTraduit
import fr.overlearn.core.parent.traduire
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.booleanOrNull

/**
 * CE QU'UN VISITEUR SANS COMPTE PEUT SAVOIR : l'inscription est-elle ouverte,
 * la démonstration est-elle ouverte. Le pendant de `lib/site.ts`.
 */
public data class ReglagesDuSite(
    val inscriptionOuverte: Boolean = false,
    val demoOuverte: Boolean = true,
) {
    public companion object {
        public const val CLE_INSCRIPTION: String = "public_signup_open"
        public const val CLE_DEMO: String = "demo_mode_enabled"

        /**
         * L'INSCRIPTION EST LE « ET » DE DEUX PORTES : notre réglage, et ce que
         * le serveur d'authentification accepte. [serveurAccepte] nul veut dire
         * « on n'a pas pu savoir » : une coupure n'est pas une décision de
         * produit, donc elle ne ferme rien. Un réglage ABSENT, lui, ferme.
         */
        public fun depuis(
            lignes: List<LigneDeReglage>,
            serveurAccepte: Boolean?,
        ): ReglagesDuSite {
            fun lire(cle: String, repli: Boolean): Boolean =
                (lignes.firstOrNull { it.key == cle }?.value as? JsonPrimitive)
                    ?.booleanOrNull ?: repli
            return ReglagesDuSite(
                inscriptionOuverte = lire(CLE_INSCRIPTION, false) && serveurAccepte != false,
                demoOuverte = lire(CLE_DEMO, true),
            )
        }
    }
}

/** Ce que `/auth/v1/settings` dit d'utile ici. */
@Serializable
public data class ReglagesDAuthentification(
    @SerialName("disable_signup") val inscriptionCoupee: Boolean = false,
)

/** Les deux textes légaux, par leur type en base et la clé de leur lien. */
public enum class TypeDeTexteLegal(public val code: String, public val cleDuLien: String) {
    CGU("terms", "legal.terms.link"),
    CONFIDENTIALITE("privacy", "legal.privacy.link"),
    ;

    public companion object {
        public fun depuis(code: String?): TypeDeTexteLegal? =
            entries.firstOrNull { it.code == code }
    }
}

/** Un morceau de texte légal : un intertitre ou un paragraphe. */
public data class BlocDeTexte(val texte: String, val titre: Boolean)

/** Un document légal publié, avec son corps. */
@Serializable
public data class TexteLegal(
    val version: String,
    val title: TexteTraduit? = null,
    val body: TexteTraduit? = null,
    @SerialName("published_at") val publieLe: String? = null,
) {
    public fun titre(langue: String): String = traduire(title, langue)

    /** Le rendu minimal du web (`renderBody`) : « ## » fait un intertitre. */
    public fun blocs(langue: String): List<BlocDeTexte> =
        traduire(body, langue).lines()
            .map { it.trim() }
            .filter { it.isNotEmpty() }
            .map { ligne ->
                when {
                    ligne.startsWith("## ") -> BlocDeTexte(ligne.removePrefix("## "), true)
                    ligne.startsWith("# ") -> BlocDeTexte(ligne.removePrefix("# "), true)
                    else -> BlocDeTexte(ligne.replace("**", ""), false)
                }
            }
}

/**
 * LE MOT DE PASSE, AVANT L'ENVOI. La règle vit chez GoTrue ; ceci évite un
 * aller-retour et le dit à côté du champ, comme le `minLength` du web.
 */
public object MotDePasse {
    public const val LONGUEUR_MINIMALE: Int = 10

    /** La clé du refus, ou `null`. [confirmation] nulle : il n'y a qu'un champ. */
    public fun cleDeRefus(motDePasse: String, confirmation: String? = null): String? = when {
        motDePasse.length < LONGUEUR_MINIMALE -> "auth.error.weakPassword"
        confirmation != null && confirmation != motDePasse -> "onboarding.pin.mismatch"
        else -> null
    }
}

/**
 * LES RETOURS VERS LE SITE, dans les liens envoyés par courriel. Le mot de passe
 * se choisit sur le site : l'application n'intercepte aucun lien. Sans adresse
 * de site configurée, `null` laisse GoTrue employer celle du projet.
 */
public object RetourVersLeSite {
    public fun nouveauMotDePasse(site: String): String? = retour(site, "/nouveau-mot-de-passe")

    public fun inscription(site: String): String? = retour(site, "/apres-connexion")

    private fun retour(site: String, suite: String): String? =
        site.trim().trimEnd('/').takeIf { it.isNotEmpty() }?.let { "$it/auth/callback?next=$suite" }
}

/** La question jouable de la démonstration : elle ne part jamais au serveur. */
public object QuestionDeDemo {
    public val CHOIX: List<String> = listOf("a", "b", "c")
    public const val JUSTE: String = "a"

    public fun cleDuChoix(choix: String): String = "site.sample.choice.$choix"

    public fun estJuste(choix: String?): Boolean = choix == JUSTE
}
