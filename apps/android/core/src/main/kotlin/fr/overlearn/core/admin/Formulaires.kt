package fr.overlearn.core.admin

import fr.overlearn.core.parent.TexteTraduit

/**
 * LES BRIQUES DE FORMULAIRE ET DE LISTE DES LOTS A2 À A5 — port de
 * `lib/form-state.ts`, de l'édition par langue et des plafonds de `lib/admin.ts`.
 * Le jumeau iOS est `StaffForm.swift`.
 */

/**
 * L'ÉTAT D'UN FORMULAIRE, QUI GARDE LA SAISIE APRÈS UN REFUS.
 *
 * [refuser] ne touche pas aux valeurs : perdre vingt minutes de rédaction parce
 * qu'un champ manquait est le défaut que la phase F du site a corrigé. Un secret
 * n'a rien à faire ici.
 */
public data class FormulaireDEquipe(
    val valeurs: Map<String, String> = emptyMap(),
    private val enregistrees: Map<String, String> = valeurs,
    val cleDuMessage: String? = null,
    /** La clé du reproche de chaque champ en cause. */
    val reproches: Map<String, String> = emptyMap(),
    /**
     * Change à chaque refus : l'écran remonte jusqu'au message, même quand la
     * phrase est identique deux fois de suite.
     */
    val revision: Int = 0,
) {
    public operator fun get(champ: String): String = valeurs[champ].orEmpty()

    /** Corriger un champ efface SON reproche, pas ceux des autres. */
    public fun avec(champ: String, valeur: String): FormulaireDEquipe =
        copy(valeurs = valeurs + (champ to valeur), reproches = reproches - champ)

    /** Des modifications seraient perdues en quittant l'écran. */
    public val estModifie: Boolean get() = valeurs != enregistrees

    public fun refuser(cle: String, champs: Map<String, String> = emptyMap()): FormulaireDEquipe =
        copy(cleDuMessage = cle, reproches = champs, revision = revision + 1)

    public fun accepter(): FormulaireDEquipe =
        copy(cleDuMessage = null, reproches = emptyMap(), enregistrees = valeurs)

    /** Un seul champ vient d'être enregistré : les autres restent à enregistrer. */
    public fun accepter(champ: String): FormulaireDEquipe = copy(
        cleDuMessage = null,
        reproches = reproches - champ,
        enregistrees = enregistrees + (champ to this[champ]),
    )

    public fun estModifie(champ: String): Boolean = valeurs[champ] != enregistrees[champ]

    /**
     * Reporte sur ce formulaire, relu en base, les seuls champs que la personne
     * avait changés dans [ancien]. Les autres gardent ce que la base vient de
     * rendre : un collègue a pu passer entre-temps.
     */
    public fun reprendre(ancien: FormulaireDEquipe): FormulaireDEquipe = copy(
        valeurs = valeurs + ancien.valeurs.filter { (champ, valeur) ->
            champ in valeurs && valeur != ancien.enregistrees[champ]
        },
    )

    /** Revenir à ce qui est enregistré. */
    public fun annuler(): FormulaireDEquipe = FormulaireDEquipe(enregistrees)

    /**
     * Change des champs de nom, la saisie et ses reproches avec eux. Un champ dont
     * la nouvelle place est `null` disparaît ; un champ absent de [places] reste.
     */
    public fun deplacer(places: Map<String, String?>): FormulaireDEquipe {
        fun suivre(ici: Map<String, String>): Map<String, String> = buildMap {
            for ((champ, valeur) in ici) {
                val place = if (champ in places) places[champ] else champ
                if (place != null) put(place, valeur)
            }
        }
        return copy(
            valeurs = suivre(valeurs),
            enregistrees = suivre(enregistrees),
            reproches = suivre(reproches),
        )
    }
}

/** Les deux langues d'édition du site (`EDIT_LANGS`). */
public enum class LangueDEdition(public val code: String, public val cle: String) {
    FRANCAIS("fr", "admin.lang.fr"),
    ANGLAIS("en", "admin.lang.en"),
    ;

    /** Le français est la langue de repli de tout le produit : il est exigé. */
    public val exigee: Boolean get() = this == FRANCAIS

    public fun lire(texte: TexteTraduit?): String = texte?.get(code).orEmpty()

    /**
     * Réécrit UNE langue en gardant les autres. Vidée, elle est RETIRÉE : la
     * cascade de repli voit alors un trou et sert le français, au lieu
     * d'afficher un blanc.
     */
    public fun ecrire(texte: TexteTraduit?, valeur: String): TexteTraduit {
        val reste = texte.orEmpty() - code
        return valeur.trim().let { if (it.isEmpty()) reste else reste + (code to it) }
    }
}

/**
 * UNE LISTE DE L'ADMINISTRATION : table, colonnes, filtres, ordre, plafond.
 *
 * Le site ne pagine pas : il plafonne, et invite à affiner les filtres quand le
 * plafond est atteint. Les plafonds sont les siens.
 */
public data class RequeteDeListe(
    val table: String,
    val colonnes: List<String>,
    val filtres: Map<String, String> = emptyMap(),
    val ordre: String = "updated_at",
    val croissant: Boolean = false,
    val plafond: Int = PLAFOND_CONTENU,
    /** La colonne qui départage, croissante : deux rangs égaux gardent leur ordre. */
    val puis: String? = null,
    val recherche: RechercheDeListe? = null,
    /** Le nombre de lignes déjà lues, pour une lecture par tranches. */
    val depart: Int = 0,
) {
    /** Le plafond est atteint : il y en a peut-être d'autres. */
    public fun estTronquee(montrees: Int): Boolean = montrees >= plafond

    public companion object {
        /** `listAdminExercises` et ses sœurs. */
        public const val PLAFOND_CONTENU: Int = 200

        /** `listAuditLog`, page du journal. */
        public const val PLAFOND_JOURNAL: Int = 100

        /** `searchUiStrings`. */
        public const val PLAFOND_LIBELLES: Int = 60
    }
}

/**
 * UNE RECHERCHE DANS PLUSIEURS COLONNES : le `or(...)` de PostgREST.
 *
 * Le motif est entre guillemets. Sans eux, une virgule ou une parenthèse tapée par
 * l'équipe couperait la condition en deux, et la recherche serait refusée.
 */
public data class RechercheDeListe(val colonnes: List<String>, val texte: String) {
    public val condition: String
        get() {
            val motif = texte.replace("\\", "\\\\").replace("\"", "\\\"")
            return colonnes.joinToString(",", "(", ")") { "$it.ilike.\"%$motif%\"" }
        }
}

/**
 * TOUTES LES LIGNES, TRANCHE PAR TRANCHE.
 *
 * PostgREST coupe toute réponse à mille lignes sans le dire, et une langue compte
 * plus de mille textes. On lit donc jusqu'à une tranche vide : une tranche courte
 * ne prouve rien, le serveur a pu la couper lui-même.
 */
public inline fun <T> toutesLesLignes(
    requete: RequeteDeListe,
    lire: (RequeteDeListe) -> List<T>,
): List<T> {
    val lues = mutableListOf<T>()
    do {
        val tranche = lire(requete.copy(depart = lues.size))
        lues += tranche
    } while (tranche.isNotEmpty())
    return lues
}

/** Les trois filtres des listes de contenu, « Tous » valant `null`. */
public data class FiltresDeContenu(
    val statut: StatutDeContenu? = null,
    val matiere: String? = null,
    val niveau: String? = null,
) {
    public val colonnes: Map<String, String>
        get() = buildMap {
            statut?.let { put("status", it.code) }
            matiere?.let { put("subject_code", it) }
            niveau?.let { put("level_code", it) }
        }
}
