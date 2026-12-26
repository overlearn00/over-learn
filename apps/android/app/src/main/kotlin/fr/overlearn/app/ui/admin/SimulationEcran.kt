package fr.overlearn.app.ui.admin

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.lazy.items
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.input.KeyboardType
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.core.admin.DecalageDeTest
import fr.overlearn.core.admin.FamilleDeTest
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.vides.VideNomme

internal class GestesDeSimulation(
    val assurer: () -> Unit,
    val actualiser: () -> Unit,
    val retour: () -> Unit,
    val nouvelleFamille: () -> Unit,
    val saisirLaFamille: (FormulaireDEquipe) -> Unit,
    /** `true` : la demande est partie, les deux secrets s'effacent. */
    val creer: (motDePasse: String, codeParental: String) -> Boolean,
    val saisirUnDecalage: (FormulaireDEquipe) -> Unit,
    val deplacerLHeure: (String) -> Unit,
    val revenirALHeureReelle: (String) -> Unit,
    val remettreAZero: (String) -> Unit,
    val supprimerLaDemonstration: () -> Unit,
    val voirLEnfant: (String) -> Unit,
) {
    constructor(modele: SimulationViewModel) : this(
        assurer = modele::assurer,
        actualiser = modele::actualiser,
        retour = modele::retour,
        nouvelleFamille = modele::nouvelleFamille,
        saisirLaFamille = modele::saisirLaFamille,
        creer = modele::creer,
        saisirUnDecalage = modele::saisirUnDecalage,
        deplacerLHeure = modele::deplacerLHeure,
        revenirALHeureReelle = modele::revenirALHeureReelle,
        remettreAZero = modele::remettreAZero,
        supprimerLaDemonstration = modele::supprimerLaDemonstration,
        voirLEnfant = modele::voirLEnfant,
    )
}

/** LES OUTILS DE SIMULATION — port de `app/admin/simulation`. */
@Composable
internal fun SimulationEcran(
    etat: EtatDesSimulations,
    langue: String,
    fuseau: String?,
    avecSite: Boolean,
    gestes: GestesDeSimulation,
) {
    LaunchedEffect(Unit) { gestes.assurer() }
    val creation = etat.creation
    BackHandler(enabled = etat.ouvert != null || creation != null) { gestes.retour() }

    if (etat.outils?.ouverte == false) {
        CadreDEcran(texte("admin.simulation.title"), EtiquettesAdmin.SIMULATION) {
            Avis(
                texte("admin.simulation.closed"),
                Modifier.testTag(EtiquettesAdmin.SIMULATION_FERMEE),
            )
        }
        return
    }
    key(etat.ouvert, creation != null) {
        when {
            etat.ouvert != null -> VueDeLEnfantEcran(etat, langue, fuseau, gestes)
            creation != null -> CreationDeFamilleEcran(etat, creation, langue, gestes)
            else -> FamillesDeTest(etat, langue, fuseau, avecSite, gestes)
        }
    }
}

@Composable
private fun FamillesDeTest(
    etat: EtatDesSimulations,
    langue: String,
    fuseau: String?,
    avecSite: Boolean,
    gestes: GestesDeSimulation,
) {
    val familles = etat.familles
    CadreDeListe(
        titre = texte("admin.simulation.title"),
        etiquette = EtiquettesAdmin.SIMULATION,
        messages = {
            MessagesDeContenu(
                etat.suivi.cleDeSucces, etat.decalages.cleDuMessage ?: etat.suivi.cleDErreur,
            )
            etat.retire?.let {
                Encart(
                    texte("admin.simulation.demo.deleted", it.variables),
                    erreur = false,
                    etiquetteDeTest = EtiquettesAdmin.DEMO_RETIREE,
                )
            }
        },
    ) {
        if (familles == null) {
            item(key = "attente") {
                if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
            }
        } else {
            item(key = "intro") { Avis(texte("admin.simulation.intro")) }
            item(key = "creation") {
                if (avecSite) {
                    BoutonPrincipal(
                        libelle = texte("admin.simulation.create.title"),
                        onClick = gestes.nouvelleFamille,
                        actif = !etat.suivi.enCours,
                        etiquetteDeTest = EtiquettesAdmin.NOUVEAU,
                    )
                } else {
                    AdresseDuSiteAbsente()
                }
            }
            item(key = "demonstration") { Demonstration(!etat.suivi.enCours, gestes) }
            if (familles.isEmpty()) {
                item(key = "vide") {
                    EtatVide(VideNomme.ADMIN_FAMILLES_DE_TEST, EtiquettesAdmin.VIDE)
                }
            }
            items(familles, key = { "famille-${it.id}" }) {
                CarteDeFamille(it, etat, langue, fuseau, gestes)
            }
        }
        item(key = "pied") { Actualiser(etat.suivi.enCours, gestes.actualiser) }
    }
}

@Composable
private fun Demonstration(libre: Boolean, gestes: GestesDeSimulation) {
    CarteDAdministration {
        TitreDeCarte(texte("admin.simulation.demo.title"))
        TexteDAppoint(texte("admin.simulation.demo.intro"))
        GesteAConfirmer(
            geste = texte("admin.simulation.demo.delete"),
            sujet = texte("admin.simulation.demo.title"),
            message = texte("admin.simulation.demo.intro"),
            onConfirmer = gestes.supprimerLaDemonstration,
            etiquetteDeTest = EtiquettesAdmin.RETIRER_LA_DEMO,
            actif = libre,
        )
    }
}

@Composable
private fun CarteDeFamille(
    famille: FamilleDeTest,
    etat: EtatDesSimulations,
    langue: String,
    fuseau: String?,
    gestes: GestesDeSimulation,
) {
    val locale = OverlearnLocale.resolve(langue)
    val libre = !etat.suivi.enCours
    CarteDAdministration(Modifier.testTag(EtiquettesAdmin.ligne(famille.id))) {
        TitreDeCarte(famille.nom)
        Colonne(
            texte("admin.simulation.realNow"),
            Dates.jourEtHeure(famille.dateReelle, locale, fuseau),
        )
        Colonne(
            texte("admin.simulation.simulatedNow"),
            Dates.jourEtHeure(famille.dateSimulee, locale, fuseau),
        )
        Colonne(
            texte("admin.simulation.offset"),
            texte(
                "admin.simulation.offset.days",
                mapOf("n" to DecalageDeTest.arrondi(famille.decalage)),
            ),
        )
        // Le clavier entier : celui des nombres n'a pas toujours le signe moins.
        ChampDeTexteLong(
            champ = famille.id,
            libelle = "${texte("admin.simulation.days")} · ${famille.nom}",
            formulaire = etat.decalages,
            onChange = gestes.saisirUnDecalage,
            aide = texte("admin.simulation.days.hint"),
            clavier = KeyboardType.Text,
        )
        LienNomme(
            texte("admin.simulation.days.submit"), famille.nom,
            { gestes.deplacerLHeure(famille.id) },
            EtiquettesAdmin.deplacerLHeure(famille.id), libre,
        )
        LienNomme(
            texte("admin.simulation.realTime"), famille.nom,
            { gestes.revenirALHeureReelle(famille.id) },
            EtiquettesAdmin.heureReelle(famille.id), libre,
        )
        famille.enfants.orEmpty().forEach { enfant ->
            val niveau = nomDuNiveau(enfant.niveau, etat.niveaux, langue)
            LienNomme(
                texte("admin.simulation.viewChild", mapOf("name" to enfant.prenom)), niveau,
                { gestes.voirLEnfant(enfant.id) },
                EtiquettesAdmin.voir(enfant.id), libre,
            )
            TexteDAppoint(niveau)
        }
        TexteDAppoint(texte("admin.simulation.reset.hint"))
        GesteAConfirmer(
            geste = texte("admin.simulation.reset"),
            sujet = famille.nom,
            message = texte("admin.simulation.reset.hint"),
            onConfirmer = { gestes.remettreAZero(famille.id) },
            etiquetteDeTest = EtiquettesAdmin.supprimer(famille.id),
            actif = libre,
        )
    }
}
