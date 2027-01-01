package fr.overlearn.app.ui.parent

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.ui.Alignment
import androidx.compose.material3.AlertDialog
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import fr.overlearn.app.AppContainer
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.admin.EspaceDEquipe
import fr.overlearn.app.ui.composants.ChampDeTexte
import fr.overlearn.app.ui.composants.ContenuDeBoite
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.legal.TexteLegalEcran
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.core.parent.RouteParent

/**
 * OÙ L'ON EST DANS L'ESPACE PARENT — une pile, mais SEULEMENT derrière le
 * verrou.
 *
 * L'ADR 0072 le dit et A1 l'appliquait déjà à la connexion : une décision
 * d'accès ne s'empile pas. Les portes de la mise en route (consentement, code,
 * premier enfant) et le verrou parental ne sont donc PAS des destinations —
 * elles sont choisies par l'état du compte. Sans cela, le bouton « retour »
 * d'Android ramènerait un enfant dans l'espace parent après que l'adulte l'a
 * quitté, ce qui est exactement ce que le verrou doit empêcher.
 *
 * Ce qui S'EMPILE, en revanche : les écrans INTERNES à l'espace parent, où le
 * retour est un geste normal et attendu.
 */
private const val CLE_LISTE: String = "liste"
private const val CLE_AJOUTER: String = "ajouter"
private const val CLE_REGLAGES: String = "reglages"
private const val CLE_CHANGER_LE_CODE: String = "code"
private const val CLE_ABONNEMENT: String = "abonnement"
private const val CLE_SUPPRESSION: String = "suppression"
private const val CLE_LICENCES: String = "licences"
private const val CLE_MESSAGES: String = "messages"
private const val CLE_MOT_DE_PASSE: String = "motDePasse"
private const val CLE_CODE_OUBLIE: String = "codeOublie"

/** « progres:<id> » : la progression de cet enfant. */
private const val PREFIXE_PROGRES: String = "progres:"

/**
 * Une clé enregistrée redevient une page, avec la liste d'enfants À JOUR.
 *
 * « modifier » est suivi de l'identifiant de l'enfant : si cet enfant a disparu
 * (supprimé depuis un autre appareil, compte effacé), on retombe sur la liste
 * plutôt que d'afficher un formulaire sans sujet.
 */
private fun pageDepuisLaCle(cle: String, enfants: List<ProfilEnfant>): PageParent = when (cle) {
    CLE_AJOUTER -> PageParent.Ajouter
    CLE_REGLAGES -> PageParent.Reglages
    CLE_CHANGER_LE_CODE -> PageParent.ChangerLeCode
    CLE_ABONNEMENT -> PageParent.Abonnement
    CLE_SUPPRESSION -> PageParent.Suppression
    CLE_LICENCES -> PageParent.Licences
    CLE_MESSAGES -> PageParent.Messages
    CLE_MOT_DE_PASSE -> PageParent.MotDePasse
    CLE_CODE_OUBLIE -> PageParent.CodeOublie
    else -> enfants.firstOrNull { it.id == cle.removePrefix(PREFIXE_PROGRES) }
        ?.let { enfant ->
            if (cle.startsWith(PREFIXE_PROGRES)) {
                PageParent.Progres(enfant)
            } else {
                PageParent.Modifier(enfant)
            }
        }
        ?: PageParent.Liste
}

private sealed interface PageParent {
    data object Liste : PageParent
    data object Ajouter : PageParent
    data class Modifier(val enfant: ProfilEnfant) : PageParent
    data object Reglages : PageParent
    data object ChangerLeCode : PageParent
    data object Abonnement : PageParent
    data object Suppression : PageParent
    data object Licences : PageParent
    data class Progres(val enfant: ProfilEnfant) : PageParent
    data object Messages : PageParent
    data object MotDePasse : PageParent
    data object CodeOublie : PageParent
}

/**
 * L'ESPACE PARENT ENTIER, depuis l'aiguillage jusqu'à la suppression du compte.
 *
 * `onSeDeconnecter` est passé par la racine : la déconnexion passe par
 * l'authentification de l'application et non par un appel direct, pour que
 * l'état de session suive. C'est ce qui manquait à iOS après une suppression de
 * compte — la session fermée côté serveur, l'application restée dans l'espace
 * parent d'un compte qui n'existait plus.
 */
@Composable
public fun EspaceParentComplet(
    conteneur: AppContainer,
    adresse: String,
    visite: Int,
    prefereLaFamille: Boolean,
    theme: ModeDeTheme,
    onTheme: (ModeDeTheme) -> Unit,
    onSeDeconnecter: () -> Unit,
    onEnfantChoisi: (ProfilEnfant) -> Unit = {},
) {
    // LA VISITE EST DANS LA CLÉ : un modèle vit autant que l'activité, donc plus
    // longtemps qu'une session (voir `EtatApplication.Connecte`).
    val modele: ParentViewModel = viewModel(
        key = "parent-$visite",
        factory = ParentViewModel.fabrique(conteneur.passerelleParent, prefereLaFamille),
    )
    val etat by modele.etat.collectAsStateWithLifecycle()
    val formulaire by modele.formulaire.collectAsStateWithLifecycle()
    val modeleDuSuivi: SuiviViewModel = viewModel(
        key = "suivi-$visite",
        factory = SuiviViewModel.fabrique(conteneur.passerelleParent, conteneur.passerelleEnfant),
    )
    val suivi by modeleDuSuivi.etat.collectAsStateWithLifecycle()

    // LA PILE SURVIT À UNE RECRÉATION D'ACTIVITÉ, ET ELLE A DÛ L'APPRENDRE.
    //
    // Passer l'appareil en thème sombre — comme tourner le téléphone, changer
    // la taille du texte ou la langue du système — détruit et recrée
    // l'activité. Un simple `remember` repartait donc de la liste : un parent
    // dans les réglages y était renvoyé par une rotation. Vu le 2026-12-09,
    // quand la recette a basculé le thème devant le verrou et s'est retrouvée
    // sur « Qui joue ? ».
    //
    // On enregistre des CLÉS, pas des objets : un profil enfant vient du
    // serveur et peut avoir changé entre-temps ; il est donc relu dans la liste
    // à jour, et la page retombe sur la liste si l'enfant n'existe plus.
    var clesDePages by rememberSaveable { mutableStateOf(listOf(CLE_LISTE)) }
    val pages = clesDePages.map { pageDepuisLaCle(it, etat.enfants) }
    var aSupprimer by remember { mutableStateOf<ProfilEnfant?>(null) }

    // Cet écran quitte la composition pendant le mode enfant : y revenir relit.
    LaunchedEffect(Unit) { modele.relireLesEnfants() }

    // Les lectures propres à l'espace parent (code, abonnement, langues) ne
    // partent qu'une fois le verrou passé : un enfant devant « Qui joue ? » n'a
    // aucune raison de faire interroger l'état d'abonnement du compte.
    LaunchedEffect(etat.verrouOuvert) {
        if (etat.verrouOuvert) modele.chargerLEspaceParent()
    }

    when {
        etat.chargement && etat.compte == null -> ChargementParent()

        etat.cleDErreurGlobale != null && etat.compte == null ->
            ImpasseDeChargement(
                cleDErreur = etat.cleDErreurGlobale!!,
                onSeDeconnecter = onSeDeconnecter,
            )

        else -> {
            val compte = etat.compte ?: return
            // Un membre d'équipe en pleine mise en route de sa famille garde un
            // retour : sans lui, il ne pourrait que se déconnecter.
            val retourALAdministration: (() -> Unit)? =
                if (compte.role != null) modele::ouvrirLAdministration else null
            when (etat.route) {
                RouteParent.CHARGEMENT -> ChargementParent()

                // UNE SEULE BRANCHE POUR LES DEUX : le même modèle sert la porte
                // et l'administration, et ses messages passent de l'une à l'autre.
                RouteParent.EQUIPE_SANS_SECOND_FACTEUR, RouteParent.ADMINISTRATION ->
                    EspaceDEquipe(
                        portes = conteneur,
                        visite = visite,
                        adresse = adresse,
                        compte = compte,
                        verifie = etat.route == RouteParent.ADMINISTRATION,
                        relecture = etat.chargement,
                        cleDErreur = etat.cleDErreurGlobale,
                        onRelire = modele::recharger,
                        onFamille = modele::ouvrirLaFamille,
                        onRoleRetire = modele::quitterLEquipe,
                        onSeDeconnecter = onSeDeconnecter,
                    )

                RouteParent.CONSENTEMENT -> AvecRetour(retourALAdministration) {
                    ConsentementEcran(
                        documents = etat.documents,
                        langue = etat.langue,
                        formulaire = formulaire,
                        onAccepter = modele::accepter,
                        renouvellement = compte.nombreDEnfants > 0,
                        lecteur = { type, onRetour ->
                            TexteLegalEcran(
                                type = type,
                                passerelle = conteneur.passerelleVisiteur,
                                onRetour = onRetour,
                            )
                        },
                    )
                }

                RouteParent.CHOISIR_LE_CODE -> AvecRetour(retourALAdministration) {
                    CodeParentalEcran(
                        formulaire = formulaire,
                        onEnvoyer = { nouveau, confirmation, _ ->
                            modele.choisirLeCode(nouveau, confirmation)
                        },
                    )
                }

                RouteParent.PREMIER_ENFANT -> AvecRetour(retourALAdministration) {
                    FormulaireEnfant(
                        titre = texte("onboarding.firstChild.title"),
                        intro = texte("onboarding.firstChild.intro"),
                        niveaux = etat.niveaux,
                        langue = etat.langue,
                        formulaire = formulaire,
                        onEnvoyer = modele::creerUnEnfant,
                    )
                }

                RouteParent.QUI_JOUE -> if (!etat.verrouOuvert) {
                    QuiJoueOuVerrou(
                        etat = etat,
                        formulaire = formulaire,
                        modele = modele,
                        onEnfantChoisi = onEnfantChoisi,
                        onSeReconnecter = onSeDeconnecter,
                    )
                } else {
                    // Derrière le verrou : ici, et seulement ici, une pile.
                    fun revenir() {
                        clesDePages = clesDePages.dropLast(1)
                        modele.effacerLeFormulaire()
                    }

                    fun ouvrir(cle: String) {
                        modele.effacerLeFormulaire()
                        clesDePages = clesDePages + cle
                    }
                    BackHandler(enabled = clesDePages.size > 1 || etat.verrouOuvert) {
                        if (clesDePages.size > 1) {
                            revenir()
                        } else {
                            // Quitter l'espace parent REFERME le verrou. Sans
                            // cela, un appareil posé sur la table rouvrirait
                            // l'espace adulte d'un seul geste.
                            modele.refermerLeVerrou()
                        }
                    }
                    when (val page = pages.last()) {
                        PageParent.Liste -> {
                            // Relus à chaque retour sur la liste : un enfant a
                            // pu jouer entre deux ouvertures de l'espace parent.
                            LaunchedEffect(etat.enfants) {
                                modeleDuSuivi.chargerLesApercus(
                                    etat.enfants,
                                    OverlearnLocale.resolve(etat.langue),
                                )
                            }
                            EspaceParentEcran(
                                compte = compte,
                                enfants = etat.enfants,
                                langue = etat.langue,
                                onAjouter = { clesDePages = clesDePages + CLE_AJOUTER },
                                // La clé d'une page « modifier » EST l'identifiant de l'enfant.
                                onModifier = { clesDePages = clesDePages + it.id },
                                onSupprimer = {
                                    modele.effacerLeFormulaire()
                                    aSupprimer = it
                                },
                                onReglages = { clesDePages = clesDePages + CLE_REGLAGES },
                                onAbonnement = { clesDePages = clesDePages + CLE_ABONNEMENT },
                                apercus = suivi.apercus,
                                matieres = suivi.matieres,
                                onProgres = { ouvrir(PREFIXE_PROGRES + it.id) },
                                onMessages = { ouvrir(CLE_MESSAGES) },
                                onModeEnfant = modele::refermerLeVerrou,
                                onAdministration = retourALAdministration,
                            )
                        }

                        is PageParent.Progres -> {
                            LaunchedEffect(page.enfant.id) {
                                modeleDuSuivi.chargerLesProgres(page.enfant.id)
                            }
                            ProgresDeLEnfantEcran(
                                prenom = page.enfant.prenom,
                                progres = suivi.progres,
                                matieres = suivi.matieres,
                                niveaux = etat.niveaux,
                                langue = etat.langue,
                                fuseau = compte.timezone,
                                onRetour = { revenir() },
                            )
                        }

                        PageParent.Messages -> {
                            LaunchedEffect(Unit) { modeleDuSuivi.chargerLesMessages() }
                            MessagesEcran(
                                etat = suivi.messages,
                                enfants = etat.enfants,
                                langue = etat.langue,
                                fuseau = compte.timezone,
                                onToutLire = modeleDuSuivi::toutMarquerCommeLu,
                                onEnregistrer = modeleDuSuivi::choisirLesMessages,
                            )
                        }

                        PageParent.Ajouter -> FormulaireEnfant(
                            titre = texte("children.add.title"),
                            intro = texte("children.intro"),
                            niveaux = etat.niveaux,
                            langue = etat.langue,
                            formulaire = formulaire,
                            onEnvoyer = { prenom, niveau ->
                                modele.creerUnEnfant(prenom, niveau)
                            },
                        )

                        is PageParent.Modifier -> FormulaireEnfant(
                            titre = texte("children.edit.title"),
                            intro = null,
                            niveaux = etat.niveaux,
                            langue = etat.langue,
                            formulaire = formulaire,
                            prenomInitial = page.enfant.prenom,
                            niveauInitial = page.enfant.codeDeNiveau,
                            onEnvoyer = { prenom, niveau ->
                                modele.modifierUnEnfant(page.enfant.id, prenom, niveau)
                            },
                        )

                        PageParent.Reglages -> ReglagesEcran(
                            compte = compte,
                            adresse = adresse,
                            langues = etat.langues,
                            theme = theme,
                            formulaire = formulaire,
                            onEnregistrer = modele::modifierLeProfil,
                            onTheme = onTheme,
                            onChangerLeCode = { clesDePages = clesDePages + CLE_CHANGER_LE_CODE },
                            onSupprimerLeCompte = { clesDePages = clesDePages + CLE_SUPPRESSION },
                            onLicences = { clesDePages = clesDePages + CLE_LICENCES },
                            onDeconnexion = onSeDeconnecter,
                            onChangerLeMotDePasse = { ouvrir(CLE_MOT_DE_PASSE) },
                            onCodeOublie = { ouvrir(CLE_CODE_OUBLIE) },
                        )

                        PageParent.MotDePasse -> MotDePasseEcran(
                            formulaire = formulaire,
                            onEnvoyer = { nouveau, confirmation ->
                                modele.changerLeMotDePasse(nouveau, confirmation) { choisi ->
                                    conteneur.authentification?.changerLeMotDePasse(choisi)
                                }
                            },
                        )

                        PageParent.CodeOublie -> {
                            // L'âge de la connexion est relu ici : il a vieilli
                            // depuis l'ouverture du verrou.
                            LaunchedEffect(Unit) { modele.chargerLEspaceParent() }
                            CodeOublieEcran(
                                code = etat.code,
                                formulaire = formulaire,
                                onReinitialiser = modele::reinitialiserLeCode,
                                onSeReconnecter = onSeDeconnecter,
                            )
                        }

                        PageParent.Licences -> LicencesEcran()

                        PageParent.ChangerLeCode -> CodeParentalEcran(
                            formulaire = formulaire,
                            actuelDemande = true,
                            onEnvoyer = { nouveau, confirmation, actuel ->
                                modele.choisirLeCode(nouveau, confirmation, actuel)
                            },
                        )

                        PageParent.Abonnement -> AbonnementEcran(
                            acces = etat.acces,
                            langue = etat.langue,
                            fuseau = compte.timezone,
                        )

                        PageParent.Suppression -> SuppressionDuCompteEcran(
                            formulaire = formulaire,
                            onRefuserAvant = modele::refuserAvantDeConfirmer,
                            onSupprimer = { compris, mot, motAttendu, code ->
                                modele.supprimerLeCompte(
                                    compris, mot, motAttendu, code,
                                    apresSuppression = onSeDeconnecter,
                                )
                            },
                            onSeReconnecter = onSeDeconnecter,
                        )
                    }
                }
            }
        }
    }

    // La boîte ne se ferme qu'une fois le profil supprimé : un code faux doit se
    // lire DANS la boîte, à côté du champ, et non disparaître avec elle.
    LaunchedEffect(formulaire.cleDeSucces) {
        if (formulaire.cleDeSucces == "children.deleted") aSupprimer = null
    }

    aSupprimer?.let { enfant ->
        SuppressionDUnEnfant(
            enfant = enfant,
            formulaire = formulaire,
            onAnnuler = { aSupprimer = null },
            onSupprimer = { code -> modele.supprimerUnEnfant(enfant.id, code) },
        )
    }
}

/** Un écran de mise en route, et le retour d'un membre d'équipe s'il en a un. */
@Composable
private fun AvecRetour(retour: (() -> Unit)?, contenu: @Composable () -> Unit) {
    if (retour == null) {
        contenu()
        return
    }
    Column(modifier = Modifier.fillMaxSize()) {
        Box(modifier = Modifier.weight(1f)) { contenu() }
        LienDAdministration(retour)
    }
}

@Composable
private fun QuiJoueOuVerrou(
    etat: EtatEspaceParent,
    formulaire: EtatDuFormulaire,
    modele: ParentViewModel,
    onEnfantChoisi: (ProfilEnfant) -> Unit,
    onSeReconnecter: () -> Unit,
) {
    // Un changement de thème recrée l'activité : sans cela, le parent qui
    // tape son code se retrouve devant « Qui joue ? » au milieu de sa saisie.
    // `verrouAttendu` : un membre d'équipe arrive de l'administration, et a déjà
    // demandé son espace parent. Consommé aussitôt, pour ne pas resservir au
    // retour du mode enfant.
    var verrouDemande by rememberSaveable { mutableStateOf(etat.verrouAttendu) }
    LaunchedEffect(Unit) { modele.verrouPresente() }

    if (!verrouDemande) {
        QuiJoueEcran(
            enfants = etat.enfants,
            langue = etat.langue,
            onEnfantChoisi = onEnfantChoisi,
            onEspaceParent = {
                verrouDemande = true
                modele.effacerLeFormulaire()
            },
        )
    } else {
        BackHandler { verrouDemande = false }
        VerrouEcran(
            code = etat.code,
            formulaire = formulaire,
            onOuvrir = modele::ouvrirLeVerrou,
            onReinitialiser = modele::reinitialiserLeCode,
            onSeReconnecter = onSeReconnecter,
            cleDuPourquoi = "pin.gate.why.time",
            cleDuRetour = "children.picker.title",
            onRetour = {
                verrouDemande = false
                modele.effacerLeFormulaire()
            },
        )
    }

    // L'état du code (essais restants, fraîcheur de connexion) est lu au moment
    // où l'on demande le verrou, et non au démarrage : avant ce geste,
    // l'information ne sert à rien.
    LaunchedEffect(verrouDemande) {
        if (verrouDemande && etat.code == null) modele.chargerLEspaceParent()
    }
}

/**
 * SUPPRIMER UN PROFIL ENFANT — avec le code parental, et rien d'autre.
 *
 * `delete_child` est le SEUL chemin : le privilège DELETE a été retiré à
 * `authenticated` (ADR 0055). Un code faux revient en STATUT, pas en
 * exception — l'ignorer supprimerait un profil sans code.
 */
@Composable
private fun SuppressionDUnEnfant(
    enfant: ProfilEnfant,
    formulaire: EtatDuFormulaire,
    onAnnuler: () -> Unit,
    onSupprimer: (String) -> Unit,
) {
    var code by remember { mutableStateOf("") }
    AlertDialog(
        onDismissRequest = onAnnuler,
        title = { Text(texte("children.delete.title", mapOf("name" to enfant.prenom))) },
        text = {
            Column {
                Text(texte("children.delete.body"))
                ChampDeTexte(
                    valeur = code,
                    onValeurChangee = { code = it.filter(Char::isDigit) },
                    libelle = texte("onboarding.pin.field"),
                    motDePasse = true,
                    derniereAction = true,
                    etiquetteDeTest = EtiquettesParent.VERROU_CHAMP,
                )
                Text(texte("delete.pin.hint"))
                formulaire.cleDErreur?.let {
                    Encart(texte(it), etiquetteDeTest = EtiquettesParent.ERREUR)
                }
            }
        },
        confirmButton = {
            ContenuDeBoite {
            TextButton(
                onClick = { onSupprimer(code) },
                modifier = Modifier.testTag(EtiquettesParent.SUPPRESSION_CONFIRMER),
            ) { Text(texte("children.delete.confirm")) }
            }
        },
        dismissButton = {
            TextButton(onClick = onAnnuler) { Text(texte("common.cancel")) }
        },
    )
}

/**
 * L'ÉCRAN QUI SE REFUSE À ÊTRE UNE IMPASSE.
 *
 * Trouvé sur l'appareil le 2026-12-09, et pas en relisant le code : après la
 * suppression du compte, une session restée dans le coffre a rouvert
 * l'application sur « Quelque chose n'a pas fonctionné » — et rien d'autre. Pas
 * de bouton, pas de retour, pas de connexion : l'application était inutilisable
 * jusqu'à ce qu'on efface ses données depuis les réglages d'Android.
 *
 * Le jeton n'était pas « expiré » au sens cryptographique : il reste valide
 * jusqu'à son échéance, même quand le compte qu'il désigne n'existe plus. Le
 * client se croyait donc connecté, et le serveur refusait tout. C'est exactement
 * le cas qu'un parent rencontrera si son compte est supprimé depuis un autre
 * appareil — et c'est le cas que la recette produit à chaque exécution.
 *
 * La règle, désormais : **un écran qui ne peut rien afficher offre toujours une
 * sortie.** Se déconnecter vide le coffre et ramène à la connexion.
 */
@Composable
internal fun ImpasseDeChargement(cleDErreur: String, onSeDeconnecter: () -> Unit) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(OverLearnSpace.panelPadding),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
    ) {
        Encart(texte(cleDErreur), etiquetteDeTest = EtiquettesParent.ERREUR)
        LienSecondaire(
            libelle = texte("common.signOut"),
            onClick = onSeDeconnecter,
            etiquetteDeTest = EtiquettesParent.DECONNEXION,
        )
    }
}

@Composable
private fun ChargementParent() {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .testTag(EtiquettesParent.CHARGEMENT),
        contentAlignment = Alignment.Center,
    ) {
        CircularProgressIndicator()
    }
}
