package fr.overlearn.app.ui.admin

import androidx.activity.compose.BackHandler
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FiltresDeContenu
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu

/** Ce que les écrans de contenu demandent. Les tests en notent les appels. */
internal class GestesDeContenu(
    /** Montrer la liste de ce contenu, sauf s'il est déjà ouvert. */
    val assurer: (EntiteDeContenu) -> Unit,
    val filtrer: (FiltresDeContenu) -> Unit,
    val actualiser: () -> Unit,
    val nouveau: () -> Unit,
    val ouvrir: (String) -> Unit,
    val ouvrirLHistorique: (String) -> Unit,
    val retour: () -> Unit,
    val saisir: (FormulaireDEquipe) -> Unit,
    val annulerLaSaisie: () -> Unit,
    val changerDeLangue: (LangueDEdition) -> Unit,
    val enregistrer: () -> Unit,
    val changerLeStatut: (id: String, vers: StatutDeContenu) -> Unit,
    val supprimer: () -> Unit,
    val restaurer: (numero: Int) -> Unit,
    val ouvrirLApercu: () -> Unit,
) {
    constructor(modele: ContenuViewModel) : this(
        assurer = modele::assurer,
        filtrer = modele::filtrer,
        actualiser = modele::actualiser,
        nouveau = modele::nouveau,
        ouvrir = modele::ouvrir,
        ouvrirLHistorique = modele::ouvrirLHistorique,
        retour = modele::retour,
        saisir = modele::saisir,
        annulerLaSaisie = modele::annulerLaSaisie,
        changerDeLangue = modele::changerDeLangue,
        enregistrer = modele::enregistrer,
        changerLeStatut = modele::changerLeStatut,
        supprimer = modele::supprimer,
        restaurer = modele::restaurer,
        ouvrirLApercu = modele::ouvrirLApercu,
    )
}

/** Les quatre écrans d'un contenu : liste, fiche, historique, aperçu (lot A2). */
@Composable
internal fun ContenusEcran(
    entite: EntiteDeContenu,
    etat: EtatDesContenus,
    role: RoleDEquipe,
    langue: String,
    fuseau: String?,
    gestes: GestesDeContenu,
    onEntree: (EntreeDAdministration) -> Unit,
) {
    // Le système a tué puis rendu l'application : le menu se souvient de son
    // entrée, le modèle repart de rien.
    LaunchedEffect(entite) { gestes.assurer(entite) }
    if (etat.entite != entite) return

    // Plus profond que la coquille, donc servi avant elle : le retour du système
    // referme l'écran ouvert, et seulement ensuite quitte la liste.
    BackHandler(enabled = etat.ecran != EcranDeContenu.LISTE) { gestes.retour() }

    // Chaque contenu a son propre défilement et ses propres boîtes.
    key(etat.ecran, etat.id) {
        when (etat.ecran) {
            EcranDeContenu.LISTE ->
                ListeDeContenuEcran(entite, etat, role, langue, fuseau, gestes, onEntree)
            EcranDeContenu.FICHE ->
                FicheDeContenuEcran(entite, etat, role, langue, fuseau, gestes, onEntree)
            EcranDeContenu.HISTORIQUE ->
                HistoriqueDeContenuEcran(etat, langue, fuseau, gestes)
            EcranDeContenu.APERCU -> ApercuDeContenuEcran(entite, etat, gestes.retour)
        }
    }
}
