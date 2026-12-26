package fr.overlearn.app.ui.admin

import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.famille
import fr.overlearn.app.donnees.referentiel
import fr.overlearn.core.admin.DossierDeFamille
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FicheDeReferentiel
import fr.overlearn.core.admin.Referentiel

public data class EtatDesFamilles(
    override val entree: EntreeDAdministration? = null,
    val adresse: String = "",
    /** L'adresse dont l'écran montre le résultat. */
    val cherchee: String? = null,
    val dossier: DossierDeFamille? = null,
    val niveaux: List<FicheDeReferentiel> = emptyList(),
    override val suivi: SuiviDEcran = SuiviDEcran(),
) : EtatSuivi<EtatDesFamilles> {
    override val ouvert: String? get() = null
    override fun avecSuivi(suivi: SuiviDEcran): EtatDesFamilles = copy(suivi = suivi)

    /** Cherchée, et absente. Une lecture qui échoue n'en dit rien. */
    val introuvable: Boolean get() = cherchee != null && dossier == null
}

/**
 * L'ASSISTANCE AUX FAMILLES (lot A5).
 *
 * L'ADRESSE ET LE RÉSULTAT NE VIVENT QU'ICI, en mémoire et pour cet écran : ni
 * brouillon, ni état sauvegardé, ni journal. [oublier] les efface en partant.
 */
public class FamillesViewModel(
    private val passerelle: PasserelleEquipe,
) : ModeleDEquipe<EtatDesFamilles>(EtatDesFamilles()) {

    public fun arriver() {
        aller(EtatDesFamilles(entree = EntreeDAdministration.FAMILLES))
        charger()
    }

    public fun assurer() {
        if (etat.value.entree == null) arriver()
    }

    public fun oublier() {
        aller(EtatDesFamilles())
    }

    /** Les noms des niveaux, et rien d'autre : relire ne refait jamais une recherche. */
    override fun charger(cleDeSucces: String?) {
        lire(cleDeSucces) { lireLesNiveaux() }
    }

    private suspend fun lireLesNiveaux() {
        val niveaux = passerelle.referentiel(Referentiel.NIVEAU)
        changer { it.copy(niveaux = niveaux) }
    }

    /** Une autre adresse : le résultat affiché n'est plus le sien. */
    public fun saisir(adresse: String) {
        changer {
            it.copy(
                adresse = adresse,
                cherchee = null,
                dossier = null,
                suivi = it.suivi.copy(cleDErreur = null),
            )
        }
    }

    /** Seulement sur un geste de la personne : chaque recherche est tracée en base. */
    public fun chercher() {
        val adresse = etat.value.adresse.trim()
        if (adresse.isEmpty() || etat.value.suivi.enCours) return
        changer { it.copy(cherchee = null, dossier = null) }
        lire(cleDeSucces = null) {
            val dossier = passerelle.famille(adresse)
            // Une autre adresse a pu être tapée pendant la réponse.
            if (etat.value.adresse.trim() != adresse) return@lire
            changer { it.copy(cherchee = adresse, dossier = dossier) }
            if (etat.value.niveaux.isEmpty()) lireLesNiveaux()
        }
    }
}
