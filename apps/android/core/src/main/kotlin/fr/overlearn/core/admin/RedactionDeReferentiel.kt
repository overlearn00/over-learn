package fr.overlearn.core.admin

import fr.overlearn.core.parent.TexteTraduit
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/** Les champs des six fiches de référence. */
public object ChampsDeReferentiel {
    /** L'identifiant, seulement à la création : d'autres tables le citent. */
    public const val IDENTIFIANT: String = "identifier"
    public const val LIBELLE: String = "label"
    public const val LIBELLE_COURT: String = "short_label"
    public const val DESCRIPTION: String = "description"
    public const val ICONE: String = "icon_name"
    public const val RANG: String = "sort_order"
    public const val PROPOSE: String = "is_active"

    public const val GENRE: String = "rule_kind"
    public const val COMBIEN: String = "rule_count"
    public const val SANS_INDICE: String = "rule_without_hints"
    public const val MATIERE: String = "rule_subject"
    public const val TAUX: String = "rule_threshold"
    public const val MINIMUM: String = "rule_min_answers"

    public fun question(langue: LangueDEdition): String = "question_${langue.code}"
    public fun reponse(langue: LangueDEdition): String = "answer_${langue.code}"

    private const val COCHE = "1"

    /** Une case à cocher, dans un formulaire qui ne porte que du texte. */
    public fun coche(oui: Boolean): String = if (oui) COCHE else ""
}

public fun FormulaireDEquipe.estCoche(champ: String): Boolean = this[champ].isNotEmpty()

/** Un entier tapé, tronqué comme sur le site ; zéro si ce n'est pas un nombre. */
internal fun entier(saisie: String): Int =
    saisie.trim().toBigDecimalOrNull()?.toDouble()?.toInt() ?: 0

/**
 * DU FORMULAIRE À L'ÉCRITURE, POUR LES LISTES DE RÉFÉRENCE (lot A3) — port de
 * `updateSubjectAction`, `updateLevelAction`, `createThemeAction`,
 * `createBadgeAction`, `saveFaqItemAction` et de leurs sœurs.
 *
 * Comme pour les contenus : seules les erreurs de saisie sont dites ici, et un
 * champ traduisible garde toutes ses autres langues.
 */
public object RedactionDeReferentiel {
    private val FR = LangueDEdition.FRANCAIS
    private const val ICONE_PAR_DEFAUT = "star"

    /** Les rangs restent espacés : deux échanges ne renumérotent pas la liste. */
    private const val ECART = 10

    /** Le rang d'une nouvelle question : à la fin. */
    public fun rangSuivant(plusHaut: Int?): Int = (plusHaut ?: 0) + ECART

    // ------------------------------------------------------- remplir l'écran

    /** [fiche] à `null` : une création. */
    public fun formulaire(
        referentiel: Referentiel,
        fiche: FicheDeReferentiel?,
    ): FormulaireDEquipe {
        val creation = fiche == null
        val lue = fiche ?: FicheDeReferentiel()
        return FormulaireDEquipe(
            buildMap {
                if (creation && referentiel != Referentiel.QUESTION) {
                    put(ChampsDeReferentiel.IDENTIFIANT, "")
                }
                when (referentiel) {
                    Referentiel.MATIERE -> {
                        put(ChampsDeReferentiel.LIBELLE, FR.lire(lue.label))
                        put(ChampsDeReferentiel.LIBELLE_COURT, FR.lire(lue.libelleCourt))
                        put(ChampsDeReferentiel.RANG, lue.rang.toString())
                    }

                    Referentiel.THEME -> {
                        put(ChampsDeReferentiel.LIBELLE, FR.lire(lue.label))
                        put(ChampsDeReferentiel.DESCRIPTION, FR.lire(lue.description))
                        put(ChampsDeReferentiel.RANG, lue.rang.toString())
                    }

                    Referentiel.BADGE -> {
                        put(ChampsDeReferentiel.LIBELLE, FR.lire(lue.label))
                        put(ChampsDeReferentiel.DESCRIPTION, FR.lire(lue.description))
                        put(ChampsDeReferentiel.ICONE, lue.icone.orEmpty())
                        put(ChampsDeReferentiel.RANG, lue.rang.toString())
                        putAll(RegleDeBadge.champs(lue.rule, creation))
                    }

                    Referentiel.QUESTION -> LangueDEdition.entries.forEach { langue ->
                        put(ChampsDeReferentiel.question(langue), langue.lire(lue.question))
                        put(ChampsDeReferentiel.reponse(langue), langue.lire(lue.answer))
                    }

                    Referentiel.NIVEAU, Referentiel.AVATAR -> Unit
                }
                val seFerme = referentiel == Referentiel.MATIERE ||
                    referentiel == Referentiel.NIVEAU || referentiel == Referentiel.THEME
                // Un thème naît proposé : la case n'apparaît qu'ensuite.
                if (seFerme && !creation) {
                    put(ChampsDeReferentiel.PROPOSE, ChampsDeReferentiel.coche(lue.estPropose))
                }
            },
        )
    }

    // ------------------------------------------------------- lire la saisie

    /**
     * [actuel] est la ligne RELUE juste avant d'écrire, `null` à la création. [rang]
     * ne sert qu'à une nouvelle question.
     */
    public fun rediger(
        referentiel: Referentiel,
        formulaire: FormulaireDEquipe,
        actuel: FicheDeReferentiel?,
        rang: Int = 0,
    ): Redaction = reproche(referentiel, formulaire) ?: Redaction.Prete(
        JsonObject(
            buildMap {
                if (ChampsDeReferentiel.IDENTIFIANT in formulaire.valeurs) {
                    put(
                        referentiel.colonneId,
                        JsonPrimitive(formulaire[ChampsDeReferentiel.IDENTIFIANT].trim()),
                    )
                }
                if (ChampsDeReferentiel.LIBELLE in formulaire.valeurs) {
                    put("label", francais(actuel?.label, formulaire, ChampsDeReferentiel.LIBELLE))
                }
                if (ChampsDeReferentiel.RANG in formulaire.valeurs) {
                    put("sort_order", JsonPrimitive(entier(formulaire[ChampsDeReferentiel.RANG])))
                }
                if (ChampsDeReferentiel.PROPOSE in formulaire.valeurs) {
                    put(
                        "is_active",
                        JsonPrimitive(formulaire.estCoche(ChampsDeReferentiel.PROPOSE)),
                    )
                }
                when (referentiel) {
                    Referentiel.MATIERE -> put(
                        "short_label",
                        francais(
                            actuel?.libelleCourt, formulaire, ChampsDeReferentiel.LIBELLE_COURT,
                        ),
                    )
                    Referentiel.THEME, Referentiel.BADGE -> put(
                        "description",
                        francais(actuel?.description, formulaire, ChampsDeReferentiel.DESCRIPTION),
                    )
                    Referentiel.QUESTION -> {
                        put("question", bilingue(actuel?.question, formulaire) {
                            ChampsDeReferentiel.question(it)
                        })
                        put("answer", bilingue(actuel?.answer, formulaire) {
                            ChampsDeReferentiel.reponse(it)
                        })
                        if (actuel == null) put("sort_order", JsonPrimitive(rang))
                    }
                    Referentiel.NIVEAU, Referentiel.AVATAR -> Unit
                }
                if (referentiel == Referentiel.BADGE) putAll(badge(formulaire, actuel == null))
            },
        ),
    )

    private fun reproche(
        referentiel: Referentiel,
        formulaire: FormulaireDEquipe,
    ): Redaction.Refusee? {
        formulaire.valeurs[ChampsDeReferentiel.IDENTIFIANT]?.let { identifiant ->
            if (!RedactionDeContenu.slugValide(identifiant.trim())) {
                return Redaction.Refusee(
                    "admin.error.slug", listOf(ChampsDeReferentiel.IDENTIFIANT),
                )
            }
        }
        val exiges = when (referentiel) {
            Referentiel.MATIERE, Referentiel.THEME -> listOf(ChampsDeReferentiel.LIBELLE)
            Referentiel.BADGE ->
                listOf(ChampsDeReferentiel.LIBELLE, ChampsDeReferentiel.DESCRIPTION)
            Referentiel.QUESTION ->
                listOf(ChampsDeReferentiel.question(FR), ChampsDeReferentiel.reponse(FR))
            Referentiel.NIVEAU, Referentiel.AVATAR -> emptyList()
        }
        val manquants = exiges.filter { formulaire[it].isBlank() }
        if (manquants.isNotEmpty()) return Redaction.Refusee("admin.error.frRequired", manquants)

        val maitrise = formulaire[ChampsDeReferentiel.GENRE] == GenreDeRegle.MAITRISE.code
        return if (maitrise && formulaire[ChampsDeReferentiel.MATIERE].isBlank()) {
            Redaction.Refusee("common.required", listOf(ChampsDeReferentiel.MATIERE))
        } else {
            null
        }
    }

    /** L'icône et la condition d'un badge. */
    private fun badge(formulaire: FormulaireDEquipe, creation: Boolean): Map<String, JsonElement> =
        buildMap {
            val icone = formulaire[ChampsDeReferentiel.ICONE].trim()
            when {
                icone.isNotEmpty() -> put("icon_name", JsonPrimitive(icone))
                creation -> put("icon_name", JsonPrimitive(ICONE_PAR_DEFAUT))
            }
            GenreDeRegle.depuis(formulaire[ChampsDeReferentiel.GENRE])?.let {
                put("rule", RegleDeBadge.ecrire(it, formulaire))
            }
        }

    /**
     * Le français d'un champ traduisible, les autres langues gardées.
     *
     * VIDÉ, LE CHAMP ENTIER EST RETIRÉ. Un libellé court ou une description sans
     * français est refusé par la base, même s'il reste de l'anglais, et ce qu'on
     * demande en le vidant est de revenir au libellé complet.
     */
    private fun francais(
        existant: TexteTraduit?,
        formulaire: FormulaireDEquipe,
        champ: String,
    ): JsonElement {
        val texte = FR.ecrire(existant, formulaire[champ])
        return if (FR.lire(texte).isEmpty()) JsonNull else enJson(texte)
    }

    private fun bilingue(
        existant: TexteTraduit?,
        formulaire: FormulaireDEquipe,
        champ: (LangueDEdition) -> String,
    ): JsonElement = enJson(
        LangueDEdition.entries.fold(existant.orEmpty()) { texte, langue ->
            langue.ecrire(texte, formulaire[champ(langue)])
        },
    )

    private fun enJson(texte: TexteTraduit): JsonObject =
        JsonObject(texte.mapValues { (_, valeur) -> JsonPrimitive(valeur) })
}
