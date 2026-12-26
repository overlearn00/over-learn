package fr.overlearn.app.ui.admin

import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.publierLeTexteLegal
import fr.overlearn.app.donnees.texteLegal
import fr.overlearn.app.donnees.textesLegaux
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDeTexteLegal
import fr.overlearn.core.admin.VersionLegale

public data class EtatDesTextesLegaux(
    override val entree: EntreeDAdministration? = null,
    val versions: List<VersionLegale>? = null,
    override val ouvert: String? = null,
    val estUneCreation: Boolean = false,
    /** `null` devant la liste, tant que la version n'est pas lue, ou publiée. */
    val formulaire: FormulaireDEquipe? = null,
    override val suivi: SuiviDEcran = SuiviDEcran(),
) : EtatSuivi<EtatDesTextesLegaux> {
    override fun avecSuivi(suivi: SuiviDEcran): EtatDesTextesLegaux = copy(suivi = suivi)

    val estUneFiche: Boolean get() = estUneCreation || ouvert != null
    val version: VersionLegale? get() = versions?.firstOrNull { it.id == ouvert }
}

/**
 * CONDITIONS ET CONFIDENTIALITÉ (lot A5).
 *
 * PUBLIER EST IRRÉVERSIBLE. La version qui part est donc celle qui est à l'écran : rien
 * de tapé et pas enregistré, et rien qu'un collègue ait changé depuis la lecture.
 */
public class TextesLegauxViewModel(
    private val passerelle: PasserelleEquipe,
) : ModeleDEquipe<EtatDesTextesLegaux>(EtatDesTextesLegaux()) {

    /** La clé `null` est celle de la nouvelle version. */
    private val saisies = mutableMapOf<String?, FormulaireDEquipe>()

    public fun arriver() {
        aller(EtatDesTextesLegaux(entree = EntreeDAdministration.TEXTES_LEGAUX))
        charger()
    }

    public fun assurer() {
        if (etat.value.entree == null) arriver()
    }

    public fun nouvelle() {
        aller(etat.value.copy(ouvert = null, estUneCreation = true).avecSaisie())
        charger()
    }

    public fun ouvrir(id: String) {
        aller(etat.value.copy(ouvert = id, estUneCreation = false).avecSaisie())
        charger()
    }

    public fun retour() {
        versLaListe(cleDeSucces = null)
    }

    private fun versLaListe(cleDeSucces: String?) {
        aller(etat.value.copy(ouvert = null, estUneCreation = false, formulaire = null))
        charger(cleDeSucces)
    }

    override fun charger(cleDeSucces: String?) {
        lire(cleDeSucces) {
            val versions = passerelle.textesLegaux()
            changer { it.copy(versions = versions).avecSaisie() }
            if (etat.value.ouvert != null && etat.value.version == null) {
                throw RefusDuServeur(INTROUVABLE)
            }
        }
    }

    private fun EtatDesTextesLegaux.avecSaisie(): EtatDesTextesLegaux {
        val version = version
        if (!estUneCreation && (version == null || version.estPubliee)) {
            return copy(formulaire = null)
        }
        val lu = RedactionDeTexteLegal.formulaire(version)
        return copy(formulaire = saisies[ouvert]?.let(lu::reprendre) ?: lu)
    }

    public fun saisir(formulaire: FormulaireDEquipe) {
        val avant = etat.value
        if (avant.suivi.enEcriture || !avant.estUneFiche) return
        if (formulaire.estModifie) {
            saisies[avant.ouvert] = formulaire
        } else {
            saisies.remove(avant.ouvert)
        }
        changer { it.copy(formulaire = formulaire, suivi = it.suivi.copy(cleDeSucces = null)) }
    }

    public fun annulerLaSaisie() {
        etat.value.formulaire?.let { saisir(it.annuler()) }
    }

    public fun enregistrer() {
        val id = etat.value.ouvert
        val formulaire = etat.value.formulaire ?: return
        val succes = if (id == null) "admin.created" else "admin.saved"
        ecrire(
            cleDeSucces = succes,
            // Une correction reste ouverte : la publier est le geste suivant.
            suite = { if (id == null) versLaListe(succes) else charger(succes) },
            refuser = { ici, refus ->
                val reproches = refus.champs.associateWith { refus.cle }
                ici.copy(formulaire = formulaire.refuser(refus.cle, reproches))
            },
        ) {
            // Relue juste avant : c'est d'elle que viennent les autres langues.
            val actuelle = id?.let {
                passerelle.texteLegal(it) ?: throw RefusDuServeur(INTROUVABLE)
            }
            when (val texte = RedactionDeTexteLegal.rediger(formulaire, actuelle)) {
                is Redaction.Refusee -> throw SaisieRefusee(texte)
                is Redaction.Prete -> if (id == null) {
                    passerelle.creer(EntiteDeContenu.TEXTE_LEGAL, texte.valeurs)
                } else {
                    passerelle.modifier(
                        EntiteDeContenu.TEXTE_LEGAL.table, texte.valeurs, "id", id,
                    )
                }
            }
            saisies.remove(id)
        }
    }

    public fun publier() {
        val montree = etat.value.version ?: return
        if (montree.estPubliee || etat.value.formulaire?.estModifie != false) return
        ecrire(
            cleDeSucces = "admin.statusChanged",
            suite = { versLaListe("admin.statusChanged") },
        ) {
            val actuelle = passerelle.texteLegal(montree.id) ?: throw RefusDuServeur(INTROUVABLE)
            if (!actuelle.estEncore(montree)) {
                throw RefusDuServeur("admin.legal.publish.changed")
            }
            passerelle.publierLeTexteLegal(montree.id)
        }
    }
}
