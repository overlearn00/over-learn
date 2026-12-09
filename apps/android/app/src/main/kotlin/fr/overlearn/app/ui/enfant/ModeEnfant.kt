package fr.overlearn.app.ui.enfant

import android.app.Activity
import androidx.activity.compose.BackHandler
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import fr.overlearn.app.AppContainer
import fr.overlearn.app.ui.parent.EtatDuFormulaire
import fr.overlearn.app.ui.parent.VerrouEcran
import fr.overlearn.core.enfant.EffetDuRetour
import fr.overlearn.core.enfant.SurfaceEnfant
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.core.parent.VerdictDuCode

/**
 * LE MODE ENFANT — trois surfaces, et le retour arrière qui ne sort pas.
 *
 * SORTIR PASSE PAR LE CODE PARENTAL, ET REVIENT À « QUI JOUE ? », pas à
 * l'espace parent. C'est la différence qui compte : l'enfant qui a vu le code
 * se taper arriverait sinon sur les réglages du compte et sur sa suppression.
 *
 * LE RETOUR ARRIÈRE SYSTÈME NE FAIT JAMAIS SORTIR DU MODE ENFANT (ADR 0072).
 * À la racine, il met l'application en arrière-plan comme le bouton d'accueil ;
 * il ne la termine pas, parce qu'un enfant qui appuie par réflexe pendant une
 * lecture perdrait sa page — et parce qu'au relancement l'aiguillage le
 * ramènerait de toute façon ici. À l'intérieur, il ramène à l'accueil de
 * l'élève. Depuis la porte du code, il revient en mode enfant : la porte est
 * une destination, pas un passage.
 */
@Composable
public fun ModeEnfantComplet(
    conteneur: AppContainer,
    enfant: ProfilEnfant,
    langue: String,
    onSortie: () -> Unit,
) {
    val passerelle = conteneur.passerelleEnfant
    if (passerelle == null) {
        // La composition n'a pas de passerelle (configuration incomplète) : on
        // le dit au lieu d'afficher un écran vide.
        ModeEnfantSansPasserelle(onSortie)
        return
    }

    val modele: EnfantViewModel = viewModel(
        factory = EnfantViewModel.fabrique(passerelle, enfant, langue),
    )
    val etat by modele.etat.collectAsStateWithLifecycle()

    // L'AIDE EST LE SEUL ÉTAT DE VUE DU MODE ENFANT, et elle est ici plutôt que
    // dans le modèle : cet écran ne lit rien, il doit s'ouvrir même quand le
    // modèle est en erreur ou l'appareil hors ligne.
    var aideOuverte by rememberSaveable { mutableStateOf(false) }
    var porteDuCode by rememberSaveable { mutableStateOf(false) }
    var codeRefuse by rememberSaveable { mutableStateOf<String?>(null) }

    val surface = SurfaceEnfant.depuis(aideOuverte, etat.choixOuvert)
    val activite = LocalContext.current as? Activity

    if (porteDuCode) {
        // La porte du code a son propre retour, et il ramène EN MODE ENFANT.
        BackHandler { porteDuCode = false; codeRefuse = null }
        PorteDeSortie(
            conteneur = conteneur,
            cleDErreur = codeRefuse,
            onVerdict = { verdict ->
                codeRefuse = verdict.cleDErreur
                if (verdict == VerdictDuCode.OK) onSortie()
            },
            onAnnuler = { porteDuCode = false; codeRefuse = null },
        )
        return
    }

    BackHandler {
        when (EffetDuRetour.depuis(surface)) {
            EffetDuRetour.REVENIR_A_L_ACCUEIL -> {
                aideOuverte = false
                modele.fermerLeChoix()
            }
            // `moveTaskToBack(true)` et non `finish()` : voir l'en-tête.
            EffetDuRetour.METTRE_EN_ARRIERE_PLAN -> { activite?.moveTaskToBack(true) }
        }
    }

    when (surface) {
        SurfaceEnfant.AIDE -> AideEcran(onFermer = { aideOuverte = false })

        SurfaceEnfant.CHOIX_DE_MATIERE -> ChoixDeMatiereEcran(
            etat = etat,
            onFermer = modele::fermerLeChoix,
        )

        SurfaceEnfant.ACCUEIL -> AccueilEnfantEcran(
            prenom = enfant.prenom,
            niveau = enfant.niveau(langue),
            etat = etat,
            onEntrainement = modele::ouvrirLeChoix,
            onAide = { aideOuverte = true },
            onSortir = { porteDuCode = true },
        )
    }
}

/**
 * LA PORTE DE SORTIE : le code parental, vérifié PAR LE SERVEUR.
 *
 * Rien n'est comparé ici. `verify_parent_pin` rend un STATUT — et pas une
 * exception —, parce qu'un code faux doit être COMPTÉ : lever aurait annulé la
 * transaction, et donc le compteur d'essais.
 */
@Composable
private fun PorteDeSortie(
    conteneur: AppContainer,
    cleDErreur: String?,
    onVerdict: (VerdictDuCode) -> Unit,
    onAnnuler: () -> Unit,
) {
    val modele: SortieViewModel = viewModel(
        factory = SortieViewModel.fabrique(conteneur.passerelleParent),
    )
    val enCours by modele.enCours.collectAsStateWithLifecycle()

    VerrouEcran(
        code = null,
        formulaire = EtatDuFormulaire(cleDErreur = cleDErreur, enCours = enCours),
        onOuvrir = { code -> modele.verifier(code, onVerdict) },
        // Le code oublié ne se règle pas depuis le mode enfant : c'est un
        // geste d'adulte, et il vit derrière la même porte, côté parent.
        onReinitialiser = { _, _ -> },
        onSeReconnecter = onAnnuler,
        cleDeContexte = "pin.gate.why.childMode",
    )
}

@Composable
private fun ModeEnfantSansPasserelle(onSortie: () -> Unit) {
    LaunchedEffect(Unit) { onSortie() }
}
