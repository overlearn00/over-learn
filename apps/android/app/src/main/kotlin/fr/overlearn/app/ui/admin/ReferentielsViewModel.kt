package fr.overlearn.app.ui.admin

import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.changerLeStatut
import fr.overlearn.app.donnees.comptesDesNiveaux
import fr.overlearn.app.donnees.deplacerUneQuestion
import fr.overlearn.app.donnees.ficheDeReferentiel
import fr.overlearn.app.donnees.motifNonPubliable
import fr.overlearn.app.donnees.motifNonSupprimable
import fr.overlearn.app.donnees.rangLePlusHaut
import fr.overlearn.app.donnees.referentiel
import fr.overlearn.app.donnees.reglagesDePublication
import fr.overlearn.app.donnees.supprimer
import fr.overlearn.core.admin.ComptesDesNiveaux
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FicheDeReferentiel
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDeReferentiel
import fr.overlearn.core.admin.Referentiel
import fr.overlearn.core.admin.ReglagesDePublication
import fr.overlearn.core.admin.StatutDeContenu
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope

public data class EtatDesReferentiels(
    val referentiel: Referentiel? = null,
    /** `null` : pas encore lues, ce qui n'est pas une liste vide. */
    val fiches: List<FicheDeReferentiel>? = null,
    /** Les matières qu'une condition cite, ou les badges qui débloquent une pièce. */
    val citees: List<FicheDeReferentiel> = emptyList(),
    val comptes: ComptesDesNiveaux = ComptesDesNiveaux(),
    val reglages: ReglagesDePublication = ReglagesDePublication(),
    /** Pourquoi la base refuserait : de publier, ou de supprimer une question. */
    val motifs: Map<String, String?> = emptyMap(),
    override val ouvert: String? = null,
    val estUneCreation: Boolean = false,
    /** `null` devant la liste, et tant que la fiche n'est pas lue. */
    val formulaire: FormulaireDEquipe? = null,
    override val suivi: SuiviDEcran = SuiviDEcran(),
) : EtatSuivi<EtatDesReferentiels> {
    override val entree: EntreeDAdministration? get() = referentiel?.entree
    override fun avecSuivi(suivi: SuiviDEcran): EtatDesReferentiels = copy(suivi = suivi)

    val estUneFiche: Boolean get() = estUneCreation || ouvert != null
    val fiche: FicheDeReferentiel? get() = fiches?.firstOrNull { it.cle == ouvert }
}

/**
 * MATIÈRES, NIVEAUX, THÈMES, BADGES, AVATAR ET QUESTIONS FRÉQUENTES (lot A3).
 *
 * Ces listes sont courtes : elles se lisent en entier, et la fiche ouverte est une
 * de leurs lignes. Aucune règle ici ; ce qui les distingue vit dans [Referentiel]
 * et [RedactionDeReferentiel].
 */
public class ReferentielsViewModel(
    private val passerelle: PasserelleEquipe,
) : ModeleDEquipe<EtatDesReferentiels>(EtatDesReferentiels()) {

    private data class CleDeSaisie(val referentiel: Referentiel, val cle: String?)

    /** Ce qui est tapé et pas enregistré survit à un retour à la liste. */
    private val saisies = mutableMapOf<CleDeSaisie, FormulaireDEquipe>()

    // ------------------------------------------------------------ navigation

    /** La liste, depuis son début : c'est ce que promet le menu. */
    public fun arriver(referentiel: Referentiel) {
        aller(EtatDesReferentiels(referentiel = referentiel))
        charger()
    }

    /** La même, sauf si elle est déjà là (voir `ContenuViewModel.assurer`). */
    public fun assurer(referentiel: Referentiel) {
        if (etat.value.referentiel != referentiel) arriver(referentiel)
    }

    public fun nouveau() {
        aller(etat.value.copy(ouvert = null, estUneCreation = true).avecSaisie())
        charger()
    }

    public fun ouvrir(cle: String) {
        aller(etat.value.copy(ouvert = cle, estUneCreation = false).avecSaisie())
        charger()
    }

    public fun retour() {
        versLaListe(cleDeSucces = null)
    }

    private fun versLaListe(cleDeSucces: String?) {
        aller(etat.value.copy(ouvert = null, estUneCreation = false, formulaire = null))
        charger(cleDeSucces)
    }

    // -------------------------------------------------------------- lectures

    /** UN MOTIF NON LU N'EST PAS « PRÊT À PUBLIER » : son échec est celui de l'écran. */
    override fun charger(cleDeSucces: String?) {
        val referentiel = etat.value.referentiel ?: return
        lire(cleDeSucces) {
            coroutineScope {
                val citees = async {
                    when (referentiel) {
                        Referentiel.BADGE -> passerelle.referentiel(Referentiel.MATIERE)
                        Referentiel.AVATAR -> passerelle.referentiel(Referentiel.BADGE)
                        else -> emptyList()
                    }
                }
                val comptes = async {
                    if (referentiel == Referentiel.NIVEAU) {
                        passerelle.comptesDesNiveaux()
                    } else {
                        ComptesDesNiveaux()
                    }
                }
                val reglages = async {
                    if (referentiel.entite == null) {
                        ReglagesDePublication()
                    } else {
                        passerelle.reglagesDePublication()
                    }
                }
                val fiches = passerelle.referentiel(referentiel)
                val lu = EtatDesReferentiels(
                    fiches = fiches,
                    citees = citees.await(),
                    comptes = comptes.await(),
                    reglages = reglages.await(),
                    motifs = motifs(referentiel, fiches),
                )
                changer {
                    it.copy(
                        fiches = lu.fiches,
                        citees = lu.citees,
                        comptes = lu.comptes,
                        reglages = lu.reglages,
                        motifs = lu.motifs,
                    ).avecSaisie()
                }
            }
            if (etat.value.ouvert != null && etat.value.fiche == null) {
                throw RefusDuServeur(INTROUVABLE)
            }
        }
    }

    /** Un appel par ligne, comme sur le site : ces listes tiennent sur un écran. */
    private suspend fun motifs(
        referentiel: Referentiel,
        fiches: List<FicheDeReferentiel>,
    ): Map<String, String?> {
        val entite = referentiel.entite ?: return emptyMap()
        val publier = referentiel.ditPourquoiPublier
        if (!publier && referentiel != Referentiel.QUESTION) return emptyMap()
        return coroutineScope {
            fiches.map { fiche ->
                async {
                    val cle = fiche.cle
                    cle to if (publier) {
                        passerelle.motifNonPubliable(entite, cle)
                    } else {
                        passerelle.motifNonSupprimable(entite, cle)
                    }
                }
            }.awaitAll().toMap()
        }
    }

    // ---------------------------------------------------------------- saisie

    private fun EtatDesReferentiels.cleDeSaisie(): CleDeSaisie? =
        referentiel?.takeIf { estUneFiche }?.let { CleDeSaisie(it, ouvert) }

    /** Le formulaire de la fiche lue, et par-dessus ce qui était en cours. */
    private fun EtatDesReferentiels.avecSaisie(): EtatDesReferentiels {
        val cle = cleDeSaisie() ?: return copy(formulaire = null)
        val fiche = fiche
        if (fiche == null && !estUneCreation) return copy(formulaire = null)
        val lu = RedactionDeReferentiel.formulaire(cle.referentiel, fiche)
        return copy(formulaire = saisies[cle]?.let(lu::reprendre) ?: lu)
    }

    /** Rien ne se tape pendant qu'un enregistrement part : ce serait perdu. */
    public fun saisir(formulaire: FormulaireDEquipe) {
        if (etat.value.suivi.enEcriture) return
        val cle = etat.value.cleDeSaisie() ?: return
        if (formulaire.estModifie) saisies[cle] = formulaire else saisies.remove(cle)
        changer { it.copy(formulaire = formulaire, suivi = it.suivi.copy(cleDeSucces = null)) }
    }

    public fun annulerLaSaisie() {
        etat.value.formulaire?.let { saisir(it.annuler()) }
    }

    // -------------------------------------------------------------- écritures

    public fun enregistrer() {
        val avant = etat.value
        val referentiel = avant.referentiel ?: return
        val formulaire = avant.formulaire ?: return
        val cle = avant.cleDeSaisie() ?: return
        val succes = when {
            referentiel == Referentiel.QUESTION -> "admin.faq.saved"
            avant.estUneCreation -> "admin.created"
            else -> "admin.saved"
        }
        ecrire(
            cleDeSucces = succes,
            suite = { versLaListe(succes) },
            // La saisie ne bouge pas : le message, et son reproche sous chaque champ.
            refuser = { ici, refus ->
                val reproches = refus.champs.associateWith { refus.cle }
                ici.copy(formulaire = formulaire.refuser(refus.cle, reproches))
            },
        ) {
            ecrireLaFiche(referentiel, avant.ouvert, formulaire)
            saisies.remove(cle)
        }
    }

    private suspend fun ecrireLaFiche(
        referentiel: Referentiel,
        cle: String?,
        formulaire: FormulaireDEquipe,
    ) {
        // LA LIGNE EST RELUE JUSTE AVANT : c'est d'elle que viennent les autres langues.
        val actuel = cle?.let {
            passerelle.ficheDeReferentiel(referentiel, it) ?: throw RefusDuServeur(INTROUVABLE)
        }
        val rang = if (cle == null && referentiel == Referentiel.QUESTION) {
            RedactionDeReferentiel.rangSuivant(passerelle.rangLePlusHaut(referentiel))
        } else {
            0
        }
        when (val texte = RedactionDeReferentiel.rediger(referentiel, formulaire, actuel, rang)) {
            is Redaction.Refusee -> throw SaisieRefusee(texte)
            is Redaction.Prete -> if (cle == null) {
                val entite = referentiel.entite ?: throw RefusDuServeur(INTROUVABLE)
                passerelle.creer(entite, texte.valeurs)
            } else {
                passerelle.modifier(referentiel.table, texte.valeurs, referentiel.colonneId, cle)
            }
        }
    }

    public fun changerLeStatut(cle: String, vers: StatutDeContenu) {
        val entite = etat.value.referentiel?.entite ?: return
        ecrire("admin.statusChanged") { passerelle.changerLeStatut(entite, cle, vers) }
    }

    public fun deplacer(cle: String, versLeHaut: Boolean) {
        ecrire("admin.faq.moved") { passerelle.deplacerUneQuestion(cle, versLeHaut) }
    }

    public fun supprimer(cle: String) {
        val referentiel = etat.value.referentiel ?: return
        val entite = referentiel.entite ?: return
        ecrire(
            cleDeSucces = "admin.faq.deleted",
            suite = { versLaListe("admin.faq.deleted") },
        ) {
            passerelle.supprimer(entite, cle)
            saisies.remove(CleDeSaisie(referentiel, cle))
        }
    }
}
