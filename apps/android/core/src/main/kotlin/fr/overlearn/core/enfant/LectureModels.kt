package fr.overlearn.core.enfant

import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.applyTypography
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/**
 * LA LECTURE, TELLE QUE LA BASE LA REND — ET NON TELLE QUE CE FICHIER LA DÉDUIT.
 *
 * CE QUE CE FICHIER NE FAIT PAS, et la liste est celle de l'en-tête de
 * `ReadingStore.swift`, reprise exprès :
 *
 *   - il ne découpe AUCUN texte en pages : `resource_pages` le fait, et le
 *     numéro de page qu'elle rend est celui qu'on enregistre, pour que
 *     « page 2 sur 3 » désigne le même passage sur le web, sur iOS et ici ;
 *   - il ne compte pas les pages lues : `child_library` les compte ;
 *   - il ne borne AUCUN réglage de confort : `set_reading_preferences` le fait
 *     (ADR 0059), et c'est la valeur qu'elle RETOURNE que l'écran affiche ;
 *   - il ne trie ni ne filtre la bibliothèque : le type et la matière partent
 *     en arguments, et la base compose la liste des deux tables.
 *
 * Ce qu'il fait : décoder, choisir la langue, et découper une page en mots pour
 * qu'on puisse les toucher. Rien de tout cela n'est une règle métier.
 */

// ---------------------------------------------------------------------------
// LES DEUX TYPES DE RESSOURCE
// ---------------------------------------------------------------------------

/**
 * Un texte thématique ou une leçon.
 *
 * Les deux se lisent dans le MÊME écran paginé (décision produit, `CLAUDE.md`) :
 * ce type ne sert qu'à nommer et à filtrer, jamais à présenter autrement. Un
 * enfant n'a pas à apprendre deux façons de lire.
 */
public enum class TypeDeRessource(public val code: String) {
    TEXTE("text"),
    LECON("lesson"),
    ;

    /** La clé `ui_strings` du nom affiché : `resource.type.text` / `.lesson`. */
    public val cleDuNom: String get() = "resource.type.$code"

    public companion object {
        public fun depuis(code: String?): TypeDeRessource? =
            entries.firstOrNull { it.code == code }
    }
}

// ---------------------------------------------------------------------------
// LA BIBLIOTHÈQUE
// ---------------------------------------------------------------------------

/**
 * UNE ENTRÉE DE LA BIBLIOTHÈQUE, AVEC SON AVANCEMENT DÉJÀ JOINT.
 *
 * `pagesLues`, `pagesEnTout` et `terminee` sont des CHIFFRES DE LA BASE :
 * `child_library` rend la liste et l'avancement ensemble, et c'est elle qui
 * décide de l'ordre. Un compteur tenu sur l'appareil serait perdu au changement
 * d'appareil, et surtout modifiable par qui tient l'appareil.
 */
public data class EntreeDeBibliotheque(
    val idDeLaRessource: String,
    val type: TypeDeRessource,
    val slug: String,
    val titre: String,
    val resume: String,
    val codeDeMatiere: String,
    val codeDeNiveau: String,
    val pagesEnTout: Int,
    val pagesLues: Int,
    val dernierePage: Int,
    val terminee: Boolean,
) {
    /**
     * L'identité tient au TYPE autant qu'à l'identifiant : un texte et une
     * leçon peuvent porter le même identifiant dans deux tables différentes.
     */
    val id: String get() = "${type.code}:$idDeLaRessource"
}

/**
 * UNE PAGE DE LECTURE, DÉCOUPÉE PAR LA BASE.
 *
 * `genre` n'existe que pour les leçons (`notion`, `exemple`, `astuce`) : c'est
 * l'étiquette de la section, nommée par `ui_strings` (`lesson.kind.*`). Un
 * texte thématique rend `null`, et l'écran n'affiche alors pas d'étiquette — il
 * n'invente pas un nom de remplacement.
 */
public data class PageDeRessource(
    val titre: String?,
    val corps: String,
    val genre: String?,
) {
    /** La clé `ui_strings` de l'étiquette de section, s'il y en a une. */
    val cleDuGenre: String? get() = genre?.let { "lesson.kind.$it" }
}

// ---------------------------------------------------------------------------
// LES MOTS D'UNE PAGE
// ---------------------------------------------------------------------------

/**
 * UN MORCEAU D'UNE PAGE : un mot qu'on peut toucher, ou le blanc qui le suit.
 *
 * `rang` est le rang parmi les VRAIS mots (les blancs ne comptent pas), ou `-1`
 * pour un blanc. `debut` est la position de départ du morceau dans la page,
 * comptée en UTF-16 : c'est l'unité qu'annonce le moteur de synthèse vocale
 * d'Android (`UtteranceProgressListener.onRangeStart`), exactement comme
 * `AVSpeechSynthesizer` sur iOS. Compter en caractères Kotlin décalerait le
 * surlignage dès la première lettre accentuée composée.
 */
public data class MotDeLecture(
    val index: Int,
    val rang: Int,
    val texte: String,
    val debut: Int,
    val estUnMot: Boolean,
    /**
     * CE BLANC EST UNE FIN DE PARAGRAPHE.
     *
     * Un texte d'Aïda sépare ses paragraphes par `\n\n`, et une rangée qui
     * passe à la ligne (`FlowRow`) ne sait pas lire un retour chariot : posé tel
     * quel, le blanc s'étale en fin de ligne et les deux paragraphes se
     * touchent — « longtemps.Au rayon des pâtes », relevé en recette iOS le
     * 2026-12-09 sur le texte de démonstration de la Recette. L'écran rend donc
     * ce morceau comme une COUPURE, et non comme du texte.
     */
    val estUneCoupure: Boolean,
)

/**
 * DÉCOUPAGE EN MOTS — la même règle que le web et qu'iOS, et c'est volontaire.
 *
 * LES ESPACES INSÉCABLES N'EN FONT PAS PARTIE. La typographie française pose
 * une fine insécable devant « ? » et à l'intérieur des guillemets
 * (`Typography.kt`, appliquée à ces pages à la lecture), et couper dessus
 * ferait de la ponctuation un mot à part : un mot à toucher, un mot à
 * surligner, un mot à écouter seul. « rayon fruits ? » reste donc deux mots,
 * comme dans `components/reading-screen.tsx` et dans `ReadingWords.swift`.
 *
 * Le découpage sert à TOUCHER et à SURLIGNER, jamais à compter quoi que ce soit
 * qui aurait un sens métier.
 */
public fun motsDeLecture(corps: String): List<MotDeLecture> {
    // Les deux insécables de la typographie française : la fine (U+202F) et
    // l'ordinaire (U+00A0). Tout autre blanc sépare deux mots.
    val gardesDansLeMot = setOf(' ', ' ')
    fun estUnSeparateur(c: Char): Boolean = c.isWhitespace() && c !in gardesDansLeMot

    val mots = mutableListOf<MotDeLecture>()
    var index = 0
    var rang = 0
    var debut = 0
    val morceau = StringBuilder()
    var morceauEstUnMot: Boolean? = null

    fun vider() {
        val estUnMot = morceauEstUnMot ?: return
        if (morceau.isEmpty()) return
        val texte = morceau.toString()
        mots += MotDeLecture(
            index = index,
            rang = if (estUnMot) rang else -1,
            texte = texte,
            debut = debut,
            estUnMot = estUnMot,
            estUneCoupure = !estUnMot && texte.contains('\n'),
        )
        index += 1
        if (estUnMot) rang += 1
        // La position avance en UTF-16, pas en caractères : voir `debut`.
        debut += texte.utf16Length()
        morceau.setLength(0)
        morceauEstUnMot = null
    }

    for (c in corps) {
        val estUnMot = !estUnSeparateur(c)
        if (morceauEstUnMot != estUnMot) vider()
        morceauEstUnMot = estUnMot
        morceau.append(c)
    }
    vider()
    return mots
}

/**
 * La longueur en UTF-16 d'un morceau. En Kotlin/JVM une `String` EST déjà de
 * l'UTF-16, donc c'est sa longueur — la fonction existe pour que la raison soit
 * écrite à côté du calcul, et pour qu'un portage ne la perde pas.
 */
private fun String.utf16Length(): Int = length

// ---------------------------------------------------------------------------
// LE CONFORT DE LECTURE
// ---------------------------------------------------------------------------

/**
 * Les trois polices de lecture, et pourquoi elles sont trois.
 *
 * Aucune n'est présentée comme un remède : il n'existe pas de police qui soigne
 * la dyslexie, les études ne le montrent pas. Ce qui aide, c'est de pouvoir
 * essayer (ADR 0034). La liste est celle du web (`lib/reading.ts`) et d'iOS, et
 * c'est `set_reading_preferences` qui refuse une valeur hors liste : ici, elle
 * ne sert qu'à proposer des boutons.
 */
public enum class PoliceDeLecture(public val code: String) {
    LEXEND("lexend"),
    ATKINSON("atkinson"),
    OPENDYSLEXIC("opendyslexic"),
    ;

    public val cleDuNom: String get() = "reading.font.$code"

    public companion object {
        public fun depuis(code: String?): PoliceDeLecture? =
            entries.firstOrNull { it.code == code }

        /** La police que propose le bouton « Police dys ». */
        public val DYS: PoliceDeLecture = OPENDYSLEXIC
    }
}

/**
 * LE CONFORT DE LECTURE : des PRÉFÉRENCES, pas une donnée sur l'enfant.
 *
 * Taille, interligne, espacement des lettres, vitesse de la voix, police. Rien
 * de tout cela ne dit qui est l'enfant : la règle du projet — prénom et niveau
 * scolaire, rien d'autre — tient toujours.
 *
 * LES BORNES NE SONT PAS ICI. `set_reading_preferences` ramène un nombre hors
 * bornes et refuse une police hors liste, pour les trois clients à la fois
 * (ADR 0059). Les valeurs ci-dessous sont une COPIE des défauts de la fonction
 * SQL, pour afficher quelque chose avant la première écriture ; si elles
 * doivent changer, elles changent d'abord en base.
 */
public data class ConfortDeLecture(
    val taille: Double = 1.0,
    val interligne: Double = 1.8,
    val lettres: Double = 0.0,
    val vitesse: Double = 1.0,
    val police: PoliceDeLecture = PoliceDeLecture.LEXEND,
) {
    public companion object {
        public val DEFAUT: ConfortDeLecture = ConfortDeLecture()

        /**
         * Les quatre crans de taille proposés, dans l'ordre. A− et A+ s'y
         * déplacent, comme sur le web (`READING_SIZES`) et sur iOS : le même
         * geste doit donner la même taille d'un écran à l'autre.
         */
        public val TAILLES: List<Double> = listOf(1.0, 1.15, 1.35, 1.6)

        /** Le pas d'un geste, comme le `step` des curseurs du web. */
        public const val PAS_INTERLIGNE: Double = 0.2
        public const val PAS_LETTRES: Double = 0.02
        public const val PAS_VITESSE: Double = 0.1
    }

    /**
     * Un cran plus grand, ou le plus grand. Le bout est un MUR, pas une erreur :
     * un enfant qui appuie encore ne doit pas voir un message.
     */
    public fun plusGrand(): ConfortDeLecture =
        copy(taille = TAILLES.firstOrNull { it > taille } ?: TAILLES.last())

    public fun plusPetit(): ConfortDeLecture =
        copy(taille = TAILLES.lastOrNull { it < taille } ?: TAILLES.first())

    /**
     * Un cran d'interligne, de lettres ou de vitesse. AUCUNE BORNE N'EST
     * APPLIQUÉE ICI : la valeur demandée part telle quelle, et c'est celle que
     * la base retient qui revient à l'écran. Borner ici serait la troisième
     * écriture de la même règle, après le web et iOS.
     */
    public fun avecInterligne(pas: Double): ConfortDeLecture =
        copy(interligne = interligne + pas * PAS_INTERLIGNE)

    public fun avecLettres(pas: Double): ConfortDeLecture =
        copy(lettres = lettres + pas * PAS_LETTRES)

    public fun avecVitesse(pas: Double): ConfortDeLecture =
        copy(vitesse = vitesse + pas * PAS_VITESSE)

    /**
     * UNE POLICE CHOISIE DANS LA LISTE (lot A10).
     *
     * L'écran de réglages de l'enfant propose les TROIS polices, comme le
     * panneau non replié d'iOS (`ComfortPanel`) et comme le web : aucune n'est
     * présentée comme un remède, et ce qui aide est de pouvoir essayer
     * (ADR 0034). Le lecteur, lui, garde la BASCULE ci-dessous — un geste
     * unique au milieu d'une lecture.
     *
     * Aucune liste n'est vérifiée ici : le type l'est déjà, et
     * `set_reading_preferences` refuse de toute façon une police hors liste.
     */
    public fun avecPolice(police: PoliceDeLecture): ConfortDeLecture =
        copy(police = police)

    /** Le bouton « Police dys » BASCULE, et il annonce ce qu'il propose. */
    public fun policeBasculee(): ConfortDeLecture =
        copy(
            police = if (police == PoliceDeLecture.DYS) {
                ConfortDeLecture.DEFAUT.police
            } else {
                PoliceDeLecture.DYS
            },
        )
}

// ---------------------------------------------------------------------------
// DÉCODAGE
// ---------------------------------------------------------------------------

/** Un champ traduisible, dans la langue demandée, avec le repli français. */
private fun Map<String, String>?.dansLaLangue(locale: OverlearnLocale): String =
    this?.get(locale.code) ?: this?.get(OverlearnLocale.DEFAULT.code) ?: ""

/**
 * Une ligne de `child_library`. Les champs traduisibles sont des objets par
 * langue, et le repli français est celui du projet (`fr` est obligatoire en
 * base) : jamais la clé brute, jamais une chaîne vide décorée.
 */
@Serializable
public data class LigneDeBibliotheque(
    @SerialName("resource_id") val idDeLaRessource: String,
    @SerialName("resource_type") val type: String,
    val slug: String,
    val title: Map<String, String>? = null,
    val summary: Map<String, String>? = null,
    @SerialName("subject_code") val codeDeMatiere: String,
    // `resume_reading` NE REND PAS le niveau, et c'est normal : la reprise
    // porte sur une ressource que cet enfant a déjà ouverte, donc à son
    // niveau. Sans défaut ici, la bande « Reprendre » ne se décodait pas — et
    // comme une reprise absente n'est pas une erreur affichée, elle aurait
    // disparu en silence.
    @SerialName("level_code") val codeDeNiveau: String = "",
    @SerialName("pages_total") val pagesEnTout: Int,
    @SerialName("pages_read") val pagesLues: Int = 0,
    @SerialName("last_page") val dernierePage: Int = 1,
    val completed: Boolean = false,
) {
    /**
     * L'entrée dans une langue, ou `null` quand elle n'est pas montrable : un
     * type inconnu disparaît de la liste plutôt que d'ouvrir un écran vide. Un
     * titre vide disparaît aussi — une ligne sans titre ne se touche pas.
     */
    public fun localisee(locale: OverlearnLocale): EntreeDeBibliotheque? {
        val type = TypeDeRessource.depuis(type) ?: return null
        val titre = title.dansLaLangue(locale).takeIf { it.isNotBlank() } ?: return null
        val typo: (String) -> String = { applyTypography(it, locale) }
        return EntreeDeBibliotheque(
            idDeLaRessource = idDeLaRessource,
            type = type,
            slug = slug,
            titre = typo(titre),
            resume = typo(summary.dansLaLangue(locale)),
            codeDeMatiere = codeDeMatiere,
            codeDeNiveau = codeDeNiveau,
            pagesEnTout = pagesEnTout,
            pagesLues = pagesLues,
            dernierePage = dernierePage,
            terminee = completed,
        )
    }
}

/**
 * Une page telle que `resource_pages` la rend. Le découpage est fait : ce
 * décodeur ne touche ni au corps ni au nombre de pages.
 *
 * `heading` ET `body` SONT DES CHAÎNES, PAS DES OBJETS PAR LANGUE, et c'est
 * l'exception du projet : partout ailleurs un champ traduisible arrive en
 * JSONB (`{"fr": "…"}`) et le client applique la cascade. Ici la cascade est
 * déjà faite EN SQL — `coalesce(t.body ->> p_lang, t.body ->> 'fr')` — parce
 * que le découpage en pages dépend de la langue : on ne peut pas découper
 * d'abord et choisir la langue ensuite.
 *
 * Les avoir modélisés en `Map<String, String>` a fait échouer le décodage et
 * l'écran a dit « Quelque chose n'a pas fonctionné » sur chaque ressource. Vu
 * en recette le 2026-12-09 ; `LectureTest` décode maintenant la forme que la
 * fonction rend vraiment.
 */
@Serializable
public data class LigneDePage(
    val heading: String? = null,
    val body: String? = null,
    val kind: String? = null,
) {
    public fun localisee(locale: OverlearnLocale): PageDeRessource {
        val typo: (String) -> String = { applyTypography(it, locale) }
        return PageDeRessource(
            titre = heading?.takeIf { it.isNotBlank() }?.let(typo),
            corps = typo(body.orEmpty()),
            genre = kind?.takeIf { it.isNotBlank() },
        )
    }
}

/**
 * Le confort de lecture tel que la base le garde — et tel que
 * `set_reading_preferences` le RETOURNE après écriture.
 *
 * Chaque champ a un défaut, et c'est le même que celui de la fonction SQL : une
 * ligne écrite avant la migration des bornes peut n'avoir que trois clés sur
 * six, et l'enfant doit quand même pouvoir lire. C'est l'inverse exact du
 * décodage d'une série, où un champ manquant doit échouer : ici, aucune règle
 * ne se perd, puisque les bornes restent en base.
 */
@Serializable
public data class LigneDeConfort(
    val size: Double = 1.0,
    val line: Double = 1.8,
    val letter: Double = 0.0,
    val rate: Double = 1.0,
    val font: String? = null,
    /**
     * LE THÈME EST DÉCLARÉ ET IGNORÉ, et c'est volontaire. La base le garde
     * avec le reste du confort (ADR 0072 : le confort appartient au profil de
     * l'enfant), mais sur Android le thème clair/sombre est un réglage du
     * compte parent, posé une fois pour l'application. Le déclarer ici évite
     * de dépendre de la tolérance aux clés inconnues du décodeur : une clé que
     * la base rend et que le client ignore ne doit pas faire échouer une
     * lecture.
     */
    val theme: String? = null,
) {
    public fun confort(): ConfortDeLecture = ConfortDeLecture(
        taille = size,
        interligne = line,
        lettres = letter,
        vitesse = rate,
        police = PoliceDeLecture.depuis(font) ?: ConfortDeLecture.DEFAUT.police,
    )
}

/** La colonne `children.reading_preferences`, lue à l'ouverture de l'onglet. */
@Serializable
public data class LigneDeProfilDeLecture(
    @SerialName("reading_preferences") val confort: LigneDeConfort? = null,
)

// ---------------------------------------------------------------------------
// L'ILLUSTRATION D'UNE RESSOURCE
// ---------------------------------------------------------------------------

/**
 * L'ILLUSTRATION D'UNE RESSOURCE : UN CHEMIN ET UNE DESCRIPTION.
 *
 * Pas une adresse. `resource_detail` (lot H) rend le CHEMIN du fichier dans le
 * seau de stockage et son texte de remplacement ; c'est le client qui demande
 * l'adresse signée, avec la session de celui qui regarde. Une adresse signée
 * vit une heure : la garder plus longtemps que sa validité, ou l'écrire sur le
 * disque, ferait d'une protection un faux-semblant. Elle ne monte donc jamais
 * jusqu'ici.
 *
 * LA DESCRIPTION VOYAGE AVEC LE CHEMIN, et ce n'est pas un ornement : c'est ce
 * qu'un enfant qui emploie TalkBack entend à la place de l'image. Elle peut
 * être vide — une fiche mal remplie, une langue manquante —, et dans ce cas
 * l'écran MASQUE l'image au lecteur d'écran plutôt que de lui faire lire un nom
 * de fichier.
 */
public data class IllustrationDeRessource(
    val chemin: String,
    val texteDeRemplacement: String,
) {
    /**
     * Montrable à un lecteur d'écran seulement si quelqu'un a écrit ce qu'on y
     * voit. Sinon l'image est décorative malgré elle, et se masque.
     */
    val estDecrite: Boolean get() = texteDeRemplacement.isNotBlank()
}

/**
 * LA FICHE D'UNE RESSOURCE, PAGES COMPRISES : UN SEUL APPEL.
 *
 * `resource_detail` rend la fiche ET les pages ensemble (lot H). L'écran de
 * lecture ne demande donc plus les pages d'un côté et l'illustration de
 * l'autre — et surtout, le filtre qui n'ouvre que les images dont la FICHE est
 * publiée est posé une fois, en base, pour les trois clients. Le recopier en
 * Kotlin en aurait fait une troisième écriture, et une image dépubliée par
 * Aïda aurait continué de s'afficher sur un téléphone.
 */
public data class FicheDeRessource(
    val pages: List<PageDeRessource>,
    /**
     * `null` est LE CAS NORMAL : pas d'illustration, ou une illustration dont
     * la fiche n'est pas publiée. Ce n'est pas une erreur, et l'écran ne doit
     * rien en dire.
     */
    val illustration: IllustrationDeRessource?,
)

/**
 * LA FICHE TELLE QUE `resource_detail` LA REND — LES NEUF CLÉS, TOUTES
 * DÉCLARÉES.
 *
 * ELLES SONT DÉCLARÉES MÊME QUAND L'ÉCRAN NE S'EN SERT PAS, pour deux raisons
 * qui ont chacune coûté une recette :
 *
 *   1. une clé que la base rend et que le décodeur ne connaît pas ne doit pas
 *      pouvoir faire échouer une lecture. C'est déjà le raisonnement de
 *      `LigneDeConfort.theme` : ne pas dépendre de la tolérance aux clés
 *      inconnues du décodeur, qui est un réglage et non une garantie ;
 *   2. ce bloc est la seule description écrite de la forme rendue, et il est
 *      vérifiable : `LectureTest` décode la réponse telle que la fonction SQL
 *      la compose. Un écran Android a déjà été livré cassé avec des tests
 *      verts parce que ses tests encodaient la forme SUPPOSÉE.
 *
 * LA FORME EXACTE, relue dans `20261209170000_resource_detail.sql` :
 *
 * | clé            | type rendu par SQL                        | ici                   |
 * |----------------|-------------------------------------------|-----------------------|
 * | resource_type  | `text` (l'argument, recopié)               | `String?`             |
 * | resource_id    | `uuid`                                    | `String?`             |
 * | slug           | `text`                                    | `String?`             |
 * | title          | **JSONB par langue**, non résolu          | `Map<String, String>?`|
 * | subject_code   | `text`                                    | `String?`             |
 * | level_code     | `text`                                    | `String?`             |
 * | media_path     | `text` ou `null`                          | `String?`             |
 * | media_alt      | **JSONB par langue**, non résolu, ou null | `Map<String, String>?`|
 * | pages          | tableau de `{heading, body, kind?}`       | `List<LigneDePage>?`  |
 *
 * LE PIÈGE EST DANS LA COLONNE DU MILIEU. `title` et `media_alt` arrivent en
 * JSONB par langue — la cascade est à faire ICI —, alors que `heading` et
 * `body` des pages sont DÉJÀ des chaînes, parce que `resource_pages` fait la
 * cascade en SQL avant de découper (on ne peut pas découper d'abord et choisir
 * la langue ensuite). Modéliser `media_alt` en `String` ferait échouer le
 * décodage de toute ressource illustrée, et modéliser `body` en `Map` ferait
 * échouer toutes les autres : les deux fautes sont symétriques, et la seconde
 * a été commise pour de vrai le 2026-12-09.
 *
 * ET LA RÉPONSE ENTIÈRE PEUT ÊTRE `null` : la fonction rend `null`, et non une
 * erreur, quand la ressource n'est pas lisible (dépubliée depuis, jamais
 * publiée). La passerelle décode donc avec `decodeAsOrNull`.
 */
@Serializable
public data class LigneDeFiche(
    @SerialName("resource_type") val type: String? = null,
    @SerialName("resource_id") val idDeLaRessource: String? = null,
    val slug: String? = null,
    val title: Map<String, String>? = null,
    @SerialName("subject_code") val codeDeMatiere: String? = null,
    @SerialName("level_code") val codeDeNiveau: String? = null,
    @SerialName("media_path") val cheminDeLImage: String? = null,
    @SerialName("media_alt") val descriptionDeLImage: Map<String, String>? = null,
    val pages: List<LigneDePage>? = null,
) {
    /**
     * La fiche prête à afficher.
     *
     * UNE ILLUSTRATION SANS CHEMIN N'EXISTE PAS : c'est le chemin qui décide, et
     * une description seule ne fabrique pas une image. L'inverse est permis — un
     * chemin sans description donne une image que le lecteur d'écran ignorera,
     * ce qui est le moindre mal devant un nom de fichier lu à voix haute.
     *
     * LA DESCRIPTION N'EST PAS PASSÉE À LA TYPOGRAPHIE FRANÇAISE, comme sur
     * iOS : elle n'est pas lue à l'oeil mais à la voix, et une fine insécable
     * ne s'entend pas. La prose des pages, elle, y passe.
     */
    public fun localisee(locale: OverlearnLocale): FicheDeRessource = FicheDeRessource(
        pages = pages.orEmpty().map { it.localisee(locale) },
        illustration = cheminDeLImage?.takeIf { it.isNotBlank() }?.let { chemin ->
            IllustrationDeRessource(
                chemin = chemin,
                texteDeRemplacement = descriptionDeLImage.dansLaLangue(locale),
            )
        },
    )
}
