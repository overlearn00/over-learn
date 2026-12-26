package fr.overlearn.app.ui.admin

import androidx.lifecycle.viewModelScope
import fr.overlearn.app.donnees.PasserelleDuSite
import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.formule
import fr.overlearn.app.donnees.formules
import fr.overlearn.app.donnees.modifierLaFormule
import fr.overlearn.app.donnees.motifNonSupprimable
import fr.overlearn.app.donnees.parametres
import fr.overlearn.app.donnees.supprimer
import fr.overlearn.core.admin.ChampsDeFormule
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.EtatsDesFormules
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.FormuleDAbonnement
import fr.overlearn.core.admin.PointDEntree
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDeFormule
import fr.overlearn.core.admin.ReponseDuSite
import fr.overlearn.core.i18n.OverlearnLocale
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

public data class EtatDesFormules(
    override val entree: EntreeDAdministration? = null,
    val formules: List<FormuleDAbonnement>? = null,
    /** `null` : la question est partie, la réponse n'est pas revenue. */
    val etats: EtatsDesFormules? = null,
    /** Pourquoi la base refuserait de supprimer chaque formule. */
    val motifs: Map<String, String?> = emptyMap(),
    override val ouvert: String? = null,
    val estUneCreation: Boolean = false,
    val formulaire: FormulaireDEquipe? = null,
    /** La formule est enregistrée, et il manque quelque chose chez Stripe. */
    val avertissement: String? = null,
    override val suivi: SuiviDEcran = SuiviDEcran(),
) : EtatSuivi<EtatDesFormules> {
    override fun avecSuivi(suivi: SuiviDEcran): EtatDesFormules = copy(suivi = suivi)

    val estUneFiche: Boolean get() = estUneCreation || ouvert != null
    val formule: FormuleDAbonnement? get() = formules?.firstOrNull { it.id == ouvert }
}

/**
 * LES FORMULES D'ABONNEMENT (lot A5). La base d'abord, par le chemin ordinaire ; puis le
 * site, seul à parler à Stripe. DEUX RÉSULTATS : une formule enregistrée que Stripe n'a
 * pas suivie est enregistrée, et l'écran dit ce qui manque.
 */
public class FormulesViewModel(
    private val passerelle: PasserelleEquipe,
    /** `null` : l'adresse du site n'est pas réglée dans cette application. */
    private val site: PasserelleDuSite?,
    langue: String,
) : ModeleDEquipe<EtatDesFormules>(EtatDesFormules()) {

    private val locale = OverlearnLocale.resolve(langue)
    private val saisies = mutableMapOf<String?, FormulaireDEquipe>()
    private var lectureDesEtats: Job? = null

    // ------------------------------------------------------------ navigation

    public fun arriver() {
        aller(EtatDesFormules(entree = EntreeDAdministration.FORMULES))
        charger()
    }

    public fun assurer() {
        if (etat.value.entree == null) arriver()
    }

    public fun nouvelle() {
        aller(
            etat.value.copy(ouvert = null, estUneCreation = true, avertissement = null)
                .avecSaisie(),
        )
        charger()
    }

    public fun ouvrir(id: String) {
        aller(
            etat.value.copy(ouvert = id, estUneCreation = false, avertissement = null)
                .avecSaisie(),
        )
        charger()
    }

    public fun retour() {
        versLaListe(cleDeSucces = null)
    }

    private fun versLaListe(cleDeSucces: String?, avertissement: String? = null) {
        aller(
            etat.value.copy(
                ouvert = null,
                estUneCreation = false,
                formulaire = null,
                avertissement = avertissement,
            ),
        )
        charger(cleDeSucces)
    }

    // -------------------------------------------------------------- lectures

    override fun charger(cleDeSucces: String?) {
        lire(cleDeSucces) {
            val formules = passerelle.formules()
            val motifs = coroutineScope {
                formules.map { une ->
                    async {
                        une.id to passerelle.motifNonSupprimable(EntiteDeContenu.FORMULE, une.id)
                    }
                }.awaitAll().toMap()
            }
            changer { it.copy(formules = formules, motifs = motifs).avecSaisie() }
            if (etat.value.ouvert != null && etat.value.formule == null) {
                throw RefusDuServeur(INTROUVABLE)
            }
        }
        // La fiche ne les montre pas : la liste les relira.
        if (!etat.value.estUneFiche) lireLesEtats()
    }

    /**
     * À PART : le site interroge Stripe, et la liste n'a pas à l'attendre. L'état d'avant
     * s'efface tout de suite, « Synchronisée » ne survit pas à une écriture.
     */
    private fun lireLesEtats() {
        lectureDesEtats?.cancel()
        changer { it.copy(etats = if (site == null) EtatsDesFormules() else null) }
        if (site == null) return
        lectureDesEtats = viewModelScope.launch {
            val reponse = site.appeler(PointDEntree.ETATS_DES_FORMULES)
            changer { it.copy(etats = EtatsDesFormules.depuis(reponse)) }
        }
    }

    // ---------------------------------------------------------------- saisie

    private fun EtatDesFormules.avecSaisie(): EtatDesFormules {
        val formule = formule
        if (!estUneCreation && formule == null) return copy(formulaire = null)
        val lu = RedactionDeFormule.formulaire(formule, locale)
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
        changer { it.copy(formulaire = formulaire) }
    }

    public fun annulerLaSaisie() {
        etat.value.formulaire?.let { saisir(it.annuler()) }
    }

    // -------------------------------------------------------------- écritures

    public fun enregistrer() {
        val id = etat.value.ouvert
        val formulaire = etat.value.formulaire ?: return
        var alignement: ReponseDuSite? = null
        ecrire(
            cleDeSucces = ENREGISTREE,
            suite = {
                when (val reponse = alignement) {
                    // Aucune adresse de site : enregistrée, et rien ne dit qu'elle suit.
                    null -> versLaListe(null, NON_VERIFIEE)
                    is ReponseDuSite.Faite -> versLaListe(reponse.cle)
                    is ReponseDuSite.Refusee -> versLaListe(null, manque(reponse))
                    is ReponseDuSite.Donnees -> versLaListe(null, NON_VERIFIEE)
                }
            },
            refuser = { ici, refus ->
                val reproches = refus.champs.associateWith { refus.cle }
                ici.copy(formulaire = formulaire.refuser(refus.cle, reproches))
            },
        ) {
            ecrireLaFormule(id, formulaire)
            saisies.remove(id)
            alignement = site?.aligner(formulaire[ChampsDeFormule.CODE].trim())
        }
    }

    private suspend fun ecrireLaFormule(id: String?, formulaire: FormulaireDEquipe) {
        // Relue juste avant : c'est d'elle que viennent les autres langues.
        val actuelle = id?.let { passerelle.formule(it) ?: throw RefusDuServeur(INTROUVABLE) }
        val rang = if (id == null) passerelle.formules().size + 1 else 0
        when (val texte = RedactionDeFormule.rediger(formulaire, actuelle, rang)) {
            is Redaction.Refusee -> throw SaisieRefusee(texte)
            is Redaction.Prete -> if (id == null) {
                passerelle.creer(EntiteDeContenu.FORMULE, texte.valeurs)
            } else {
                passerelle.modifierLaFormule(id, texte.valeurs)
            }
        }
    }

    private suspend fun PasserelleDuSite.aligner(code: String): ReponseDuSite =
        appeler(PointDEntree.FORMULE, parametres("code" to code))

    /** Ces deux phrases commencent par « Formule enregistrée » : elles suffisent. */
    private fun manque(refus: ReponseDuSite.Refusee): String =
        refus.cle.takeIf { it == STRIPE_ABSENT || it == STRIPE_REFUSE } ?: NON_VERIFIEE

    /** Le recours d'une formule non synchronisée, dont le paiement est refusé. */
    public fun resynchroniser(code: String) {
        val site = site ?: return
        var succes: String? = null
        gesteDeListe(cleDeSucces = null, suite = { charger(succes) }) {
            when (val reponse = site.aligner(code)) {
                is ReponseDuSite.Faite -> succes = reponse.cle
                is ReponseDuSite.Refusee -> throw RefusDuServeur(reponse.cle)
                is ReponseDuSite.Donnees -> throw RefusDuServeur(ReponseDuSite.PERDUE.cle)
            }
        }
    }

    public fun mettreEnVente(id: String, enVente: Boolean) {
        gesteDeListe(ENREGISTREE) {
            val actuelle = passerelle.formule(id) ?: throw RefusDuServeur(INTROUVABLE)
            if (enVente && actuelle.centimes == null) {
                throw RefusDuServeur("admin.plans.error.activeNeedsAmount")
            }
            passerelle.modifierLaFormule(
                id, JsonObject(mapOf("is_active" to JsonPrimitive(enVente))),
            )
        }
    }

    /** L'ordre est relu juste avant : un collègue a pu passer. */
    public fun deplacer(id: String, versLeHaut: Boolean) {
        gesteDeListe(cleDeSucces = null) {
            FormuleDAbonnement.deplacer(passerelle.formules(), id, versLeHaut)
                .forEach { (formule, rang) ->
                    passerelle.modifierLaFormule(
                        formule, JsonObject(mapOf("sort_order" to JsonPrimitive(rang))),
                    )
                }
        }
    }

    public fun supprimer(id: String) {
        gesteDeListe("admin.deleted") {
            passerelle.supprimer(EntiteDeContenu.FORMULE, id)
            saisies.remove(id)
        }
    }

    /** Un geste de la liste efface l'avertissement du précédent. */
    private fun gesteDeListe(
        cleDeSucces: String?,
        suite: () -> Unit = { charger(cleDeSucces) },
        geste: suspend () -> Unit,
    ) {
        if (etat.value.suivi.enEcriture) return
        changer { it.copy(avertissement = null) }
        ecrire(cleDeSucces = cleDeSucces, suite = suite, geste = geste)
    }

    private companion object {
        const val ENREGISTREE = "admin.plans.saved"
        const val STRIPE_ABSENT = "admin.plans.stripe.skipped"
        const val STRIPE_REFUSE = "admin.plans.stripe.failed"
        const val NON_VERIFIEE = "admin.plans.stripe.unverified"
    }
}
