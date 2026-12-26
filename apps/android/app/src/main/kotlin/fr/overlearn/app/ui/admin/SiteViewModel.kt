package fr.overlearn.app.ui.admin

import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.chercherDesLibelles
import fr.overlearn.app.donnees.choisirLImageDuBandeau
import fr.overlearn.app.donnees.enregistrerUnLibelle
import fr.overlearn.app.donnees.imageDuBandeau
import fr.overlearn.app.donnees.imagesDuSite
import fr.overlearn.app.donnees.libelle
import fr.overlearn.app.donnees.libellesManquants
import fr.overlearn.app.donnees.tousLesLibelles
import fr.overlearn.app.donnees.versionsDuLibelle
import fr.overlearn.core.admin.BandeauDuSite
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.GroupeDuSite
import fr.overlearn.core.admin.ImageDuSite
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.LibelleDInterface
import fr.overlearn.core.admin.LibelleManquant
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.admin.VersionDeLibelle
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope

public data class EtatDuSite(
    /** Les textes d'interface ou le site public : le second mène au premier. */
    override val entree: EntreeDAdministration? = null,
    val langue: LangueDEdition = LangueDEdition.FRANCAIS,

    // ------------------------------------------------- textes d'interface
    val recherche: String = "",
    /** `null` : pas encore lus. */
    val libelles: List<LibelleDInterface>? = null,
    val manquants: List<LibelleManquant> = emptyList(),

    /** La clé du texte ouvert. */
    override val ouvert: String? = null,
    /** Ouvert depuis le site : « Retour » y ramène. */
    val depuisLeSite: Boolean = false,
    /** `null` une fois lu : ce texte n'existe pas dans cette langue. */
    val libelle: LibelleDInterface? = null,
    val francais: LibelleDInterface? = null,
    val versions: List<VersionDeLibelle> = emptyList(),
    /** `null` : le texte n'est pas encore lu. */
    val formulaire: FormulaireDEquipe? = null,

    // -------------------------------------------------------- site public
    /** Tous les textes de la langue, dont chaque page prend les siens. */
    val textes: List<LibelleDInterface>? = null,
    /** La page dépliée. Une à la fois : sept feraient cinquante écrans. */
    val groupe: GroupeDuSite? = null,
    val questionsPubliees: Int = 0,
    val images: List<ImageDuSite> = emptyList(),
    /** L'image du bandeau. Vide : aucune, et c'est un vrai choix. */
    val bandeau: String = "",
    /** Une autre image choisie, pas encore enregistrée. */
    val choixDuBandeau: String? = null,

    override val suivi: SuiviDEcran = SuiviDEcran(),
) : EtatSuivi<EtatDuSite> {
    override fun avecSuivi(suivi: SuiviDEcran): EtatDuSite = copy(suivi = suivi)
}

/** LES TEXTES D'INTERFACE ET LE CONTENU DU SITE PUBLIC (lot A3). */
public class SiteViewModel(
    private val passerelle: PasserelleEquipe,
) : ModeleDEquipe<EtatDuSite>(EtatDuSite()) {

    private data class CleDeSaisie(val cle: String, val langue: LangueDEdition)

    private val saisies = mutableMapOf<CleDeSaisie, FormulaireDEquipe>()

    // ------------------------------------------------------------ navigation

    /** L'écran depuis son début, dans la même langue et avec la même page dépliée. */
    public fun arriver(entree: EntreeDAdministration) {
        val avant = etat.value
        aller(EtatDuSite(entree = entree, langue = avant.langue, groupe = avant.groupe))
        charger()
    }

    public fun assurer(entree: EntreeDAdministration) {
        if (etat.value.entree != entree) arriver(entree)
    }

    public fun chercher(texte: String) {
        aller(etat.value.copy(recherche = texte.trim(), libelles = null))
        charger()
    }

    public fun changerDeLangue(langue: LangueDEdition) {
        if (etat.value.suivi.enEcriture) return
        aller(
            etat.value.copy(
                langue = langue,
                libelles = null,
                manquants = emptyList(),
                textes = null,
                libelle = null,
                francais = null,
                versions = emptyList(),
                formulaire = null,
            ),
        )
        charger()
    }

    public fun ouvrir(cle: String, depuisLeSite: Boolean) {
        aller(
            etat.value.copy(
                entree = EntreeDAdministration.LIBELLES,
                ouvert = cle,
                depuisLeSite = depuisLeSite,
                libelle = null,
                francais = null,
                versions = emptyList(),
                formulaire = null,
            ),
        )
        charger()
    }

    /** Du texte à la recherche, telle qu'elle était. */
    public fun retour() {
        aller(etat.value.copy(ouvert = null, depuisLeSite = false, formulaire = null))
        charger()
    }

    public fun deplier(groupe: GroupeDuSite) {
        changer { it.copy(groupe = groupe.takeIf { choisi -> choisi != it.groupe }) }
    }

    // -------------------------------------------------------------- lectures

    override fun charger(cleDeSucces: String?) {
        val avant = etat.value
        val cle = avant.ouvert
        lire(cleDeSucces) {
            when {
                avant.entree == EntreeDAdministration.SITE -> chargerLeSite(avant.langue)
                cle == null -> chargerLesLibelles(avant.langue, avant.recherche)
                else -> chargerLeLibelle(cle, avant.langue)
            }
        }
    }

    private suspend fun chargerLesLibelles(langue: LangueDEdition, recherche: String) =
        coroutineScope {
            val manquants = async { passerelle.libellesManquants(langue) }
            val libelles = passerelle.chercherDesLibelles(langue, recherche)
            val lus = manquants.await()
            changer { it.copy(libelles = libelles, manquants = lus) }
        }

    private suspend fun chargerLeLibelle(cle: String, langue: LangueDEdition) = coroutineScope {
        val versions = async { passerelle.versionsDuLibelle(cle, langue) }
        val francais = async {
            if (langue.exigee) null else passerelle.libelle(cle, LangueDEdition.FRANCAIS)
        }
        val lu = passerelle.libelle(cle, langue)
        val historique = versions.await()
        val reference = francais.await()
        val vierge = FormulaireDEquipe(mapOf(CHAMP to lu?.value.orEmpty()))
        changer {
            it.copy(
                libelle = lu,
                francais = reference,
                versions = historique,
                formulaire = saisies[CleDeSaisie(cle, langue)]?.let(vierge::reprendre) ?: vierge,
            )
        }
    }

    private suspend fun chargerLeSite(langue: LangueDEdition) = coroutineScope {
        val questions = async {
            passerelle.compter(EntiteDeContenu.QUESTION_FREQUENTE, StatutDeContenu.PUBLIE)
        }
        val images = async { passerelle.imagesDuSite() }
        val bandeau = async { passerelle.imageDuBandeau() }
        val textes = passerelle.tousLesLibelles(langue)
        val lu = EtatDuSite(
            questionsPubliees = questions.await(),
            images = images.await(),
            bandeau = bandeau.await(),
        )
        changer {
            it.copy(
                textes = textes,
                questionsPubliees = lu.questionsPubliees,
                images = lu.images,
                bandeau = lu.bandeau,
            )
        }
    }

    // ------------------------------------------------------ un texte, écrit

    public fun saisir(formulaire: FormulaireDEquipe) {
        val avant = etat.value
        val cle = avant.ouvert?.let { CleDeSaisie(it, avant.langue) } ?: return
        if (avant.suivi.enEcriture) return
        if (formulaire.estModifie) saisies[cle] = formulaire else saisies.remove(cle)
        changer { it.copy(formulaire = formulaire, suivi = it.suivi.copy(cleDeSucces = null)) }
    }

    public fun annulerLaSaisie() {
        etat.value.formulaire?.let { saisir(it.annuler()) }
    }

    public fun enregistrer() {
        val avant = etat.value
        val cle = avant.ouvert ?: return
        val formulaire = avant.formulaire ?: return
        ecrire(
            cleDeSucces = "admin.saved",
            refuser = { ici, refus ->
                val reproches = refus.champs.associateWith { refus.cle }
                ici.copy(formulaire = formulaire.refuser(refus.cle, reproches))
            },
        ) {
            val texte = formulaire[CHAMP].trim()
            if (texte.isEmpty()) {
                throw SaisieRefusee(Redaction.Refusee("admin.error.frRequired", listOf(CHAMP)))
            }
            passerelle.enregistrerUnLibelle(cle, avant.langue, texte)
            saisies.remove(CleDeSaisie(cle, avant.langue))
        }
    }

    // ------------------------------------------------------------ le bandeau

    public fun choisirLeBandeau(id: String) {
        changer {
            it.copy(choixDuBandeau = id, suivi = it.suivi.copy(cleDeSucces = null))
        }
    }

    public fun enregistrerLeBandeau() {
        val choix = etat.value.choixDuBandeau ?: return
        ecrire(cleDeSucces = "admin.saved") {
            // Les images sont relues : celle-ci a pu être dépubliée entre-temps.
            BandeauDuSite.reproche(choix, passerelle.imagesDuSite())
                ?.let { throw RefusDuServeur(it) }
            passerelle.choisirLImageDuBandeau(choix)
            changer { it.copy(choixDuBandeau = null, bandeau = choix) }
        }
    }

    public companion object {
        /** Le seul champ de l'écran d'un texte. */
        internal const val CHAMP: String = "value"
    }
}
