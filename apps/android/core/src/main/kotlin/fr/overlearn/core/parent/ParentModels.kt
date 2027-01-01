package fr.overlearn.core.parent

import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.admin.RoleDEquipe
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * CE QUE LA BASE DIT, ET RIEN DE PLUS.
 *
 * Chaque type de ce fichier est la forme EXACTE d'un `jsonb` rendu par une
 * fonction SQL, ou d'une ligne lue par PostgREST. Aucune propriété calculée qui
 * déciderait quelque chose : `peutAjouterUnEnfant` n'est pas
 * `nombreDEnfants < maximum` écrit en Kotlin, c'est le champ `can_add_child`
 * que `account_state()` a rempli. La différence n'est pas théorique — la limite
 * vit dans `app_settings`, un trigger la tient (OL002), et trois clients qui la
 * recalculeraient finiraient par être trois limites.
 *
 * Les champs traduisibles arrivent en JSONB par langue (`{"fr": "…"}`) : ils
 * sont décodés en dictionnaire et résolus par [traduire], avec le repli
 * français obligatoire du produit. Jamais le code brut à l'écran si une
 * étiquette existe.
 *
 * `ignoreUnknownKeys` est posé sur le décodeur du client, pas ici : la base
 * rend des champs que l'application n'affiche pas (les prix, par exemple), et
 * ce qui n'est pas lu ne peut pas être affiché par distraction.
 */
public typealias TexteTraduit = Map<String, String>

/** Le texte d'une langue, avec le repli français, puis la valeur de secours. */
public fun traduire(texte: TexteTraduit?, langue: String, defaut: String = ""): String {
    if (texte == null) return defaut
    texte[langue]?.takeIf { it.isNotEmpty() }?.let { return it }
    texte["fr"]?.takeIf { it.isNotEmpty() }?.let { return it }
    return defaut
}

/**
 * `account_state()` — ce que l'interface doit savoir pour CHOISIR l'écran.
 *
 * C'est la seule lecture dont dépend l'aiguillage, et l'ordre de cet aiguillage
 * est écrit une fois dans [RouteParent] : le reproduire dans chaque écran
 * serait le reproduire faux une fois.
 */
@Serializable
public data class EtatDuCompte(
    @SerialName("display_name") val nomAffiche: String? = null,
    val locale: String? = "fr",
    val timezone: String? = "Europe/Paris",
    @SerialName("is_test_account") val estUnCompteDeTest: Boolean = false,
    @SerialName("needs_consent") val consentementRequis: Boolean = false,
    @SerialName("terms_version") val versionDesCgu: String? = null,
    @SerialName("privacy_version") val versionDeLaConfidentialite: String? = null,
    @SerialName("needs_pin") val codeParentalRequis: Boolean = false,
    @SerialName("children_count") val nombreDEnfants: Int = 0,
    @SerialName("max_children") val enfantsAuMaximum: Int = 2,
    @SerialName("can_add_child") val peutAjouterUnEnfant: Boolean = true,
    @SerialName("staff_role") val roleDEquipe: String? = null,
    @SerialName("staff_needs_mfa") val equipeSansSecondFacteur: Boolean = false,
) {
    /** Le rôle d'équipe, ou `null` pour un parent et pour un rôle inconnu d'ici. */
    public val role: RoleDEquipe? get() = RoleDEquipe.depuis(roleDEquipe)

    public val langueDuCompte: String get() = locale?.takeIf { it.isNotEmpty() } ?: "fr"
}

/**
 * Un profil enfant, tel que `children_for_device()` et `child_for_device(id)`
 * le rendent.
 *
 * Ces deux fonctions portent le filtre `parent_id = auth.uid()` DANS LEUR
 * CORPS, et c'est pour cela que l'application ne l'écrit pas : `children` avait
 * une seconde politique de lecture, retirée depuis (ADR 0097), qui laissait un
 * compte d'équipe lire tous les enfants du produit. Un compte à la fois famille et
 * équipe — celui d'Ibrahima, celui d'Aïda — se voyait installer en mode enfant
 * sur le profil d'un inconnu (ADR 0055). Recopier le filtre ici serait la
 * cinquième recopie, donc la cinquième occasion de l'oublier.
 */
@Serializable
public data class ProfilEnfant(
    val id: String,
    @SerialName("first_name") val prenom: String,
    @SerialName("level_code") val codeDeNiveau: String,
    @SerialName("level_label") val etiquetteDeNiveau: TexteTraduit? = null,
    /**
     * LE CHOIX DE L'ENFANT, tel qu'il est stocké — `null` s'il n'a rien composé.
     *
     * `{catégorie: clé de pièce}`, et c'est exactement la forme de
     * [ChoixDAvatar], qui sert déjà à l'éditeur d'avatar. Le `jsonb` rendu est
     * `nullif(c.avatar, '{}')` : un enfant sans avatar reçoit un `null` JSON,
     * jamais un objet vide, jamais une clé absente. Les trois se décodent
     * différemment, et le pgTAP du lot J vérifie lequel arrive
     * (`jsonb_typeof(e -> 'avatar') = 'null'`).
     */
    val avatar: ChoixDAvatar? = null,
    /**
     * LA TABLE DES FORMES DES PIÈCES PORTÉES : `clé de pièce -> clé de forme`.
     *
     * C'EST BIEN LA CLÉ DE PIÈCE QUI INDEXE, et non la catégorie. La base rend
     * `jsonb_object_agg(ai.key, ai.shape_key)`, donc
     * `{"teint-4": "skin-4", "cheveux-longs-brun": "hair-long-t2"}` : les deux
     * noms d'une même pièce DIFFÈRENT, et c'est le piège que le pgTAP de J
     * nomme (`tenue-simple` se dessine `outfit-classique`). Un décodeur qui
     * supposerait `{"skin": "skin-4"}` compilerait, passerait des tests écrits
     * sur la même supposition, et ne dessinerait rien.
     *
     * RESTREINTE AUX PIÈCES PUBLIÉES, par la base. Aïda peut repasser en
     * brouillon une pièce que des enfants portent déjà — la migration
     * `20261108090400_avatar_charte_v2.sql` l'a fait : la pièce sort alors de
     * cette table alors qu'elle reste dans [avatar]. La catégorie se dessine
     * vide, le reste de l'avatar s'affiche. Relire `avatar_items` ici pour
     * « réparer » ce trou refairait en Kotlin le filtre que J a descendu en
     * base, et coûterait un second appel par carte.
     *
     * `null` quand aucune pièce portée n'est publiée — jamais `{}`, pour que
     * les deux clés du couple se lisent de la même façon.
     */
    @SerialName("avatar_shapes") val formesDeLAvatar: Map<String, String>? = null,
) {
    public fun niveau(langue: String): String =
        traduire(etiquetteDeNiveau, langue, defaut = codeDeNiveau)

    /**
     * Les formes à passer au dessinateur. `null` et `{}` valent la même chose
     * pour lui : il ne trouvera aucune pièce et retombera sur ses défauts.
     *
     * Ce n'est pas une règle : c'est une commodité d'appel, pour que deux
     * écrans n'écrivent pas deux fois `?: emptyMap()` — et qu'aucun des deux
     * ne l'oublie.
     */
    public val formesADessiner: Map<String, String> get() = formesDeLAvatar ?: emptyMap()
}

/**
 * Une ligne de `school_levels`. [actif] est faux pour un niveau fermé : il n'est
 * plus proposé, sauf à l'enfant qui le porte déjà (voir `niveauxProposes`).
 */
@Serializable
public data class NiveauScolaire(
    val code: String,
    val label: TexteTraduit? = null,
    @SerialName("is_active") val actif: Boolean = true,
) {
    public fun nom(langue: String): String = traduire(label, langue, defaut = code)
}

/** Une ligne de `languages`. */
@Serializable
public data class LangueDeLApplication(
    val code: String,
    val label: TexteTraduit? = null,
) {
    public fun nom(langue: String): String = traduire(label, langue, defaut = code)
}

/** Une ligne de `legal_documents` : le titre d'un texte à lire avant d'accepter. */
@Serializable
public data class DocumentLegal(
    @SerialName("doc_type") val type: String,
    val version: String,
    val title: TexteTraduit? = null,
) {
    public fun titre(langue: String): String = traduire(title, langue)
}

/**
 * `parent_pin_state()` — de quoi expliquer un refus sans le deviner.
 *
 * `ageDeLaConnexionEnSecondes` est l'âge de la connexion PAR MOT DE PASSE,
 * mesuré par la base sur l'horloge réelle (ADR 0005 : ce n'est pas une donnée
 * métier, et un compte de test ne doit pas pouvoir rajeunir sa connexion).
 *
 * LA BASE NE REND PAS DE « peut réinitialiser » : elle rend l'ÂGE, et la
 * comparaison aux trois cents secondes se fait ici, comme sur le web et sur
 * iOS. Elle ne décide rien — elle choisit seulement QUEL ÉCRAN montrer, celui
 * qui remplace le code ou celui qui propose de se reconnecter. Le refus, lui,
 * reste celui de la base : `reset_parent_pin` relit l'âge dans le jeton signé
 * et lève OL004. Un client qui mentirait ici n'obtiendrait qu'un écran et un
 * refus.
 */
@Serializable
public data class EtatDuCodeParental(
    @SerialName("has_pin") val codeChoisi: Boolean = true,
    @SerialName("failed_count") val essaisRates: Int = 0,
    @SerialName("locked_until") val bloqueJusqua: String? = null,
    @SerialName("login_age_seconds") val ageDeLaConnexionEnSecondes: Int? = null,
) {
    public val connexionFraiche: Boolean
        get() = (ageDeLaConnexionEnSecondes ?: Int.MAX_VALUE) <= FRAICHEUR_EN_SECONDES

    public companion object {
        /** Le même délai que `require_fresh_login(300)`, côté écran seulement. */
        public const val FRAICHEUR_EN_SECONDES: Int = 300
    }
}

/**
 * `access_state()` — l'abonnement, en LECTURE SEULE sur Android.
 *
 * Aucun prix, aucun bouton d'achat, aucune facturation Play : la vente est la
 * phase A8, et un abonnement vendu dans une application Android ne passe pas
 * par Stripe Checkout. Les champs de prix d'`access_state` ne sont donc pas
 * décodés.
 */
@Serializable
public data class EtatDAcces(
    @SerialName("has_access") val accesOuvert: Boolean = false,
    val status: String = "none",
    @SerialName("current_period_end") val finDeLaPeriode: String? = null,
    @SerialName("cancel_at") val resiliationLe: String? = null,
    @SerialName("trial_ends_at") val finDeLEssai: String? = null,
    @SerialName("max_children") val enfantsAuMaximum: Int = 2,
) {
    /**
     * La clé du libellé d'état. Les six états de la base ont leur texte
     * (`billing.status.active`, `.canceled`, `.incomplete`, `.none`,
     * `.past_due`, `.trialing`) ; un état inconnu rendrait une clé sans texte,
     * d'où le repli sur « aucun abonnement » plutôt qu'une clé crue à l'écran.
     */
    public val cleDuStatut: String
        get() = if (status in STATUTS_CONNUS) "billing.status.$status" else "billing.status.none"

    /** Les phrases datées de l'abonnement, dans l'ordre du web : clé, puis date ISO. */
    public val datesAAfficher: List<Pair<String, String>>
        get() = listOfNotNull(
            finDeLEssai?.let { "billing.trial.until" to it },
            finDeLaPeriode?.let {
                val cle =
                    if (status == "canceled") "billing.period.end.canceled" else "billing.period.end"
                cle to it
            },
        )

    public companion object {
        public val STATUTS_CONNUS: Set<String> =
            setOf("active", "canceled", "incomplete", "none", "past_due", "trialing")
    }
}

/**
 * LE PIÈGE LE PLUS GRAVE DU PORTAGE, RENDU IMPOSSIBLE À OUBLIER.
 *
 * `verify_parent_pin`, `set_parent_pin`, `delete_child` et `delete_account`
 * rendent un STATUT et ne lèvent PAS d'exception sur un code faux. La raison
 * est mécanique et a déjà coûté deux correctifs au projet : une exception
 * annule la transaction, donc l'échec que `verify_parent_pin` vient de
 * compter. Le compteur resterait à zéro, le verrou de quinze minutes ne
 * tomberait jamais, et les 10 000 codes seraient essayables.
 *
 * Conséquence pour Kotlin : un appel qui RÉUSSIT peut très bien signifier
 * « code refusé ». Un code qui regarderait seulement « est-ce que l'appel a
 * levé ? » ouvrirait l'espace parent sur un mauvais code. Ce type existe pour
 * que la valeur de retour ne puisse pas être ignorée : les fonctions de la
 * passerelle rendent un [VerdictDuCode], pas un `Unit`.
 *
 * Les statuts de la base ne sont pas tous orthographiés pareil (`wrong` pour
 * `verify_parent_pin`, `wrong_current_pin` pour `set_parent_pin`, `wrong_pin`
 * pour les deux suppressions) : [depuisLeStatut] les ramène tous aux trois cas
 * réels, et TOUT CE QUI N'EST PAS RECONNU est traité comme un refus. Un statut
 * inconnu qui passerait pour un succès est précisément la faute à ne pas
 * commettre.
 */
public enum class VerdictDuCode {
    OK,
    FAUX,
    BLOQUE,
    ;

    /**
     * La clé `ui_strings` du message, ou `null` quand c'est un succès.
     *
     * [BLOQUE] emploie `error.OL001` — la MÊME phrase que le refus levé quand
     * le verrou était déjà actif. C'est voulu : c'est la même situation, vue
     * une tentative plus tôt, et le web dit déjà exactement cela. Aucun libellé
     * neuf pour une chose déjà dite.
     */
    public val cleDErreur: String?
        get() = when (this) {
            OK -> null
            FAUX -> "pin.gate.wrong"
            BLOQUE -> "error.OL001"
        }

    public companion object {
        public fun depuisLeStatut(statut: String?): VerdictDuCode = when (statut) {
            "ok" -> OK
            "locked" -> BLOQUE
            else -> FAUX
        }
    }
}
