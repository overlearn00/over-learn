package fr.overlearn.app.ui.admin

import androidx.activity.compose.BackHandler
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.Referentiel
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.vides.VideNomme

/** Ce que les écrans de référence demandent. Les tests en notent les appels. */
internal class GestesDeReferentiel(
    /** Montrer cette liste, sauf si elle est déjà ouverte. */
    val assurer: (Referentiel) -> Unit,
    val actualiser: () -> Unit,
    val nouveau: () -> Unit,
    val ouvrir: (String) -> Unit,
    val retour: () -> Unit,
    val saisir: (FormulaireDEquipe) -> Unit,
    val annulerLaSaisie: () -> Unit,
    val enregistrer: () -> Unit,
    val changerLeStatut: (cle: String, vers: StatutDeContenu) -> Unit,
    val deplacer: (cle: String, versLeHaut: Boolean) -> Unit,
    val supprimer: (String) -> Unit,
) {
    constructor(modele: ReferentielsViewModel) : this(
        assurer = modele::assurer,
        actualiser = modele::actualiser,
        nouveau = modele::nouveau,
        ouvrir = modele::ouvrir,
        retour = modele::retour,
        saisir = modele::saisir,
        annulerLaSaisie = modele::annulerLaSaisie,
        enregistrer = modele::enregistrer,
        changerLeStatut = modele::changerLeStatut,
        deplacer = modele::deplacer,
        supprimer = modele::supprimer,
    )
}

/** Les mots et le vide propres à chaque liste. */
internal class MotsDeReferentiel private constructor(
    val titre: String,
    val intro: String,
    val nouveau: String? = null,
    /** `null` : la base en a toujours. */
    val vide: VideNomme? = null,
) {
    companion object {
        fun pour(referentiel: Referentiel): MotsDeReferentiel = when (referentiel) {
            Referentiel.MATIERE ->
                MotsDeReferentiel("admin.subjects.title", "admin.subjects.intro")
            Referentiel.NIVEAU -> MotsDeReferentiel("admin.levels.title", "admin.levels.intro")
            Referentiel.THEME -> MotsDeReferentiel(
                titre = "admin.themes.title",
                intro = "admin.themes.intro",
                nouveau = "admin.themes.new",
                vide = VideNomme.ADMIN_THEMES,
            )
            Referentiel.BADGE -> MotsDeReferentiel(
                "admin.badges.title", "admin.badges.intro", "admin.badges.new",
            )
            Referentiel.AVATAR -> MotsDeReferentiel(
                titre = "admin.avatar.title",
                intro = "admin.avatar.intro",
                vide = VideNomme.ADMIN_AVATAR,
            )
            Referentiel.QUESTION -> MotsDeReferentiel(
                titre = "admin.faq.title",
                intro = "admin.faq.intro",
                nouveau = "admin.faq.new",
                vide = VideNomme.ADMIN_QUESTIONS,
            )
        }
    }
}

/** La liste et la fiche d'une liste de référence (lot A3). */
@Composable
internal fun ReferentielsEcran(
    referentiel: Referentiel,
    etat: EtatDesReferentiels,
    role: RoleDEquipe,
    langue: String,
    gestes: GestesDeReferentiel,
) {
    // Voir `ContenusEcran` : après un retour du système, le modèle repart de rien.
    LaunchedEffect(referentiel) { gestes.assurer(referentiel) }
    if (etat.referentiel != referentiel) return

    BackHandler(enabled = etat.estUneFiche) { gestes.retour() }

    key(referentiel, etat.ouvert, etat.estUneCreation) {
        if (etat.estUneFiche) {
            FicheDeReferentielEcran(referentiel, etat, langue, gestes)
        } else {
            ListeDeReferentielEcran(referentiel, etat, role, langue, gestes)
        }
    }
}
