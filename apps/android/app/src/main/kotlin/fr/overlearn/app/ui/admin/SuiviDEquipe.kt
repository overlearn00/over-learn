package fr.overlearn.app.ui.admin

import android.app.Activity
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalView
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import fr.overlearn.app.AppContainer
import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.core.admin.EntreeDAdministration
import io.github.jan.supabase.auth.auth

/**
 * LES SEPT ÉCRANS DU LOT A5, réunis pour que `EspaceDEquipe` n'en connaisse qu'un.
 */
internal class ModelesDeSuivi(
    val familles: FamillesViewModel,
    val journal: JournalViewModel,
    val reglages: ReglagesDuProduitViewModel,
    val textesLegaux: TextesLegauxViewModel,
    val formules: FormulesViewModel,
    val membres: MembresViewModel,
    val simulation: SimulationViewModel,
) {
    /** Le menu ouvre toujours un écran depuis son début. */
    fun arriver(entree: EntreeDAdministration) {
        when (entree) {
            EntreeDAdministration.FAMILLES -> familles.arriver()
            EntreeDAdministration.JOURNAL -> journal.arriver()
            EntreeDAdministration.REGLAGES -> reglages.arriver()
            EntreeDAdministration.TEXTES_LEGAUX -> textesLegaux.arriver()
            EntreeDAdministration.FORMULES -> formules.arriver()
            EntreeDAdministration.EQUIPE -> membres.arriver()
            EntreeDAdministration.SIMULATION -> simulation.arriver()
            else -> Unit
        }
    }

    /** L'adresse et le dossier d'une famille ne survivent pas à leur écran. */
    fun oublier() {
        familles.oublier()
        membres.oublier()
        simulation.oublier()
    }
}

@Composable
internal fun modelesDeSuivi(
    conteneur: AppContainer,
    passerelle: PasserelleEquipe,
    visite: Int,
    langue: String,
): ModelesDeSuivi {
    val site = conteneur.passerelleDuSite
    val familles: FamillesViewModel = viewModel(
        key = "familles-$visite", factory = fabriqueDeModele { FamillesViewModel(passerelle) },
    )
    val journal: JournalViewModel = viewModel(
        key = "journal-$visite", factory = fabriqueDeModele { JournalViewModel(passerelle) },
    )
    val reglages: ReglagesDuProduitViewModel = viewModel(
        key = "reglages-$visite",
        factory = fabriqueDeModele { ReglagesDuProduitViewModel(passerelle) },
    )
    val textesLegaux: TextesLegauxViewModel = viewModel(
        key = "textes-legaux-$visite",
        factory = fabriqueDeModele { TextesLegauxViewModel(passerelle) },
    )
    // La langue est dans la clé : un montant s'y tape avec son séparateur.
    val formules: FormulesViewModel = viewModel(
        key = "formules-$visite-$langue",
        factory = fabriqueDeModele { FormulesViewModel(passerelle, site, langue) },
    )
    val membres: MembresViewModel = viewModel(
        key = "membres-$visite",
        factory = fabriqueDeModele {
            MembresViewModel(passerelle, site) {
                conteneur.client?.auth?.currentUserOrNull()?.id
            }
        },
    )
    val simulation: SimulationViewModel = viewModel(
        key = "simulation-$visite",
        factory = fabriqueDeModele { SimulationViewModel(passerelle, site) },
    )
    val modeles = remember(formules, visite) {
        ModelesDeSuivi(familles, journal, reglages, textesLegaux, formules, membres, simulation)
    }

    // Quitter l'administration, par n'importe quelle porte. Une rotation n'en est pas une :
    // elle obligerait à refaire une recherche tracée.
    val activite = LocalView.current.context as? Activity
    DisposableEffect(modeles) {
        onDispose { if (activite?.isChangingConfigurations != true) modeles.oublier() }
    }
    return modeles
}

@Composable
internal fun SuiviEcrans(
    entree: EntreeDAdministration,
    modeles: ModelesDeSuivi,
    langue: String,
    fuseau: String?,
    avecSite: Boolean,
    onEntree: (EntreeDAdministration) -> Unit,
    /** La personne a retiré son propre rôle. */
    onRoleRetire: () -> Unit,
) {
    when (entree) {
        EntreeDAdministration.FAMILLES -> {
            val etat by modeles.familles.etat.collectAsStateWithLifecycle()
            val gestes = remember(modeles) { GestesDesFamilles(modeles.familles) }
            FamillesEcran(etat, langue, fuseau, gestes)
        }

        EntreeDAdministration.JOURNAL -> {
            val etat by modeles.journal.etat.collectAsStateWithLifecycle()
            val gestes = remember(modeles) { GestesDuJournal(modeles.journal) }
            JournalEcran(etat, langue, fuseau, gestes)
        }

        EntreeDAdministration.REGLAGES -> {
            val etat by modeles.reglages.etat.collectAsStateWithLifecycle()
            val gestes = remember(modeles) { GestesDesReglages(modeles.reglages) }
            ReglagesDuProduitEcran(etat, gestes, onEntree)
        }

        EntreeDAdministration.TEXTES_LEGAUX -> {
            val etat by modeles.textesLegaux.etat.collectAsStateWithLifecycle()
            val gestes = remember(modeles) { GestesDesTextesLegaux(modeles.textesLegaux) }
            TextesLegauxEcran(etat, langue, fuseau, gestes)
        }

        EntreeDAdministration.FORMULES -> {
            val etat by modeles.formules.etat.collectAsStateWithLifecycle()
            val gestes = remember(modeles) { GestesDesFormules(modeles.formules) }
            FormulesEcran(etat, langue, avecSite, gestes)
        }

        EntreeDAdministration.EQUIPE -> {
            val etat by modeles.membres.etat.collectAsStateWithLifecycle()
            val gestes = remember(modeles, onRoleRetire) {
                GestesDesMembres(modeles.membres, onRoleRetire)
            }
            MembresEcran(etat, langue, fuseau, avecSite, gestes)
        }

        else -> {
            val etat by modeles.simulation.etat.collectAsStateWithLifecycle()
            val gestes = remember(modeles) { GestesDeSimulation(modeles.simulation) }
            SimulationEcran(etat, langue, fuseau, avecSite, gestes)
        }
    }
}
