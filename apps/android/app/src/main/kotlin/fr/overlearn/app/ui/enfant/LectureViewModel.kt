package fr.overlearn.app.ui.enfant

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.core.enfant.CLE_TEXTE_INTROUVABLE
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.CranDeConfort
import fr.overlearn.core.enfant.EntreeDeBibliotheque
import fr.overlearn.core.enfant.IllustrationDeRessource
import fr.overlearn.core.enfant.PageDeRessource
import fr.overlearn.core.enfant.PoliceDeLecture
import fr.overlearn.core.enfant.TypeDeRessource
import fr.overlearn.core.enfant.entreeDuTexte
import fr.overlearn.core.i18n.OverlearnLocale
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/**
 * UNE RESSOURCE OUVERTE : ses pages, et celle qu'on lit.
 *
 * Les pages arrivent DÉJÀ DÉCOUPÉES et déjà traduites. `page` est un numéro
 * d'AFFICHAGE, de 1 à `total` — le même numéro que celui enregistré, pour que
 * « page 2 sur 3 » désigne le même passage sur le web, sur iOS et ici.
 */
public data class RessourceOuverte(
    val entree: EntreeDeBibliotheque,
    val pages: List<PageDeRessource>,
    val page: Int,
    /**
     * Ce que la base DIT de l'illustration : un chemin et une description, ou
     * `null` — le cas normal, qui n'est pas une erreur.
     */
    val illustration: IllustrationDeRessource? = null,
    /**
     * Où en est son chargement. SÉPARÉ de [illustration] parce que « la base en
     * annonce une » et « l'appareil l'a obtenue » sont deux faits différents, et
     * que l'écran doit pouvoir dire le second sans mentir sur le premier.
     */
    val image: EtatDIllustration = EtatDIllustration.Aucune,
    /**
     * Les pages déjà notées PENDANT CETTE VISITE. On ne réécrit pas la même
     * page à chaque aller-retour ; la base, elle, garde le compte.
     */
    val notees: Set<Int> = emptySet(),
) {
    val total: Int get() = maxOf(pages.size, 1)
    val courante: PageDeRessource? get() = pages.getOrNull(page - 1)
    val premiere: Boolean get() = page <= 1
    val derniere: Boolean get() = page >= total
}

/**
 * LES QUATRE ÉTATS D'UNE ILLUSTRATION, ET AUCUN QUI MENTE.
 *
 * [Aucune] : la base n'en annonce pas, ou la FICHE de l'image n'est pas
 * publiée. C'est le cas le plus fréquent, et l'écran ne montre rien — sans
 * réserver de place, sans cadre vide, sans « image indisponible ».
 *
 * [Chargement] : l'adresse est demandée, les octets arrivent. LE TEXTE EST
 * DÉJÀ LISIBLE pendant ce temps : l'image ne retient pas la lecture.
 *
 * [Affichee] : les octets sont là, EN MÉMOIRE SEULEMENT.
 *
 * [Echec] : le réseau a lâché, ou la signature a été refusée. L'écran retombe
 * alors sur le même rendu qu'[Aucune], et c'est tout le sens du lot H — le
 * texte reste lisible, l'image disparaît. Un échec d'image n'est PAS une
 * erreur d'écran et ne pose donc aucune clé de message : un enfant à qui l'on
 * dirait « quelque chose n'a pas fonctionné » croirait avoir cassé le texte
 * qui est pourtant là devant lui. C'est la décision prise sur iOS
 * (`ReadingStore.IllustrationState`), et les deux clients se comportent pareil.
 */
public sealed interface EtatDIllustration {
    public data object Aucune : EtatDIllustration
    public data object Chargement : EtatDIllustration

    /**
     * LES OCTETS, PAS UNE ADRESSE NI UN FICHIER. Une classe ordinaire et non
     * une `data class` : l'égalité d'un `ByteArray` est celle de la référence,
     * et c'est exactement ce qu'il faut ici — l'écran redessine quand les
     * octets CHANGENT, pas quand deux images se trouvent identiques.
     */
    public class Affichee(public val octets: ByteArray) : EtatDIllustration

    public data object Echec : EtatDIllustration

    /** Les octets à dessiner, s'il y en a. Les trois autres cas rendent `null`. */
    public val octetsOuRien: ByteArray?
        get() = (this as? Affichee)?.octets
}

/**
 * L'ÉTAT DE L'ONGLET « COURS ».
 *
 * `bibliothequeLue` existe pour une raison précise : tant que la liste n'a pas
 * été lue une première fois, l'écran ATTEND au lieu d'annoncer « rien pour ton
 * niveau ». Annoncer le vide pendant un chargement, c'est mentir à un enfant
 * une seconde sur deux.
 */
public data class EtatDeLecture(
    val entrees: List<EntreeDeBibliotheque> = emptyList(),
    val aReprendre: List<EntreeDeBibliotheque> = emptyList(),
    val filtreDeType: TypeDeRessource? = null,
    val filtreDeMatiere: String? = null,
    val bibliothequeLue: Boolean = false,
    val ouverte: RessourceOuverte? = null,
    val confort: ConfortDeLecture = ConfortDeLecture.DEFAUT,
    val reglagesOuverts: Boolean = false,
    val cleDErreur: String? = null,
    val enCoursDAppel: Boolean = false,
)

/**
 * LA LECTURE — et elle ne conclut rien non plus.
 *
 * CE QU'ELLE NE FAIT PAS, parce que la base le fait : elle ne découpe aucun
 * texte en pages, ne compte pas les pages lues, ne borne aucun réglage de
 * confort, ne trie ni ne filtre la bibliothèque sur l'appareil.
 *
 * CE QU'ELLE FAIT, et qui est de la présentation : la page affichée, le repli
 * sur les défauts quand rien n'est enregistré, et le fait de ne noter une page
 * qu'UNE FOIS par visite.
 */
public class LectureViewModel(
    private val passerelle: PasserelleEnfant,
    private val idDeLEnfant: String,
    private val locale: OverlearnLocale,
) : ViewModel() {

    private val _etat = MutableStateFlow(EtatDeLecture())
    public val etat: StateFlow<EtatDeLecture> = _etat.asStateFlow()

    /**
     * OUVRIR L'ONGLET : la liste, les lectures à reprendre, et le confort.
     *
     * Les trois lectures partent ensemble, et un échec du confort N'EMPORTE PAS
     * la bibliothèque : un confort perdu laisse les défauts et l'écran reste
     * lisible, parce que c'est une préférence, pas le contenu.
     */
    public fun ouvrir() {
        viewModelScope.launch {
            val confort = async { confortOuDefaut() }
            val reprises = async { reprisesOuRien() }
            lireLaBibliotheque()
            _etat.update { it.copy(confort = confort.await(), aReprendre = reprises.await()) }
        }
    }

    /**
     * OUVRIR LE SEUL CONFORT (lot A10) — sans la bibliothèque.
     *
     * L'écran de réglages de l'enfant n'affiche aucune ressource : lui faire
     * lire `child_library` et `resume_reading` serait deux appels pour rien, au
     * moment où un enfant veut juste grossir son texte. Il lit donc le confort,
     * et lui seul.
     *
     * UN ÉCHEC LAISSE LES DÉFAUTS, sans message : le confort est une
     * préférence, pas le contenu, et les défauts de `ConfortDeLecture` sont une
     * copie de ceux de la fonction SQL. Un enfant hors ligne règle donc sa
     * lecture pour cette séance, et la base reprendra la main au prochain
     * geste réussi.
     */
    public fun ouvrirLeConfort() {
        viewModelScope.launch {
            val confort = confortOuDefaut()
            _etat.update { it.copy(confort = confort) }
        }
    }

    /**
     * CHANGER DE FILTRE RELIT LA BIBLIOTHÈQUE : la base refiltre. L'appareil ne
     * garde pas une liste entière pour en cacher une partie — ce serait filtrer
     * deux fois, une fois bien et une fois autrement.
     */
    public fun filtrer(type: TypeDeRessource?, codeDeMatiere: String?) {
        _etat.update { it.copy(filtreDeType = type, filtreDeMatiere = codeDeMatiere) }
        viewModelScope.launch { lireLaBibliotheque() }
    }

    private suspend fun lireLaBibliotheque() {
        val etat = _etat.value
        appel {
            val entrees = passerelle.bibliotheque(
                idDeLEnfant = idDeLEnfant,
                type = etat.filtreDeType,
                codeDeMatiere = etat.filtreDeMatiere,
                locale = locale,
            )
            _etat.update { it.copy(entrees = entrees, bibliothequeLue = true) }
        }
    }

    /**
     * OUVRIR UNE RESSOURCE, LÀ OÙ L'ENFANT S'ÉTAIT ARRÊTÉ.
     *
     * La page de reprise est `last_page`, et elle vient de la base : un numéro
     * gardé sur l'appareil ne suivrait pas l'enfant d'un écran à l'autre, et
     * c'est précisément ce qu'une famille attend d'un compte.
     *
     * Le dernier geste est de NOTER la page affichée : elle est lue dès qu'elle
     * est à l'écran.
     */
    public fun ouvrirLaRessource(entree: EntreeDeBibliotheque) {
        viewModelScope.launch {
            val ouverte = appel {
                /*
                  UN SEUL APPEL POUR UN ÉCRAN (lot H).

                  `resource_detail` rend les pages ET l'illustration. Les
                  demander séparément aurait fait deux allers-retours pour un
                  écran, et surtout deux occasions de désaccord : les pages
                  d'une version et l'image d'une autre, si Aïda publie entre
                  les deux appels.
                */
                val fiche = passerelle.fiche(entree.type, entree.slug, locale)
                // Une ressource sans page n'est pas lisible : on le dit, au
                // lieu d'ouvrir un écran vide avec « Page 1 sur 1 ». Une
                // ressource introuvable (`null`) tombe dans le même cas.
                if (fiche == null || fiche.pages.isEmpty()) {
                    _etat.update { it.copy(cleDErreur = "error.notFound") }
                    return@appel
                }
                val depart = entree.dernierePage.coerceIn(1, fiche.pages.size)
                _etat.update {
                    it.copy(
                        ouverte = RessourceOuverte(
                            entree = entree,
                            pages = fiche.pages,
                            page = depart,
                            illustration = fiche.illustration,
                            // « La base en annonce une » suffit pour entrer en
                            // chargement ; sans annonce, l'état reste Aucune et
                            // l'écran ne réserve rien.
                            image = if (fiche.illustration == null) {
                                EtatDIllustration.Aucune
                            } else {
                                EtatDIllustration.Chargement
                            },
                        ),
                    )
                }
            }
            if (ouverte) {
                noterLaPage()
                chargerLIllustration()
            }
        }
    }

    /**
     * CHARGER L'ILLUSTRATION — APRÈS que le texte est à l'écran, et HORS d'[appel].
     *
     * Hors d'[appel] pour deux raisons, et chacune se voit à l'usage : [appel]
     * pose `enCoursDAppel`, donc une image chargée dedans ferait clignoter
     * l'écran et bloquerait le tourner de page ; et [appel] pose `cleDErreur`,
     * c'est-à-dire un bandeau d'erreur en travers d'un écran dont le TEXTE est
     * déjà lisible.
     *
     * L'ÉCHEC EST DONC SILENCIEUX, et c'est voulu : il se rend exactement comme
     * une absence d'illustration.
     */
    public suspend fun chargerLIllustration() {
        val annoncee = _etat.value.ouverte?.illustration ?: return
        try {
            val octets = passerelle.octetsDIllustration(annoncee.chemin)
            poserLImage(annoncee, EtatDIllustration.Affichee(octets))
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (ignore: RefusDuServeur) {
            poserLImage(annoncee, EtatDIllustration.Echec)
        }
    }

    /**
     * L'ÉCRAN A PU CHANGER DE RESSOURCE PENDANT LE CHARGEMENT : on ne colle pas
     * l'image d'un texte sur un autre. Le chemin annoncé sert de laissez-passer.
     */
    private fun poserLImage(annoncee: IllustrationDeRessource, image: EtatDIllustration) {
        _etat.update { etat ->
            val ouverte = etat.ouverte
            if (ouverte?.illustration != annoncee) etat else etat.copy(ouverte = ouverte.copy(image = image))
        }
    }

    /**
     * RELIRE LE TEXTE D'UNE QUESTION, PAR SON `slug` (lot A9).
     *
     * LE TEXTE EST RETROUVÉ DANS LA BIBLIOTHÈQUE DE L'ENFANT, et c'est le choix
     * d'iOS (`ReadingStore.openText`) repris mot pour mot. Le web, lui, a une
     * adresse (`/enfant/lire/texte/<slug>?retour=…`) et un écran qui relit le
     * texte par son `slug` ; Android n'a pas d'adresses. Refaire ici une lecture
     * par `slug` obligerait à réécrire en Kotlin les trois filtres que
     * `child_library` compose déjà — niveau, statut publié, fenêtre de
     * publication — et c'est exactement ce que `CLAUDE.md` interdit.
     *
     * UN TEXTE INTROUVABLE EST UN CAS NORMAL : dépublié depuis que la question a
     * été posée, ou d'un autre niveau. On pose alors la clé et on n'ouvre rien ;
     * l'écran dit pourquoi et ramène aux questions. La SÉRIE, elle, ne sait
     * même pas que cet appel a eu lieu : elle vit dans son propre modèle.
     */
    public fun relire(slug: String) {
        viewModelScope.launch {
            /*
              LA RESSOURCE PRÉCÉDENTE EST LÂCHÉE AVANT DE CHERCHER.

              Sans cela, une seconde relecture dont le texte vient d'être
              dépublié afficherait le texte de la PREMIÈRE, avec le message
              d'erreur par-dessus : l'enfant lirait le mauvais passage en
              croyant lire le bon.
            */
            _etat.update { it.copy(ouverte = null, reglagesOuverts = false) }

            val entrees = mutableListOf<EntreeDeBibliotheque>()
            val lue = appel {
                entrees += passerelle.bibliotheque(
                    idDeLEnfant = idDeLEnfant,
                    type = TypeDeRessource.TEXTE,
                    codeDeMatiere = null,
                    locale = locale,
                )
            }
            // Un refus du serveur a déjà posé SA clé : on ne l'écrase pas par
            // « introuvable », qui ne dirait pas la même chose.
            if (!lue) return@launch

            val entree = entreeDuTexte(entrees, slug)
            if (entree == null) {
                _etat.update { it.copy(cleDErreur = CLE_TEXTE_INTROUVABLE) }
                return@launch
            }
            ouvrirLaRessource(entree)
        }
    }

    /** Fermer le lecteur. La bibliothèque est RELUE : l'avancement a bougé. */
    public fun fermerLaRessource() {
        _etat.update { it.copy(ouverte = null, reglagesOuverts = false) }
        viewModelScope.launch { lireLaBibliotheque() }
    }

    /**
     * Tourner la page. Le numéro est RAMENÉ dans les bornes de la ressource :
     * c'est un geste d'affichage, et la base refuserait de toute façon une page
     * qui n'existe pas.
     */
    public fun allerALaPage(page: Int) {
        val ouverte = _etat.value.ouverte ?: return
        val voulue = page.coerceIn(1, ouverte.total)
        if (voulue == ouverte.page) return
        _etat.update { it.copy(ouverte = ouverte.copy(page = voulue)) }
        viewModelScope.launch { noterLaPage() }
    }

    public fun pageSuivante() {
        _etat.value.ouverte?.let { allerALaPage(it.page + 1) }
    }

    public fun pagePrecedente() {
        _etat.value.ouverte?.let { allerALaPage(it.page - 1) }
    }

    /**
     * NOTER LA PAGE AFFICHÉE — une fois par page et par visite.
     *
     * L'ÉCHEC EST AVALÉ, et c'est le raisonnement du web repris tel quel :
     * noter une page est un effet de bord de la lecture, pas le but de
     * l'enfant. Une barre d'avancement qui ne bouge pas est un petit défaut ;
     * une erreur au milieu d'un texte est une interruption. La base garde le
     * compte qu'elle a.
     */
    private suspend fun noterLaPage() {
        val ouverte = _etat.value.ouverte ?: return
        if (ouverte.page in ouverte.notees) return
        _etat.update { it.copy(ouverte = ouverte.copy(notees = ouverte.notees + ouverte.page)) }
        try {
            passerelle.noterLaPage(
                idDeLEnfant = idDeLEnfant,
                type = ouverte.entree.type,
                idDeLaRessource = ouverte.entree.idDeLaRessource,
                page = ouverte.page,
                locale = locale,
            )
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (ignore: RefusDuServeur) {
            // Volontairement muet : voir l'en-tête de cette fonction.
        }
    }

    // ------------------------------------------------------------- le confort

    public fun ouvrirLesReglages() {
        _etat.update { it.copy(reglagesOuverts = true) }
    }

    public fun fermerLesReglages() {
        _etat.update { it.copy(reglagesOuverts = false) }
    }

    /**
     * RÉGLER LE CONFORT : l'écran suit tout de suite, la base tranche ensuite.
     *
     * L'affichage n'attend pas le réseau — un enfant qui agrandit le texte doit
     * le voir grandir. Puis `set_reading_preferences` rend CE QU'ELLE A RETENU,
     * et c'est cette valeur-là que l'écran garde : si la demande sortait des
     * bornes, l'enfant voit où elle s'arrête, sans qu'une seule borne soit
     * écrite ici.
     *
     * Un enregistrement perdu ne pose pas d'erreur au milieu d'une lecture : le
     * réglage vaut pour cette séance, et la base le reprendra au prochain
     * geste.
     */
    public fun appliquerLeConfort(confort: ConfortDeLecture) {
        _etat.update { it.copy(confort = confort) }
        viewModelScope.launch {
            try {
                passerelle.enregistrerLeConfort(idDeLEnfant, confort)?.let { retenu ->
                    _etat.update { it.copy(confort = retenu) }
                }
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (ignore: RefusDuServeur) {
                // Muet, comme l'avancement : voir `noterLaPage`.
            }
        }
    }

    /**
     * UN CRAN, DEMANDÉ PAR SON NOM (lot A10).
     *
     * LA CORRESPONDANCE CRAN → CHAMP EST ICI, UNE SEULE FOIS, pour les deux
     * écrans de confort : celui du lecteur et celui de l'enfant. Chacun avec
     * son propre `when` aurait donné deux traductions du même geste — et le
     * jour où un cran s'ajoute, un seul des deux écrans l'aurait enregistré.
     *
     * `pas` vaut −1 ou +1 : c'est un GESTE, pas une valeur. Ce que le geste
     * vaut est dans `ConfortDeLecture` (`PAS_INTERLIGNE`, …), et ce que la base
     * en retient est dans `set_reading_preferences`.
     */
    public fun regler(cran: CranDeConfort, pas: Double) {
        when (cran) {
            CranDeConfort.TAILLE -> if (pas < 0) plusPetit() else plusGrand()
            CranDeConfort.INTERLIGNE -> interligne(pas)
            CranDeConfort.LETTRES -> lettres(pas)
            CranDeConfort.VITESSE -> vitesse(pas)
        }
    }

    /** Une taille choisie par son nom, dans l'écran de réglages. */
    public fun choisirLaTaille(taille: Double): Unit =
        appliquerLeConfort(_etat.value.confort.copy(taille = taille))

    public fun plusGrand(): Unit = appliquerLeConfort(_etat.value.confort.plusGrand())

    public fun plusPetit(): Unit = appliquerLeConfort(_etat.value.confort.plusPetit())

    public fun interligne(pas: Double): Unit =
        appliquerLeConfort(_etat.value.confort.avecInterligne(pas))

    public fun lettres(pas: Double): Unit =
        appliquerLeConfort(_etat.value.confort.avecLettres(pas))

    public fun vitesse(pas: Double): Unit =
        appliquerLeConfort(_etat.value.confort.avecVitesse(pas))

    public fun basculerLaPoliceDys(): Unit =
        appliquerLeConfort(_etat.value.confort.policeBasculee())

    /**
     * UNE POLICE CHOISIE DANS LA LISTE (lot A10) — l'écran de réglages de
     * l'enfant propose les trois, là où le lecteur BASCULE. Aucune liste n'est
     * vérifiée ici : le type l'est, et `set_reading_preferences` refuse de
     * toute façon une police hors liste.
     */
    public fun choisirLaPolice(police: PoliceDeLecture): Unit =
        appliquerLeConfort(_etat.value.confort.avecPolice(police))

    // ------------------------------------------------------------- mécanique

    private suspend fun confortOuDefaut(): ConfortDeLecture =
        try {
            passerelle.confortDeLecture(idDeLEnfant)
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (ignore: RefusDuServeur) {
            ConfortDeLecture.DEFAUT
        }

    /**
     * Les lectures à reprendre sont un CONFORT, pas le contenu : si
     * `resume_reading` refuse, la bibliothèque reste entière et l'enfant y
     * retrouve ses textes. On ne pose donc pas d'erreur pour ça.
     */
    private suspend fun reprisesOuRien(): List<EntreeDeBibliotheque> =
        try {
            passerelle.reprendreLaLecture(idDeLEnfant, locale)
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (ignore: RefusDuServeur) {
            emptyList()
        }

    /** Même forme que `SerieViewModel`, et pour les mêmes raisons. */
    private suspend fun appel(bloc: suspend () -> Unit): Boolean {
        _etat.update { it.copy(enCoursDAppel = true) }
        return try {
            bloc()
            _etat.update { it.copy(cleDErreur = null, enCoursDAppel = false) }
            true
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (refus: RefusDuServeur) {
            _etat.update { it.copy(cleDErreur = refus.cle, enCoursDAppel = false) }
            false
        }
    }

    public companion object {
        public fun fabrique(
            passerelle: PasserelleEnfant,
            idDeLEnfant: String,
            locale: OverlearnLocale,
        ): ViewModelProvider.Factory = object : ViewModelProvider.Factory {
            @Suppress("UNCHECKED_CAST")
            override fun <T : ViewModel> create(modelClass: Class<T>): T =
                LectureViewModel(passerelle, idDeLEnfant, locale) as T
        }
    }
}
