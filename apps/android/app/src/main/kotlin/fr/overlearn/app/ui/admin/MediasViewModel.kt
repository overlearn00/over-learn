package fr.overlearn.app.ui.admin

import android.net.Uri
import fr.overlearn.app.donnees.FichiersDeLAppareil
import fr.overlearn.app.donnees.NettoyeurDImage
import fr.overlearn.app.donnees.PasserelleDImages
import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.aUneImage
import fr.overlearn.app.donnees.changerLeStatut
import fr.overlearn.app.donnees.image
import fr.overlearn.app.donnees.images
import fr.overlearn.app.donnees.motifNonPubliable
import fr.overlearn.app.donnees.reglagesDePublication
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.ImageAEnvoyer
import fr.overlearn.core.admin.ImageDEquipe
import fr.overlearn.core.admin.NettoyageDImage
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDImage
import fr.overlearn.core.admin.ReglagesDePublication
import fr.overlearn.core.admin.StatutDeContenu
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext

public data class EtatDesMedias(
    override val entree: EntreeDAdministration? = null,
    /** `null` : pas encore lues, ce qui n'est pas une liste vide. */
    val images: List<ImageDEquipe>? = null,
    /** Pourquoi la base refuserait de publier chacune, ou `null`. */
    val motifs: Map<String, String?> = emptyMap(),
    val reglages: ReglagesDePublication = ReglagesDePublication(),
    /** La photo choisie, DÉJÀ nettoyée : c'est ce fichier-là qui partira. */
    val choisie: ImageAEnvoyer? = null,
    /** La description de l'image à envoyer. */
    val envoi: FormulaireDEquipe = RedactionDImage.formulaire(null),
    override val ouvert: String? = null,
    /** `null` devant la liste, et tant que la fiche n'est pas lue. */
    val formulaire: FormulaireDEquipe? = null,
    override val suivi: SuiviDEcran = SuiviDEcran(),
) : EtatSuivi<EtatDesMedias> {
    override fun avecSuivi(suivi: SuiviDEcran): EtatDesMedias = copy(suivi = suivi)

    val fiche: ImageDEquipe? get() = images?.firstOrNull { it.id == ouvert }
}

/** LES IMAGES (lot A4) : choisir, nettoyer, envoyer, décrire, publier, supprimer. */
public class MediasViewModel(
    private val passerelle: PasserelleEquipe,
    private val stockage: PasserelleDImages,
    private val fichiers: FichiersDeLAppareil,
) : ModeleDEquipe<EtatDesMedias>(EtatDesMedias()) {

    /** Une description tapée et pas enregistrée survit à un retour à la liste. */
    private val saisies = mutableMapOf<String, FormulaireDEquipe>()

    // ------------------------------------------------------------ navigation

    public fun arriver() {
        aller(EtatDesMedias(entree = EntreeDAdministration.MEDIAS))
        charger()
    }

    public fun assurer() {
        if (etat.value.entree == null) arriver()
    }

    public fun ouvrir(id: String) {
        aller(etat.value.copy(ouvert = id).avecSaisie())
        charger()
    }

    public fun retour() {
        versLaListe(cleDeSucces = null)
    }

    private fun versLaListe(cleDeSucces: String?) {
        aller(etat.value.copy(ouvert = null, formulaire = null))
        charger(cleDeSucces)
    }

    // -------------------------------------------------------------- lectures

    override fun charger(cleDeSucces: String?) {
        lire(cleDeSucces) {
            coroutineScope {
                val reglages = async { passerelle.reglagesDePublication() }
                val images = passerelle.images()
                // Un appel par image, comme sur le site.
                val motifs = images.map {
                    async { it.id to passerelle.motifNonPubliable(EntiteDeContenu.MEDIA, it.id) }
                }.awaitAll().toMap()
                val lus = reglages.await()
                changer { it.copy(images = images, motifs = motifs, reglages = lus).avecSaisie() }
            }
            if (etat.value.ouvert != null && etat.value.fiche == null) {
                throw RefusDuServeur(INTROUVABLE)
            }
        }
    }

    /** Le formulaire de la fiche lue, et par-dessus ce qui était en cours. */
    private fun EtatDesMedias.avecSaisie(): EtatDesMedias {
        val lu = fiche?.let { RedactionDImage.formulaire(it) }
        val enCours = ouvert?.let { saisies[it] }
        return copy(formulaire = if (enCours == null) lu else lu?.reprendre(enCours))
    }

    // ----------------------------------------------------------------- envoi

    /**
     * Lit et nettoie tout de suite : une image illisible se dit au moment du choix,
     * et l'aperçu montre exactement ce qui partira.
     */
    public fun choisir(adresse: Uri, depuisLaPhototheque: Boolean) {
        ecrire(
            cleDeSucces = null,
            suite = { if (etat.value.images == null) charger() },
        ) {
            // « Aucun fichier choisi » ne reste pas sous l'image qu'on vient de choisir.
            changer { it.copy(choisie = null, envoi = it.envoi.copy(cleDuMessage = null)) }
            val original = fichiers.lire(adresse, NettoyageDImage.ORIGINAL_MAXIMUM)
            val nom = if (depuisLaPhototheque) null else fichiers.nom(adresse)
            val image = original?.let {
                withContext(Dispatchers.Default) { NettoyeurDImage.nettoyer(it, nom) }
            } ?: throw RefusDuServeur("admin.media.unreadable")
            changer { it.copy(choisie = image) }
        }
    }

    public fun decrire(formulaire: FormulaireDEquipe) {
        if (etat.value.suivi.enEcriture) return
        changer { it.copy(envoi = formulaire, suivi = it.suivi.copy(cleDeSucces = null)) }
    }

    public fun envoyer() {
        val avant = etat.value
        val description = avant.envoi[RedactionDImage.DESCRIPTION]
        ecrire(
            cleDeSucces = "admin.media.uploaded",
            refuser = { ici, refus ->
                ici.copy(
                    envoi = avant.envoi.refuser(
                        refus.cle, refus.champs.associateWith { refus.cle },
                    ),
                )
            },
        ) {
            val image = avant.choisie
                ?: throw SaisieRefusee(Redaction.Refusee("admin.media.noFile", emptyList()))
            RedactionDImage.reproche(description)?.let { throw SaisieRefusee(it) }
            // Quitter l'administration entre les deux laisserait un fichier sans fiche.
            withContext(NonCancellable) { deposer(image, description) }
            // Ici, et non dans la suite : partie entre-temps, la personne ne doit pas
            // retrouver une image prête à partir une seconde fois.
            changer { it.copy(choisie = null, envoi = RedactionDImage.formulaire(null)) }
        }
    }

    /**
     * LE FICHIER, PUIS LA FICHE, en brouillon. Sans fiche, le fichier est retiré :
     * il serait invisible ici et impossible à supprimer.
     *
     * Un réseau qui coupe peut perdre la RÉPONSE d'une fiche bien créée. On regarde
     * donc avant de retirer, sinon la fiche montrerait une image disparue.
     */
    private suspend fun deposer(image: ImageAEnvoyer, description: String) {
        val chemin = image.chemin()
        stockage.envoyer(chemin, image.octets, image.format)
        try {
            passerelle.creer(EntiteDeContenu.MEDIA, image.fiche(chemin, description))
        } catch (refus: RefusDuServeur) {
            val creee = try {
                passerelle.aUneImage(chemin)
            } catch (_: RefusDuServeur) {
                false
            }
            if (!creee) {
                stockage.retirer(chemin)
                throw refus
            }
        }
    }

    // ----------------------------------------------------------------- fiche

    public fun saisir(formulaire: FormulaireDEquipe) {
        val id = etat.value.ouvert ?: return
        if (etat.value.suivi.enEcriture) return
        if (formulaire.estModifie) saisies[id] = formulaire else saisies.remove(id)
        changer { it.copy(formulaire = formulaire, suivi = it.suivi.copy(cleDeSucces = null)) }
    }

    public fun annulerLaSaisie() {
        etat.value.formulaire?.let { saisir(it.annuler()) }
    }

    public fun enregistrer() {
        val id = etat.value.ouvert ?: return
        val formulaire = etat.value.formulaire ?: return
        ecrire(
            cleDeSucces = "admin.saved",
            suite = { versLaListe("admin.saved") },
            refuser = { ici, refus ->
                val reproches = refus.champs.associateWith { refus.cle }
                ici.copy(formulaire = formulaire.refuser(refus.cle, reproches))
            },
        ) {
            // Relue juste avant : c'est d'elle que viennent les autres langues.
            val actuelle = passerelle.image(id) ?: throw RefusDuServeur(INTROUVABLE)
            when (val texte = RedactionDImage.corriger(formulaire, actuelle)) {
                is Redaction.Refusee -> throw SaisieRefusee(texte)
                is Redaction.Prete -> {
                    val entite = EntiteDeContenu.MEDIA
                    passerelle.modifier(entite.table, texte.valeurs, entite.colonneId, id)
                }
            }
            saisies.remove(id)
        }
    }

    public fun changerLeStatut(id: String, vers: StatutDeContenu) {
        ecrire("admin.statusChanged") {
            passerelle.changerLeStatut(EntiteDeContenu.MEDIA, id, vers)
        }
    }

    /** La fiche, puis le fichier : l'inverse montrerait une image disparue. */
    public fun supprimer(id: String) {
        ecrire(
            cleDeSucces = "admin.media.deleted",
            suite = { versLaListe("admin.media.deleted") },
        ) {
            val actuelle = passerelle.image(id) ?: throw RefusDuServeur(INTROUVABLE)
            withContext(NonCancellable) {
                stockage.supprimerLaFiche(id)
                stockage.retirer(actuelle.path)
            }
            saisies.remove(id)
        }
    }
}
