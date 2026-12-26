package fr.overlearn.app.ui.admin

import fr.overlearn.app.donnees.PasserelleDuSite
import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.deplacerLHeure
import fr.overlearn.app.donnees.etatDeSimulation
import fr.overlearn.app.donnees.famillesDeTest
import fr.overlearn.app.donnees.lignesDEnfant
import fr.overlearn.app.donnees.referentiel
import fr.overlearn.app.donnees.remettreAZero
import fr.overlearn.app.donnees.supprimerLaDemonstration
import fr.overlearn.app.donnees.vueDeLEnfant
import fr.overlearn.core.admin.ContenuDeDemoRetire
import fr.overlearn.core.admin.DecalageDeTest
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.EtatDeSimulation
import fr.overlearn.core.admin.FamilleDeTest
import fr.overlearn.core.admin.FicheDeReferentiel
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.PointDEntree
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDeFamilleDeTest
import fr.overlearn.core.admin.Referentiel
import fr.overlearn.core.admin.ReponseDuSite
import fr.overlearn.core.admin.VueDeLEnfant
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope

public data class EtatDesSimulations(
    override val entree: EntreeDAdministration? = null,
    /** `null` : pas encore lu. Les outils ne se montrent que s'ils sont ouverts. */
    val outils: EtatDeSimulation? = null,
    val familles: List<FamilleDeTest>? = null,
    val niveaux: List<FicheDeReferentiel> = emptyList(),
    /** Le décalage tapé pour chaque famille, par identifiant. */
    val decalages: FormulaireDEquipe = FormulaireDEquipe(),
    val lignes: Int = 1,
    /** La famille à créer. NI MOT DE PASSE NI CODE : voir [SimulationViewModel.creer]. */
    val creation: FormulaireDEquipe? = null,
    /** L'enfant dont on regarde l'écran. */
    override val ouvert: String? = null,
    val vue: VueDeLEnfant? = null,
    /** La forme de chaque pièce d'avatar. */
    val formes: Map<String, String> = emptyMap(),
    val retire: ContenuDeDemoRetire? = null,
    override val suivi: SuiviDEcran = SuiviDEcran(),
) : EtatSuivi<EtatDesSimulations> {
    override fun avecSuivi(suivi: SuiviDEcran): EtatDesSimulations = copy(suivi = suivi)
}

/** Les outils de simulation : familles de test et contenu de démonstration (lot A5). */
public class SimulationViewModel(
    private val passerelle: PasserelleEquipe,
    private val site: PasserelleDuSite?,
) : ModeleDEquipe<EtatDesSimulations>(EtatDesSimulations()) {

    // ------------------------------------------------------------ navigation

    public fun arriver() {
        aller(EtatDesSimulations(entree = EntreeDAdministration.SIMULATION))
        charger()
    }

    public fun assurer() {
        if (etat.value.entree == null) arriver()
    }

    public fun oublier() {
        aller(EtatDesSimulations())
    }

    public fun nouvelleFamille() {
        val lignes = etat.value.lignes
        aller(
            etat.value.copy(
                creation = RedactionDeFamilleDeTest.formulaire(lignes), retire = null,
            ),
        )
    }

    public fun voirLEnfant(id: String) {
        aller(etat.value.copy(ouvert = id, vue = null, retire = null))
        charger()
    }

    public fun retour() {
        versLaListe(cleDeSucces = null)
    }

    private fun versLaListe(cleDeSucces: String?) {
        aller(etat.value.copy(ouvert = null, vue = null, creation = null, retire = null))
        charger(cleDeSucces)
    }

    // -------------------------------------------------------------- lectures

    override fun charger(cleDeSucces: String?) {
        val enfant = etat.value.ouvert
        lire(cleDeSucces) { if (enfant == null) lireLesFamilles() else lireLEnfant(enfant) }
    }

    /** OUTILS FERMÉS : rien d'autre n'est demandé, et l'écran ne montre que sa phrase. */
    private suspend fun lireLesFamilles() {
        val outils = passerelle.etatDeSimulation()
        if (!outils.ouverte) {
            changer { it.copy(outils = outils, familles = null, creation = null) }
            return
        }
        coroutineScope {
            val niveaux = async { passerelle.referentiel(Referentiel.NIVEAU) }
            val lignes = async { passerelle.lignesDEnfant() }
            val familles = passerelle.famillesDeTest()
            val lus = niveaux.await()
            val nombre = lignes.await()
            changer {
                it.copy(
                    outils = outils,
                    familles = familles,
                    niveaux = lus,
                    lignes = nombre,
                    decalages = decalages(familles).reprendre(it.decalages),
                )
            }
        }
    }

    private fun decalages(familles: List<FamilleDeTest>) = FormulaireDEquipe(
        familles.associate { it.id to DecalageDeTest.enJours(it.decalage) },
    )

    private suspend fun lireLEnfant(enfant: String) {
        coroutineScope {
            val pieces = async { passerelle.referentiel(Referentiel.AVATAR) }
            val vue = passerelle.vueDeLEnfant(enfant) ?: throw RefusDuServeur(INTROUVABLE)
            val formes = pieces.await().associate { it.cle to it.forme.orEmpty() }
            changer { it.copy(vue = vue, formes = formes) }
        }
    }

    // ------------------------------------------------------ familles de test

    public fun saisirLaFamille(formulaire: FormulaireDEquipe) {
        if (etat.value.suivi.enEcriture) return
        changer { it.copy(creation = formulaire) }
    }

    public fun saisirUnDecalage(formulaire: FormulaireDEquipe) {
        if (etat.value.suivi.enEcriture) return
        changer { it.copy(decalages = formulaire, suivi = it.suivi.copy(cleDeSucces = null)) }
    }

    /**
     * LE MOT DE PASSE ET LE CODE PARENTAL TRAVERSENT CETTE FONCTION, RIEN DE PLUS. Ils
     * n'entrent ni dans l'état, ni dans un brouillon, ni dans un journal.
     *
     * Rend `true` si la demande est partie : l'écran vide alors les deux champs, quelle
     * que soit la réponse. Un champ mal rempli ne part pas.
     */
    public fun creer(motDePasse: String, codeParental: String): Boolean {
        val site = site ?: return false
        val avant = etat.value
        val formulaire = avant.creation ?: return false
        if (avant.suivi.enCours) return false
        val demande = when (
            val texte = RedactionDeFamilleDeTest.rediger(
                formulaire, avant.lignes, motDePasse, codeParental,
            )
        ) {
            is Redaction.Refusee -> {
                val reproches = texte.champs.associateWith { texte.cle }
                changer { it.copy(creation = formulaire.refuser(texte.cle, reproches)) }
                return false
            }
            is Redaction.Prete -> texte.valeurs
        }
        val succes = "admin.simulation.created"
        ecrire(
            cleDeSucces = succes,
            suite = { versLaListe(succes) },
            refuser = { ici, refus ->
                ici.copy(creation = formulaire.refuser(refus.cle))
            },
        ) {
            val reponse = site.appeler(PointDEntree.FAMILLE_DE_TEST, demande)
            if (reponse !is ReponseDuSite.Faite) {
                throw RefusDuServeur(
                    (reponse as? ReponseDuSite.Refusee ?: ReponseDuSite.PERDUE).cle,
                )
            }
        }
        return true
    }

    public fun deplacerLHeure(famille: String) {
        val saisie = etat.value.decalages[famille]
        geste(
            cleDeSucces = HEURE_DEPLACEE,
            refuser = { ici, refus ->
                ici.copy(
                    decalages = ici.decalages.refuser(refus.cle, mapOf(famille to refus.cle)),
                )
            },
        ) {
            val secondes = DecalageDeTest.enSecondes(saisie) ?: throw SaisieRefusee(
                Redaction.Refusee(
                    if (saisie.isBlank()) "common.required" else "error.generic",
                    listOf(famille),
                ),
            )
            passerelle.deplacerLHeure(famille, secondes)
            changer { it.copy(decalages = it.decalages.accepter(famille)) }
        }
    }

    public fun revenirALHeureReelle(famille: String) {
        geste(HEURE_DEPLACEE) {
            passerelle.deplacerLHeure(famille, 0)
            changer {
                val remis = it.decalages.avec(famille, DecalageDeTest.enJours(0))
                it.copy(decalages = remis.accepter(famille))
            }
        }
    }

    public fun remettreAZero(famille: String) {
        geste("admin.simulation.wasReset") { passerelle.remettreAZero(famille) }
    }

    /** « Supprimé » sans chiffre laisserait croire que rien n'a bougé. */
    public fun supprimerLaDemonstration() {
        geste(cleDeSucces = null) {
            val retire = passerelle.supprimerLaDemonstration()
            changer { it.copy(retire = retire) }
        }
    }

    /** Un geste de la liste efface le compte rendu du précédent. */
    private fun geste(
        cleDeSucces: String?,
        refuser: (EtatDesSimulations, Redaction.Refusee) -> EtatDesSimulations =
            { ici, refus -> ici.avecSuivi(ici.suivi.copy(cleDErreur = refus.cle)) },
        geste: suspend () -> Unit,
    ) {
        if (etat.value.suivi.enEcriture) return
        changer { it.copy(retire = null) }
        ecrire(cleDeSucces = cleDeSucces, refuser = refuser, geste = geste)
    }

    private companion object {
        const val HEURE_DEPLACEE = "admin.simulation.timeSet"
    }
}
