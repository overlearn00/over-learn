package fr.overlearn.app.ui.connexion

import androidx.activity.compose.BackHandler
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import fr.overlearn.app.AppContainer
import fr.overlearn.app.ui.legal.TexteLegalEcran
import fr.overlearn.core.visiteur.TypeDeTexteLegal

private const val PAGE_CONNEXION: String = "connexion"
private const val PAGE_OUBLIE: String = "oublie"
private const val PAGE_INSCRIPTION: String = "inscription"
private const val PAGE_DEMO: String = "demo"
private const val PREFIXE_LEGAL: String = "legal:"

/**
 * TOUT CE QUI SE VOIT SANS ÊTRE CONNECTÉ : la connexion, et ce qui l'entoure.
 *
 * La pile est ici, SOUS la décision « connecté / déconnecté » qui reste à la
 * racine (ADR 0072) : le bouton retour revient à la connexion, jamais à un
 * espace qu'on a quitté. Elle porte des noms de pages, pas une adresse ni un
 * mot de passe.
 */
@Composable
public fun ConnexionComplete(conteneur: AppContainer) {
    val connexion: ConnexionViewModel = viewModel(
        factory = ConnexionViewModel.fabrique(conteneur.authentification),
    )
    val formulaire by connexion.etat.collectAsStateWithLifecycle()
    val visiteur: VisiteurViewModel = viewModel(
        factory = VisiteurViewModel.fabrique(
            conteneur.authentification,
            conteneur.passerelleVisiteur,
            conteneur.environnement.urlDuSite,
        ),
    )
    val etat by visiteur.etat.collectAsStateWithLifecycle()

    var pages by rememberSaveable { mutableStateOf(listOf(PAGE_CONNEXION)) }

    fun ouvrir(page: String) {
        visiteur.effacerLesMessages()
        pages = pages + page
    }

    fun revenir() {
        visiteur.effacerLesMessages()
        pages = pages.dropLast(1).ifEmpty { listOf(PAGE_CONNEXION) }
    }

    fun revenirALaConnexion() {
        visiteur.effacerLesMessages()
        pages = listOf(PAGE_CONNEXION)
    }

    BackHandler(enabled = pages.size > 1) { revenir() }

    val page = pages.last()
    when {
        page == PAGE_OUBLIE -> MotDePasseOublieEcran(
            etat = etat,
            adresseInitiale = formulaire.adresse,
            onEnvoyer = visiteur::demanderUnNouveauMotDePasse,
            onConnexion = { revenirALaConnexion() },
        )

        page == PAGE_INSCRIPTION -> {
            val inscrite = etat.adresseInscrite
            if (inscrite != null) {
                VerifierLeCourrielEcran(
                    adresse = inscrite,
                    onConnexion = { revenirALaConnexion() },
                )
            } else {
                InscriptionEcran(
                    etat = etat,
                    onEnvoyer = visiteur::inscrire,
                    onTexteLegal = { ouvrir(PREFIXE_LEGAL + it.code) },
                    onDemo = { ouvrir(PAGE_DEMO) },
                    onConnexion = { revenirALaConnexion() },
                )
            }
        }

        page == PAGE_DEMO -> {
            LaunchedEffect(Unit) { visiteur.chargerLaDemo() }
            DemoEcran(
                ouverte = etat.reglages?.demoOuverte != false,
                inscriptionOuverte = etat.reglages?.inscriptionOuverte == true,
                matieres = etat.matieres,
                onInscription = { ouvrir(PAGE_INSCRIPTION) },
                onQuitter = { revenirALaConnexion() },
            )
        }

        page.startsWith(PREFIXE_LEGAL) -> TexteLegalEcran(
            type = TypeDeTexteLegal.depuis(page.removePrefix(PREFIXE_LEGAL))
                ?: TypeDeTexteLegal.CGU,
            passerelle = conteneur.passerelleVisiteur,
            onRetour = { revenir() },
        )

        else -> ConnexionEcran(
            etat = formulaire,
            onAdresse = connexion::saisirLAdresse,
            onMotDePasse = connexion::saisirLeMotDePasse,
            onEnvoyer = connexion::envoyer,
            reglages = etat.reglages,
            onOublie = { ouvrir(PAGE_OUBLIE) },
            onInscription = { ouvrir(PAGE_INSCRIPTION) },
            onDemo = { ouvrir(PAGE_DEMO) },
        )
    }
}
