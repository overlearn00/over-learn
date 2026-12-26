package fr.overlearn.app.ui.admin

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.admin.EtatStripe
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.FormuleDAbonnement
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.vides.VideNomme

internal class GestesDesFormules(
    val assurer: () -> Unit,
    val actualiser: () -> Unit,
    val nouvelle: () -> Unit,
    val ouvrir: (String) -> Unit,
    val retour: () -> Unit,
    val saisir: (FormulaireDEquipe) -> Unit,
    val annulerLaSaisie: () -> Unit,
    val enregistrer: () -> Unit,
    val resynchroniser: (code: String) -> Unit,
    val mettreEnVente: (id: String, enVente: Boolean) -> Unit,
    val deplacer: (id: String, versLeHaut: Boolean) -> Unit,
    val supprimer: (String) -> Unit,
) {
    constructor(modele: FormulesViewModel) : this(
        assurer = modele::assurer,
        actualiser = modele::actualiser,
        nouvelle = modele::nouvelle,
        ouvrir = modele::ouvrir,
        retour = modele::retour,
        saisir = modele::saisir,
        annulerLaSaisie = modele::annulerLaSaisie,
        enregistrer = modele::enregistrer,
        resynchroniser = modele::resynchroniser,
        mettreEnVente = modele::mettreEnVente,
        deplacer = modele::deplacer,
        supprimer = modele::supprimer,
    )
}

/**
 * LES FORMULES D'ABONNEMENT — port de `app/admin/formules/page.tsx`. L'équipe y tient ses
 * prix ; rien ne s'y achète, et le côté famille ne mène pas ici.
 */
@Composable
internal fun FormulesEcran(
    etat: EtatDesFormules,
    langue: String,
    /** L'adresse du site est réglée : l'alignement avec Stripe est possible. */
    avecSite: Boolean,
    gestes: GestesDesFormules,
) {
    LaunchedEffect(Unit) { gestes.assurer() }
    BackHandler(enabled = etat.estUneFiche) { gestes.retour() }
    key(etat.ouvert, etat.estUneCreation) {
        if (etat.estUneFiche) {
            FicheDeFormuleEcran(etat, avecSite, gestes)
        } else {
            ListeDeFormules(etat, langue, avecSite, gestes)
        }
    }
}

@Composable
private fun ListeDeFormules(
    etat: EtatDesFormules,
    langue: String,
    avecSite: Boolean,
    gestes: GestesDesFormules,
) {
    val formules = etat.formules
    CadreDeListe(
        titre = texte("admin.plans.title"),
        etiquette = EtiquettesAdmin.FORMULES,
        messages = {
            MessagesDeContenu(etat.suivi.cleDeSucces, etat.avertissement ?: etat.suivi.cleDErreur)
        },
    ) {
        item(key = "intro") { TexteDAppoint(texte("admin.plans.intro")) }
        item(key = "nouvelle") {
            BoutonPrincipal(
                libelle = texte("admin.plans.new"),
                onClick = gestes.nouvelle,
                etiquetteDeTest = EtiquettesAdmin.NOUVEAU,
            )
        }
        if (!avecSite) item(key = "sans-site") { AdresseDuSiteAbsente() }
        if (etat.etats?.stripe == false) {
            item(key = "sans-stripe") { Avis(texte("admin.plans.stripe.off")) }
        }
        when {
            formules == null -> item(key = "attente") {
                if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
            }
            formules.isEmpty() -> item(key = "vide") {
                EtatVide(VideNomme.ADMIN_FORMULES, EtiquettesAdmin.VIDE)
            }
            else -> items(formules, key = { "ligne-${it.id}" }) {
                CarteDeFormule(it, etat, formules, langue, gestes)
            }
        }
        item(key = "pied") { Actualiser(etat.suivi.enCours, gestes.actualiser) }
    }
}

@Composable
private fun CarteDeFormule(
    formule: FormuleDAbonnement,
    etat: EtatDesFormules,
    formules: List<FormuleDAbonnement>,
    langue: String,
    gestes: GestesDesFormules,
) {
    val nom = formule.nom
    val libre = !etat.suivi.enCours
    CarteDAdministration(Modifier.testTag(EtiquettesAdmin.ligne(formule.id))) {
        TitreDeCarte(nom)
        TexteDAppoint(formule.code)
        Pastilles(formule, etat)
        Text(
            text = formule.prix(OverlearnLocale.resolve(langue))
                ?.let { texte(formule.cleDuPrix, mapOf("price" to it)) }
                ?: texte("admin.plans.amount.none"),
            style = MaterialTheme.typography.titleMedium,
        )
        TexteDAppoint(
            formule.prixStripe?.let { texte("admin.plans.stripe.current", mapOf("price" to it)) }
                ?: texte("admin.plans.stripe.none"),
        )

        LienNomme(
            texte("admin.action.edit"), nom, { gestes.ouvrir(formule.id) },
            EtiquettesAdmin.modifier(formule.id),
        )
        LienNomme(
            geste = texte(if (formule.enVente) "admin.plans.deactivate" else "admin.plans.activate"),
            sujet = nom,
            onClick = { gestes.mettreEnVente(formule.id, !formule.enVente) },
            etiquetteDeTest = EtiquettesAdmin.basculer(formule.id),
            actif = libre,
        )
        // Tant qu'elle n'est pas alignée, le paiement de cette formule est refusé.
        val etats = etat.etats
        if (etats?.stripe == true && etats.etat(formule.code) == EtatStripe.A_ALIGNER) {
            LienNomme(
                texte("admin.plans.resync"), nom, { gestes.resynchroniser(formule.code) },
                EtiquettesAdmin.resynchroniser(formule.id), libre,
            )
        }
        if (formule.id != formules.first().id) {
            LienNomme(
                texte("admin.plans.up"), nom, { gestes.deplacer(formule.id, true) },
                EtiquettesAdmin.monter(formule.id), libre,
            )
        }
        if (formule.id != formules.last().id) {
            LienNomme(
                texte("admin.plans.down"), nom, { gestes.deplacer(formule.id, false) },
                EtiquettesAdmin.descendre(formule.id), libre,
            )
        }
        Suppression(formule, etat, libre, gestes.supprimer)
    }
}

/** L'état en mots, et la couleur ne fait que l'accompagner. */
@Composable
private fun Pastilles(formule: FormuleDAbonnement, etat: EtatDesFormules) {
    val palette = LocalPalette.current
    if (formule.enVente) {
        PastilleDAdministration(
            texte("admin.plans.state.active"), palette.feedbackSuccessFg, palette.feedbackSuccessBg,
        )
    } else {
        PastilleDAdministration(
            texte("admin.plans.state.inactive"), palette.chipFg, palette.chipBg,
        )
    }
    if (formule.deDemonstration) {
        PastilleDAdministration(texte("admin.plans.state.demo"), palette.chipFg, palette.chipBg)
    }
    val etats = etat.etats
    if (etats == null) {
        TexteDAppoint(texte("common.loading"))
        return
    }
    val stripe = etats.etat(formule.code)
    stripe.cle?.let { cle ->
        val (couleur, fond) = when (stripe) {
            EtatStripe.ALIGNEE -> palette.feedbackSuccessFg to palette.feedbackSuccessBg
            EtatStripe.A_ALIGNER -> palette.feedbackWarningFg to palette.feedbackWarningBg
            else -> palette.textSecondary to palette.surfaceSunken
        }
        PastilleDAdministration(
            texte(cle), couleur, fond, Modifier.testTag(EtiquettesAdmin.etatStripe(formule.id)),
        )
    }
}

/** La base dit si une formule se supprime encore ; l'écran l'annonce avant le geste. */
@Composable
private fun Suppression(
    formule: FormuleDAbonnement,
    etat: EtatDesFormules,
    libre: Boolean,
    onSupprimer: (String) -> Unit,
) {
    // Motif non lu : rien à proposer, « supprimable » serait une supposition.
    if (formule.id !in etat.motifs) return
    val motif = etat.motifs[formule.id]
    GesteAConfirmer(
        geste = texte("admin.action.delete"),
        sujet = formule.nom,
        message = null,
        onConfirmer = { onSupprimer(formule.id) },
        etiquetteDeTest = EtiquettesAdmin.supprimer(formule.id),
        actif = libre && motif == null,
    )
    if (motif != null) {
        TexteDAppoint(
            texte("admin.delete.blocked", mapOf("reason" to motif)),
            Modifier.testTag(EtiquettesAdmin.MOTIF_DE_SUPPRESSION),
        )
    }
}
