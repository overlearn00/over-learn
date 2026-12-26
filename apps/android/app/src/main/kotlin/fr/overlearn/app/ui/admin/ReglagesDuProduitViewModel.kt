package fr.overlearn.app.ui.admin

import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.reglageDuProduit
import fr.overlearn.app.donnees.reglagesDuProduit
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.ReglageDuProduit
import kotlinx.serialization.json.JsonObject

public data class EtatDesReglages(
    override val entree: EntreeDAdministration? = null,
    val reglages: List<ReglageDuProduit>? = null,
    /** Un champ par réglage modifiable. */
    val formulaire: FormulaireDEquipe = FormulaireDEquipe(),
    override val suivi: SuiviDEcran = SuiviDEcran(),
) : EtatSuivi<EtatDesReglages> {
    override val ouvert: String? get() = null
    override fun avecSuivi(suivi: SuiviDEcran): EtatDesReglages = copy(suivi = suivi)
}

/**
 * LES RÉGLAGES DU PRODUIT (lot A5). Chacun s'enregistre seul, et les autres saisies en
 * cours restent. Les bornes sont celles de la base : c'est elle qui refuse.
 */
public class ReglagesDuProduitViewModel(
    private val passerelle: PasserelleEquipe,
) : ModeleDEquipe<EtatDesReglages>(EtatDesReglages()) {

    /** Ce qui est tapé et pas enregistré survit à un passage sur un autre écran. */
    public fun arriver() {
        aller(
            EtatDesReglages(
                entree = EntreeDAdministration.REGLAGES,
                formulaire = etat.value.formulaire,
            ),
        )
        charger()
    }

    public fun assurer() {
        if (etat.value.entree == null) arriver()
    }

    override fun charger(cleDeSucces: String?) {
        lire(cleDeSucces) {
            val reglages = passerelle.reglagesDuProduit()
            changer {
                it.copy(
                    reglages = reglages,
                    formulaire = ReglageDuProduit.formulaire(reglages).reprendre(it.formulaire),
                )
            }
        }
    }

    public fun saisir(formulaire: FormulaireDEquipe) {
        if (etat.value.suivi.enEcriture) return
        changer { it.copy(formulaire = formulaire, suivi = it.suivi.copy(cleDeSucces = null)) }
    }

    public fun enregistrer(cle: String) {
        val saisie = etat.value.formulaire[cle]
        ecrire(
            cleDeSucces = "admin.saved",
            // Le reproche se lit sous le réglage : l'écran en porte une trentaine.
            refuser = { ici, refus ->
                ici.copy(formulaire = ici.formulaire.refuser(refus.cle, mapOf(cle to refus.cle)))
            },
        ) {
            // LE RÉGLAGE EST RELU JUSTE AVANT : son champ a pu changer, ou se fermer.
            val actuel = passerelle.reglageDuProduit(cle)
            if (actuel == null || !actuel.estDecrit) throw RefusDuServeur(INTROUVABLE)
            if (!actuel.seModifie) throw RefusDuServeur("error.forbidden")
            val valeur = actuel.lire(saisie) ?: throw SaisieRefusee(
                Redaction.Refusee(
                    if (saisie.isBlank()) "common.required" else "error.generic",
                    listOf(cle),
                ),
            )
            passerelle.modifier(
                ReglageDuProduit.LISTE.table, JsonObject(mapOf("value" to valeur)), "key", cle,
            )
            changer { it.copy(formulaire = it.formulaire.accepter(cle)) }
        }
    }
}
