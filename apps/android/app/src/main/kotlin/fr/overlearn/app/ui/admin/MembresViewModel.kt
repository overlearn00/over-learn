package fr.overlearn.app.ui.admin

import fr.overlearn.app.donnees.PasserelleDuSite
import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.equipe
import fr.overlearn.app.donnees.retirerLeRole
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.MembreDEquipe
import fr.overlearn.core.admin.PointDEntree
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDInvitation
import fr.overlearn.core.admin.ReponseDuSite

public data class EtatDesMembres(
    override val entree: EntreeDAdministration? = null,
    /** `null` : pas lue, ou plus sûre. L'invitation attend qu'elle le soit. */
    val membres: List<MembreDEquipe>? = null,
    val formulaire: FormulaireDEquipe = RedactionDInvitation.VIDE,
    override val suivi: SuiviDEcran = SuiviDEcran(),
) : EtatSuivi<EtatDesMembres> {
    override val ouvert: String? get() = null
    override fun avecSuivi(suivi: SuiviDEcran): EtatDesMembres = copy(suivi = suivi)
}

/** L'équipe : qui en est, inviter, retirer (lot A5). */
public class MembresViewModel(
    private val passerelle: PasserelleEquipe,
    private val site: PasserelleDuSite?,
    /** Le membre connecté : retirer son propre rôle fait quitter l'administration. */
    private val moi: () -> String?,
) : ModeleDEquipe<EtatDesMembres>(EtatDesMembres()) {

    public fun arriver() {
        aller(EtatDesMembres(entree = EntreeDAdministration.EQUIPE))
        charger()
    }

    public fun assurer() {
        if (etat.value.entree == null) arriver()
    }

    /** L'adresse tapée ne reste pas en quittant l'écran. */
    public fun oublier() {
        aller(EtatDesMembres())
    }

    override fun charger(cleDeSucces: String?) {
        lire(cleDeSucces) {
            val membres = passerelle.equipe()
            changer {
                it.copy(
                    membres = membres,
                    formulaire = RedactionDInvitation.VIDE.reprendre(it.formulaire),
                )
            }
        }
    }

    public fun saisir(formulaire: FormulaireDEquipe) {
        if (etat.value.suivi.enEcriture) return
        changer { it.copy(formulaire = formulaire, suivi = it.suivi.copy(cleDeSucces = null)) }
    }

    /**
     * SANS RÉPONSE, L'INVITATION A PU PARTIR. La liste est relue avant de proposer un
     * nouvel essai : si elle ne se lit pas, le bouton reste fermé.
     */
    public fun inviter() {
        val site = site ?: return
        val formulaire = etat.value.formulaire
        if (etat.value.membres == null) return
        var succes: String? = null
        ecrire(
            cleDeSucces = null,
            suite = { charger(succes) },
            refuser = { ici, refus ->
                val reproches = refus.champs.associateWith { refus.cle }
                ici.copy(formulaire = ici.formulaire.refuser(refus.cle, reproches))
            },
        ) {
            val demande = when (val texte = RedactionDInvitation.rediger(formulaire)) {
                is Redaction.Refusee -> throw SaisieRefusee(texte)
                is Redaction.Prete -> texte.valeurs
            }
            val reponse = site.appeler(PointDEntree.INVITATION, demande)
            if (reponse is ReponseDuSite.Faite) {
                succes = reponse.cle
                changer { it.copy(formulaire = RedactionDInvitation.VIDE) }
            } else {
                changer { it.copy(membres = null) }
                val relus = try {
                    passerelle.equipe()
                } catch (_: RefusDuServeur) {
                    null
                }
                changer { it.copy(membres = relus) }
                throw RefusDuServeur(
                    (reponse as? ReponseDuSite.Refusee ?: ReponseDuSite.PERDUE).cle,
                )
            }
        }
    }

    /** [partir] : la personne a retiré son propre rôle, elle quitte l'administration. */
    public fun retirer(membre: MembreDEquipe, partir: () -> Unit) {
        val succes = "admin.team.revoked"
        val surSoi = membre.id == moi()
        ecrire(
            cleDeSucces = succes,
            suite = { if (!surSoi) charger(succes) },
        ) {
            passerelle.retirerLeRole(membre.id)
            // Ici, et non dans la suite : elle n'a pas lieu si l'écran a changé entre-temps.
            if (surSoi) partir()
        }
    }
}
