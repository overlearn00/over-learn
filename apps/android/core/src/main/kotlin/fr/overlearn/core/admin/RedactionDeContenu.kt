package fr.overlearn.core.admin

import fr.overlearn.core.enfant.ChoixDeReponse
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.EntreeDeBibliotheque
import fr.overlearn.core.enfant.PageDeRessource
import fr.overlearn.core.enfant.QuestionDExercice
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.core.enfant.TypeDeRessource
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.applyTypography
import fr.overlearn.core.parent.TexteTraduit
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/** Les champs des trois formulaires. Mêmes noms que sur le site. */
public object ChampsDeContenu {
    public const val TYPE: String = "type"
    public const val MATIERE: String = "subject_code"
    public const val NIVEAU: String = "level_code"
    public const val TEXTE_LIE: String = "text_id"
    public const val THEME: String = "theme_slug"
    public const val IMAGE: String = "media_id"
    public const val SLUG: String = "slug"
    public const val CONSIGNE: String = "prompt"
    public const val EXPLICATION: String = "explanation"
    public const val BONNE_REPONSE: String = "correct"
    public const val TITRE: String = "heading"
    public const val CORPS: String = "body"
    public const val RESUME: String = "summary"
    public const val PUBLIER_LE: String = "publish_at"

    /** Une proposition, comptée à partir de zéro. */
    public fun choix(position: Int): String = "choice_$position"

    /** Une section, comptée à partir de un, comme à l'écran. */
    public fun titreDeSection(numero: Int): String = "section_heading_$numero"
    public fun corpsDeSection(numero: Int): String = "section_body_$numero"
    public fun genreDeSection(numero: Int): String = "section_kind_$numero"
}

/** Ce que donne un formulaire : une écriture prête, ou un refus et ses champs. */
public sealed interface Redaction {
    public data class Prete(val valeurs: JsonObject) : Redaction
    public data class Refusee(val cle: String, val champs: List<String>) : Redaction
}

/**
 * DU FORMULAIRE À L'ÉCRITURE (lot A2) — port de `createExerciseAction`,
 * `updateExerciseAction` et de leurs sœurs.
 *
 * Seules les erreurs de SAISIE sont dites ici : une case mal remplie. Le droit de
 * publier, la légalité d'une transition, ce qu'il faut pour être complet : tout
 * cela vit en base, et son refus remonte traduit.
 *
 * UN CHAMP ABSENT N'EST PAS UN CHAMP VIDE. Le formulaire ne porte que les champs
 * que l'écran montre, et une clé absente n'est jamais écrite : traduire un titre
 * ne peut donc effacer ni l'image, ni la date, ni la bonne réponse.
 */
public object RedactionDeContenu {

    /** Minuscules, chiffres et tirets : le slug entre dans l'adresse de la page. */
    private val SLUG = Regex("[a-z0-9]+(?:-[a-z0-9]+)*")

    public fun slugValide(slug: String): Boolean = SLUG.matches(slug)

    // ------------------------------------------------------- remplir l'écran

    /** Un nouveau contenu : les premières valeurs des listes, le reste vide. */
    public fun nouveau(
        entite: EntiteDeContenu,
        references: ReferencesDeContenu,
    ): FormulaireDEquipe {
        val rangement = FicheDeContenu(
            id = "",
            type = TypeDExercice.REFORMULATION.code,
            matiere = references.matieres.firstOrNull()?.valeur.orEmpty(),
            niveau = references.niveaux.firstOrNull { it.estOuvert }?.valeur
                ?: references.niveaux.firstOrNull()?.valeur.orEmpty(),
            theme = references.themes.firstOrNull()?.valeur,
            status = StatutDeContenu.BROUILLON.code,
        )
        return FormulaireDEquipe(
            valeurs(
                entite = entite,
                fiche = rangement,
                langue = LangueDEdition.FRANCAIS,
                creation = true,
                typeModifiable = true,
                bonneReponse = null,
                fuseau = null,
            ),
        )
    }

    /** Un contenu existant, dans une langue. */
    public fun modifier(
        entite: EntiteDeContenu,
        fiche: FicheDeContenu,
        langue: LangueDEdition,
        typeModifiable: Boolean,
        bonneReponse: String?,
        fuseau: String?,
    ): FormulaireDEquipe = FormulaireDEquipe(
        valeurs(entite, fiche, langue, creation = false, typeModifiable, bonneReponse, fuseau),
    )

    private fun valeurs(
        entite: EntiteDeContenu,
        fiche: FicheDeContenu,
        langue: LangueDEdition,
        creation: Boolean,
        typeModifiable: Boolean,
        bonneReponse: String?,
        fuseau: String?,
    ): Map<String, String> = buildMap {
        val francais = langue.exigee
        // Le rangement d'une leçon ne se corrige pas après sa création : le site
        // ne l'offre pas.
        val rangement = creation || (francais && entite != EntiteDeContenu.LECON)
        val slugModifiable = entite != EntiteDeContenu.EXERCICE && rangement &&
            (creation || fiche.statut == StatutDeContenu.BROUILLON)

        if (slugModifiable) put(ChampsDeContenu.SLUG, fiche.slug.orEmpty())
        if (rangement) {
            put(ChampsDeContenu.MATIERE, fiche.matiere)
            put(ChampsDeContenu.NIVEAU, fiche.niveau)
        }

        when (entite) {
            EntiteDeContenu.EXERCICE -> {
                val corps = ContenuDExercice.lire(fiche.content, langue) ?: ContenuDExercice()
                val reference = ContenuDExercice.lire(fiche.content, LangueDEdition.FRANCAIS)
                    ?.choix.orEmpty()
                if (rangement) {
                    if (typeModifiable) put(ChampsDeContenu.TYPE, fiche.type.orEmpty())
                    put(ChampsDeContenu.TEXTE_LIE, fiche.texteLie.orEmpty())
                    // Une réponse que la base n'a pas rendue reste à choisir : en
                    // présélectionner une la changerait en silence.
                    val position =
                        if (creation) 0 else reference.indexOfFirst { it.id == bonneReponse }
                    put(
                        ChampsDeContenu.BONNE_REPONSE,
                        ContenuDExercice.IDENTIFIANTS.getOrNull(position).orEmpty(),
                    )
                }
                put(ChampsDeContenu.CONSIGNE, corps.consigne)
                put(ChampsDeContenu.EXPLICATION, corps.explication)
                // Une traduction n'offre que les propositions du français, et
                // chacune se retrouve par son identifiant.
                val positions =
                    if (francais) ContenuDExercice.emplacements(reference.size) else reference.size
                repeat(positions) { position ->
                    val id = reference.getOrNull(position)?.id
                    put(
                        ChampsDeContenu.choix(position),
                        corps.choix.firstOrNull { it.id == id }?.libelle.orEmpty(),
                    )
                }
            }

            EntiteDeContenu.TEXTE -> {
                if (rangement) put(ChampsDeContenu.THEME, fiche.theme.orEmpty())
                if (rangement && !creation) put(ChampsDeContenu.IMAGE, fiche.image.orEmpty())
                put(ChampsDeContenu.TITRE, langue.lire(fiche.title))
                put(ChampsDeContenu.CORPS, langue.lire(fiche.body))
            }

            else -> {
                val corps = ContenuDeLecon.lire(fiche.content, langue) ?: ContenuDeLecon()
                put(ChampsDeContenu.TITRE, langue.lire(fiche.title))
                put(ChampsDeContenu.RESUME, corps.resume)
                for (numero in 1..ContenuDeLecon.MAXIMUM) {
                    val section = corps.sections.getOrNull(numero - 1) ?: SectionDeLecon()
                    put(ChampsDeContenu.titreDeSection(numero), section.titre)
                    put(ChampsDeContenu.corpsDeSection(numero), section.corps)
                    put(ChampsDeContenu.genreDeSection(numero), section.genre.orEmpty())
                }
            }
        }

        // Une décision de calendrier, pas un texte : à la modification, en
        // français. Un contenu naît en brouillon, sans date.
        if (!creation && francais) {
            put(
                ChampsDeContenu.PUBLIER_LE,
                DateDeMiseEnLigne.versLeChamp(fiche.publierLe, fuseau),
            )
        }
    }

    // ------------------------------------------------------- lire la saisie

    /** Une place par identifiant ; celle qui n'est pas à l'écran est vide. */
    public fun libelles(formulaire: FormulaireDEquipe): List<String> =
        ContenuDExercice.IDENTIFIANTS.indices.map { formulaire[ChampsDeContenu.choix(it)] }

    /**
     * Où va chaque proposition quand le français se tasse, `null` si elle est
     * retirée. Sert à déplacer une traduction encore en cours de saisie : sans
     * cela, « Three » se poserait sur la quatrième proposition.
     */
    public fun tassement(francais: FormulaireDEquipe): Map<String, String?> {
        var rang = 0
        return libelles(francais).withIndex().associate { (position, libelle) ->
            ChampsDeContenu.choix(position) to
                if (libelle.isBlank()) null else ChampsDeContenu.choix(rang++)
        }
    }

    /** Tous les emplacements, trous compris : les numéros de l'écran tiennent. */
    public fun sections(formulaire: FormulaireDEquipe): List<SectionDeLecon> =
        (1..ContenuDeLecon.MAXIMUM).map { numero ->
            SectionDeLecon(
                titre = formulaire[ChampsDeContenu.titreDeSection(numero)],
                corps = formulaire[ChampsDeContenu.corpsDeSection(numero)],
                genre = formulaire[ChampsDeContenu.genreDeSection(numero)]
                    .takeIf { it in ContenuDeLecon.GENRES },
            )
        }

    /**
     * L'écriture d'un formulaire.
     *
     * [actuel] est la ligne RELUE juste avant d'écrire, ou `null` à la création :
     * c'est d'elle que viennent les autres langues, pas de ce qui a été chargé il
     * y a vingt minutes.
     */
    public fun rediger(
        entite: EntiteDeContenu,
        formulaire: FormulaireDEquipe,
        langue: LangueDEdition,
        actuel: FicheDeContenu?,
        fuseau: String?,
    ): Redaction {
        val date = DateDeMiseEnLigne.lire(formulaire.valeurs[ChampsDeContenu.PUBLIER_LE], fuseau)
        if (date == DateDeMiseEnLigne.Invalide) {
            return refus("admin.error.publishAt", ChampsDeContenu.PUBLIER_LE)
        }
        // À la création, le site regarde le slug d'abord ; ensuite, après le reste.
        val premier = if (actuel == null) {
            reprocheDuSlug(formulaire, null) ?: reproche(entite, formulaire, langue, null)
        } else {
            reproche(entite, formulaire, langue, actuel) ?: reprocheDuSlug(formulaire, actuel)
        }
        if (premier != null) return premier

        val valeurs: Map<String, JsonElement> = buildMap {
            putAll(rangement(formulaire, actuel))
            putAll(corps(entite, formulaire, langue, actuel))
            when (date) {
                is DateDeMiseEnLigne.Le ->
                    put(ChampsDeContenu.PUBLIER_LE, JsonPrimitive(date.valeur))
                DateDeMiseEnLigne.Vide -> put(ChampsDeContenu.PUBLIER_LE, JsonNull)
                else -> Unit
            }
        }
        return Redaction.Prete(JsonObject(valeurs))
    }

    private fun refus(cle: String, vararg champs: String): Redaction.Refusee =
        Redaction.Refusee(cle, champs.toList())

    /** Le slug ne part que sur un brouillon : ailleurs, des liens sont partagés. */
    private fun slugPart(formulaire: FormulaireDEquipe, actuel: FicheDeContenu?): Boolean =
        ChampsDeContenu.SLUG in formulaire.valeurs &&
            (actuel == null || actuel.statut == StatutDeContenu.BROUILLON)

    private fun reprocheDuSlug(
        formulaire: FormulaireDEquipe,
        actuel: FicheDeContenu?,
    ): Redaction.Refusee? = if (
        slugPart(formulaire, actuel) && !slugValide(formulaire[ChampsDeContenu.SLUG].trim())
    ) {
        refus("admin.error.slug", ChampsDeContenu.SLUG)
    } else {
        null
    }

    private fun reproche(
        entite: EntiteDeContenu,
        formulaire: FormulaireDEquipe,
        langue: LangueDEdition,
        actuel: FicheDeContenu?,
    ): Redaction.Refusee? {
        // Dans toutes les langues : une section à moitié remplie serait retirée, et
        // ce qui y est tapé avec elle.
        if (entite == EntiteDeContenu.LECON) {
            val moities = moitiesManquantes(formulaire)
            if (moities.isNotEmpty()) return Redaction.Refusee("common.required", moities)
        }

        // Une traduction peut être incomplète ou vide : seul le français est exigé.
        if (!langue.exigee) return null

        val exiges = when (entite) {
            EntiteDeContenu.EXERCICE ->
                listOf(ChampsDeContenu.CONSIGNE, ChampsDeContenu.EXPLICATION)
            EntiteDeContenu.TEXTE -> listOf(ChampsDeContenu.TITRE, ChampsDeContenu.CORPS)
            else -> listOf(ChampsDeContenu.TITRE, ChampsDeContenu.RESUME)
        }
        val manquants = exiges.filter { formulaire[it].isBlank() }.toMutableList()
        if (entite == EntiteDeContenu.LECON) {
            // Aucune section n'est entamée à moitié : sans section complète, tout est
            // vide, et c'est la première qu'il faut remplir.
            if (sections(formulaire).none { it.estComplete }) {
                manquants += ChampsDeContenu.titreDeSection(1)
                manquants += ChampsDeContenu.corpsDeSection(1)
            }
        }
        if (manquants.isNotEmpty()) {
            return Redaction.Refusee("admin.error.frRequired", manquants)
        }
        if (entite != EntiteDeContenu.EXERCICE) return null

        val libelles = libelles(formulaire)
        if (libelles.count { it.isNotBlank() } < 2) {
            val vide = libelles.indexOfFirst { it.isBlank() }
            return refus("admin.error.choices", ChampsDeContenu.choix(vide))
        }
        val type = formulaire.valeurs[ChampsDeContenu.TYPE] ?: actuel?.type
        if (
            type == TypeDExercice.COMPREHENSION.code &&
            formulaire[ChampsDeContenu.TEXTE_LIE].isBlank()
        ) {
            return refus("admin.error.comprehensionNeedsText", ChampsDeContenu.TEXTE_LIE)
        }
        if (bonneReponse(formulaire) == null) {
            return refus("admin.error.correct", ChampsDeContenu.BONNE_REPONSE)
        }
        return null
    }

    /** Le champ vide de chaque section qui n'a que son titre, ou que son contenu. */
    private fun moitiesManquantes(formulaire: FormulaireDEquipe): List<String> =
        sections(formulaire).mapIndexedNotNull { rang, section ->
            when {
                section.estComplete || !section.estEntamee -> null
                section.titre.isBlank() -> ChampsDeContenu.titreDeSection(rang + 1)
                else -> ChampsDeContenu.corpsDeSection(rang + 1)
            }
        }

    private fun bonneReponse(formulaire: FormulaireDEquipe): String? =
        ContenuDExercice.bonneReponse(
            libelles(formulaire),
            ContenuDExercice.IDENTIFIANTS.indexOf(formulaire[ChampsDeContenu.BONNE_REPONSE]),
        )

    /** Ce qui range un contenu. Une valeur vide n'est pas écrite. */
    private fun rangement(
        formulaire: FormulaireDEquipe,
        actuel: FicheDeContenu?,
    ): Map<String, JsonElement> = buildMap {
        for (
            champ in listOf(
                ChampsDeContenu.MATIERE,
                ChampsDeContenu.NIVEAU,
                ChampsDeContenu.THEME,
            )
        ) {
            formulaire[champ].takeIf { it.isNotEmpty() }?.let { put(champ, JsonPrimitive(it)) }
        }
        if (slugPart(formulaire, actuel)) {
            put(ChampsDeContenu.SLUG, JsonPrimitive(formulaire[ChampsDeContenu.SLUG].trim()))
        }
        // Le type ne part que s'il change : la base le fige dès qu'un exercice a
        // servi (OL066), et refuserait une correction de virgule.
        formulaire[ChampsDeContenu.TYPE].takeIf { it.isNotEmpty() && it != actuel?.type }
            ?.let { put(ChampsDeContenu.TYPE, JsonPrimitive(it)) }
        // « Aucun » s'écrit `null`, à condition que le champ ait été montré.
        for (champ in listOf(ChampsDeContenu.TEXTE_LIE, ChampsDeContenu.IMAGE)) {
            formulaire.valeurs[champ]?.let { choisi ->
                put(champ, if (choisi.isEmpty()) JsonNull else JsonPrimitive(choisi))
            }
        }
    }

    private fun corps(
        entite: EntiteDeContenu,
        formulaire: FormulaireDEquipe,
        langue: LangueDEdition,
        actuel: FicheDeContenu?,
    ): Map<String, JsonElement> = when (entite) {
        EntiteDeContenu.EXERCICE -> buildMap {
            put(
                "content",
                ContenuDExercice.ecrire(
                    contenu = actuel?.content,
                    langue = langue,
                    consigne = formulaire[ChampsDeContenu.CONSIGNE],
                    explication = formulaire[ChampsDeContenu.EXPLICATION],
                    libelles = libelles(formulaire),
                ),
            )
            // Elle désigne une position : une traduction ne la déplace pas.
            if (langue.exigee) {
                bonneReponse(formulaire)?.let { put("correct_choice_id", JsonPrimitive(it)) }
            }
        }

        EntiteDeContenu.TEXTE -> mapOf(
            "title" to enJson(langue.ecrire(actuel?.title, formulaire[ChampsDeContenu.TITRE])),
            "body" to enJson(langue.ecrire(actuel?.body, formulaire[ChampsDeContenu.CORPS])),
        )

        else -> mapOf(
            "title" to enJson(langue.ecrire(actuel?.title, formulaire[ChampsDeContenu.TITRE])),
            "content" to ContenuDeLecon.ecrire(
                contenu = actuel?.content,
                langue = langue,
                resume = formulaire[ChampsDeContenu.RESUME],
                sections = sections(formulaire),
            ),
        )
    }

    private fun enJson(texte: TexteTraduit): JsonObject =
        JsonObject(texte.mapValues { JsonPrimitive(it.value) })
}

// ------------------------------------------------------------------- aperçu

/**
 * CE QUE L'ENFANT VERRA, À PARTIR DE CE QUI EST TAPÉ.
 *
 * Les mêmes types que le mode enfant, donc le même rendu, typographie comprise.
 * Rien n'est lu ni écrit : une question d'aperçu n'a pas d'identifiant.
 */
public object ApercuDeContenu {
    private fun locale(langue: LangueDEdition) = OverlearnLocale.resolve(langue.code)

    /** Y a-t-il de quoi remplir un écran ? */
    public fun estPossible(entite: EntiteDeContenu, formulaire: FormulaireDEquipe): Boolean =
        when (entite) {
            EntiteDeContenu.EXERCICE -> formulaire[ChampsDeContenu.CONSIGNE].isNotBlank()
            EntiteDeContenu.TEXTE -> formulaire[ChampsDeContenu.CORPS].isNotBlank()
            else -> RedactionDeContenu.sections(formulaire).any { it.estComplete }
        }

    public fun question(
        formulaire: FormulaireDEquipe,
        langue: LangueDEdition,
        type: String?,
    ): QuestionDExercice {
        val locale = locale(langue)
        return QuestionDExercice(
            id = "",
            type = TypeDExercice.depuis(formulaire.valeurs[ChampsDeContenu.TYPE] ?: type)
                ?: TypeDExercice.REFORMULATION,
            codeDeMatiere = formulaire[ChampsDeContenu.MATIERE],
            consigne = applyTypography(formulaire[ChampsDeContenu.CONSIGNE].trim(), locale),
            explication = applyTypography(formulaire[ChampsDeContenu.EXPLICATION].trim(), locale),
            choix = RedactionDeContenu.libelles(formulaire).mapIndexedNotNull { position, libelle ->
                libelle.trim().takeIf { it.isNotEmpty() }?.let {
                    ChoixDeReponse(
                        ContenuDExercice.IDENTIFIANTS[position],
                        applyTypography(it, locale),
                    )
                }
            },
        )
    }

    /** Les pages d'un texte, déjà découpées par la base (`paginate_body`). */
    public fun pagesDuTexte(pages: List<String>, langue: LangueDEdition): List<PageDeRessource> =
        pages.map { PageDeRessource(null, applyTypography(it, locale(langue)), null) }

    /** Une section fait une page. */
    public fun pagesDeLaLecon(
        formulaire: FormulaireDEquipe,
        langue: LangueDEdition,
    ): List<PageDeRessource> = RedactionDeContenu.sections(formulaire)
        .filter { it.estComplete }
        .map { section ->
            PageDeRessource(
                titre = applyTypography(section.titre.trim(), locale(langue)),
                corps = applyTypography(section.corps.trim(), locale(langue)),
                genre = section.genre,
            )
        }

    /** La carte de la bibliothèque, jamais commencée : c'est là que vit le résumé. */
    public fun ressource(
        entite: EntiteDeContenu,
        formulaire: FormulaireDEquipe,
        langue: LangueDEdition,
        matiere: String,
    ): EntreeDeBibliotheque = EntreeDeBibliotheque(
        idDeLaRessource = "",
        type = if (entite == EntiteDeContenu.LECON) TypeDeRessource.LECON else TypeDeRessource.TEXTE,
        slug = "",
        titre = applyTypography(formulaire[ChampsDeContenu.TITRE].trim(), locale(langue)),
        resume = applyTypography(formulaire[ChampsDeContenu.RESUME].trim(), locale(langue)),
        codeDeMatiere = matiere,
        codeDeNiveau = "",
        pagesEnTout = 0,
        pagesLues = 0,
        dernierePage = 1,
        terminee = false,
    )

    /**
     * La position de la bonne réponse, écrite comme [question] écrit ses choix.
     * Une traduction n'a pas ce champ : la réponse vient alors de la fiche.
     */
    public fun bonneReponse(
        formulaire: FormulaireDEquipe,
        fiche: FicheDeContenu?,
        enregistree: String?,
    ): String? = formulaire.valeurs[ChampsDeContenu.BONNE_REPONSE]
        ?: ContenuDExercice.lire(fiche?.content, LangueDEdition.FRANCAIS)?.choix
            ?.indexOfFirst { it.id == enregistree }
            ?.let { ContenuDExercice.IDENTIFIANTS.getOrNull(it) }

    /**
     * LES BORNES DU CONFORT, POUR L'APERÇU SEULEMENT.
     *
     * Chez l'enfant, `set_reading_preferences` borne et l'écran affiche ce qu'elle
     * retient. L'aperçu n'écrit rien, donc n'appelle pas la base : il recopie ses
     * bornes, sans quoi un interligne descendrait sous zéro.
     */
    public fun borner(confort: ConfortDeLecture): ConfortDeLecture = confort.copy(
        interligne = confort.interligne.coerceIn(1.4, 2.6),
        lettres = confort.lettres.coerceIn(0.0, 0.12),
        vitesse = confort.vitesse.coerceIn(0.5, 1.4),
    )
}
