package fr.overlearn.app.ui.admin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import fr.overlearn.app.AppContainer
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.parent.EtatDuCompte
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LE CÔTÉ ÉQUIPE DE L'APPLICATION (ADR 0092). Le jumeau iOS est `StaffFlowView`.
 *
 * Deux états, choisis par `RouteParent` : la porte du second facteur, puis
 * l'administration. Le modèle vit au-dessus des deux : « second facteur retiré »
 * doit se lire sur l'écran qui suit le retrait.
 */
@Composable
internal fun EspaceDEquipe(
    conteneur: AppContainer,
    visite: Int,
    adresse: String,
    compte: EtatDuCompte,
    /** La base voit une session `aal2`. */
    verifie: Boolean,
    /** L'aiguillage est en train d'être relu. */
    relecture: Boolean,
    cleDErreur: String?,
    onRelire: () -> Unit,
    onFamille: () -> Unit,
    /** La personne a retiré son propre rôle : elle quitte l'administration aussitôt. */
    onRoleRetire: () -> Unit,
    onSeDeconnecter: () -> Unit,
) {
    val modele: EquipeViewModel = viewModel(
        key = "equipe-$visite",
        factory = EquipeViewModel.fabrique(
            conteneur.passerelleEquipe,
            conteneur.porteDuSecondFacteur,
        ),
    )
    val etat by modele.etat.collectAsStateWithLifecycle()
    val role = compte.role
    // Un message de l'administration ne s'y relit pas au retour de la famille.
    val versLaFamille = {
        modele.annoncer(null)
        onFamille()
    }

    if (verifie && role != null) {
        // Le fuseau est dans la clé : un formulaire écrit ses dates dans celui du
        // compte, et il se règle depuis l'espace parent.
        val contenus: ContenuViewModel = viewModel(
            key = "contenus-$visite-${compte.timezone}",
            factory = ContenuViewModel.fabrique(
                conteneur.passerelleEquipe,
                conteneur.passerelleEnfant,
                compte.timezone,
            ),
        )
        val etatDesContenus by contenus.etat.collectAsStateWithLifecycle()
        val gestesDeContenu = remember(contenus) { GestesDeContenu(contenus) }
        val passerelle = requireNotNull(conteneur.passerelleEquipe)
        val referentiels: ReferentielsViewModel = viewModel(
            key = "referentiels-$visite",
            factory = fabriqueDeModele { ReferentielsViewModel(passerelle) },
        )
        val etatDesReferentiels by referentiels.etat.collectAsStateWithLifecycle()
        val gestesDeReferentiel = remember(referentiels) { GestesDeReferentiel(referentiels) }
        val site: SiteViewModel = viewModel(
            key = "site-$visite",
            factory = fabriqueDeModele { SiteViewModel(passerelle) },
        )
        val etatDuSite by site.etat.collectAsStateWithLifecycle()
        val gestesDuSite = remember(site) { GestesDuSite(site) }
        val stockage = requireNotNull(conteneur.passerelleDImages)
        val medias: MediasViewModel = viewModel(
            key = "medias-$visite",
            factory = fabriqueDeModele {
                MediasViewModel(passerelle, stockage, conteneur.fichiersDeLAppareil)
            },
        )
        val etatDesMedias by medias.etat.collectAsStateWithLifecycle()
        val gestesDesMedias = remember(medias) { GestesDesMedias(medias) }
        val imports: ImportViewModel = viewModel(
            key = "import-$visite",
            factory = fabriqueDeModele {
                ImportViewModel(passerelle, conteneur.fichiersDeLAppareil)
            },
        )
        val etatDesImports by imports.etat.collectAsStateWithLifecycle()
        val gestesDImport = remember(imports) { GestesDImport(imports) }
        val vignettes: VignettesViewModel = viewModel(
            key = "vignettes-$visite",
            factory = fabriqueDeModele { VignettesViewModel(stockage) },
        )
        val suivi = modelesDeSuivi(conteneur, passerelle, visite, compte.langueDuCompte)
        CompositionLocalProvider(LocalVignettes provides vignettes) {
            AdministrationEcran(
                role = role,
                adresse = adresse,
                etat = etat,
                langue = compte.langueDuCompte,
                fuseau = compte.timezone,
                onChargerLeTableau = { modele.chargerLeTableau(role) },
                onChangementDEcran = {
                    modele.annoncer(null)
                    suivi.oublier()
                },
                gestesDuSecondFacteur = { retourALAccueil ->
                    GestesDuSecondFacteur(
                        charger = modele::chargerLeSecondFacteur,
                        presenter = { id, code -> modele.presenterUneCle(id, code, onRelire) },
                        commencer = modele::commencerUneInscription,
                        confirmer = { code ->
                            // Comme le site : une clé confirmée ramène à l'accueil.
                            modele.confirmerLInscription(code) {
                                retourALAccueil()
                                modele.chargerLeSecondFacteur()
                            }
                        },
                        // Si la clé retirée avait ouvert cette session, la base répond
                        // `aal1`, et l'aiguillage ramène à la porte.
                        retirer = { id -> modele.retirerUneCle(id, onRelire) },
                        oublierLeSecret = modele::oublierLeSecret,
                    )
                },
                onFamille = versLaFamille,
                onSeDeconnecter = onSeDeconnecter,
                onDemande = contenus::demander,
                contenus = { entite, versLEntree ->
                    ContenusEcran(
                        entite = entite,
                        etat = etatDesContenus,
                        role = role,
                        langue = compte.langueDuCompte,
                        fuseau = compte.timezone,
                        gestes = gestesDeContenu,
                        onEntree = versLEntree,
                    )
                },
                onReference = { entree ->
                    val referentiel = entree.referentiel
                    when {
                        referentiel != null -> referentiels.arriver(referentiel)
                        entree.estUnSuivi -> suivi.arriver(entree)
                        entree == EntreeDAdministration.MEDIAS -> medias.arriver()
                        entree == EntreeDAdministration.IMPORT -> imports.arriver()
                        else -> site.arriver(entree)
                    }
                },
                references = { entree, versLEntree ->
                    val referentiel = entree.referentiel
                    when {
                        referentiel != null -> ReferentielsEcran(
                            referentiel = referentiel,
                            etat = etatDesReferentiels,
                            role = role,
                            langue = compte.langueDuCompte,
                            gestes = gestesDeReferentiel,
                        )

                        entree.estUnSuivi -> SuiviEcrans(
                            entree = entree,
                            modeles = suivi,
                            langue = compte.langueDuCompte,
                            fuseau = compte.timezone,
                            avecSite = conteneur.passerelleDuSite != null,
                            onEntree = versLEntree,
                            onRoleRetire = onRoleRetire,
                        )

                        entree == EntreeDAdministration.MEDIAS -> MediasEcran(
                            etat = etatDesMedias,
                            role = role,
                            langue = compte.langueDuCompte,
                            gestes = gestesDesMedias,
                        )

                        entree == EntreeDAdministration.IMPORT -> ImportEcran(
                            etat = etatDesImports,
                            gestes = gestesDImport,
                        )

                        entree == EntreeDAdministration.SITE -> SiteEcran(
                            etat = etatDuSite,
                            role = role,
                            langue = compte.langueDuCompte,
                            urlDuSite = conteneur.environnement.urlDuSite,
                            gestes = gestesDuSite,
                            onEntree = versLEntree,
                        )

                        else -> LibellesEcran(
                            etat = etatDuSite,
                            langue = compte.langueDuCompte,
                            fuseau = compte.timezone,
                            gestes = gestesDuSite,
                            onEntree = versLEntree,
                        )
                    }
                },
            )
        }
        return
    }

    // Après chaque relecture de l'aiguillage aussi : si la base ne voit pas encore
    // la session vérifiée, l'écran se relit au lieu de rester sur son attente.
    LaunchedEffect(relecture) {
        if (!relecture) modele.chargerLeSecondFacteur()
    }
    SecondFacteurEcran(
        etat = etat.secondFacteur,
        role = role,
        cleDeSucces = etat.cleDeSucces,
        cleDErreur = cleDErreur,
        gestes = GestesDuSecondFacteur(
            charger = modele::chargerLeSecondFacteur,
            presenter = { id, code -> modele.presenterUneCle(id, code, onRelire) },
            commencer = modele::commencerUneInscription,
            confirmer = { code -> modele.confirmerLInscription(code, onRelire) },
            retirer = { id -> modele.retirerUneCle(id, onRelire) },
            oublierLeSecret = modele::oublierLeSecret,
        ),
    ) {
        // Un téléphone perdu ne doit pas enfermer un parent sur cet écran.
        SortiesDeLEquipe(versLaFamille, onSeDeconnecter)
    }
}

/** « Espace parent » et « Se déconnecter » : le menu de compte du site. */
@Composable
internal fun SortiesDeLEquipe(onFamille: () -> Unit, onSeDeconnecter: () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
        LienSecondaire(
            libelle = texte("nav.parentArea"),
            onClick = onFamille,
            etiquetteDeTest = EtiquettesAdmin.ESPACE_PARENT,
        )
        LienSecondaire(
            libelle = texte("common.signOut"),
            onClick = onSeDeconnecter,
            etiquetteDeTest = EtiquettesAdmin.DECONNEXION,
        )
    }
}
