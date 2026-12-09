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
import androidx.compose.runtime.saveable.Saver
import androidx.compose.runtime.saveable.listSaver
import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.core.i18n.OverlearnLocale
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

    /*
      LA SÉRIE EN COURS, PAR SON IDENTIFIANT, ET ENREGISTRÉE.

      Une série est ouverte PAR LA BASE : elle existe, elle compte le temps
      passé, et elle survit à l'application. Garder seulement un objet en
      mémoire aurait perdu une série en cours à la première rotation d'écran ou
      au premier passage en arrière-plan — l'enfant serait revenu à l'accueil et
      la série serait restée ouverte en base, à compter dans le vide.

      « ouverte » (sans identifiant) est l'instant entre le geste et la réponse
      de `start_attempt_session` : l'écran de série s'affiche en attente plutôt
      que de laisser l'accueil immobile.
    */
    var serieOuverte by rememberSaveable { mutableStateOf(false) }

    /** Ce qu'il faut demander à la base pour ouvrir la série : son genre, et sa
     *  matière éventuelle. Le niveau, non : il vient de `children`. */
    var demarrage by rememberSaveable(stateSaver = SAUVEGARDE_DU_DEMARRAGE) {
        mutableStateOf(DemarrageDeSerie("practice", null))
    }

    val surface = SurfaceEnfant.depuis(aideOuverte, etat.choixOuvert, serieOuverte)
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

    val fermerLaSerie: () -> Unit = {
        serieOuverte = false
        modele.fermerLeChoix()
        // L'accueil est RELU : l'exercice du jour vient peut-être d'être fait.
        modele.chargerLAccueil()
    }

    BackHandler {
        when (EffetDuRetour.depuis(surface)) {
            EffetDuRetour.REVENIR_A_L_ACCUEIL -> {
                aideOuverte = false
                // Quitter une série la REFERME : une série laissée ouverte
                // compte encore le temps passé. Le retour ne fait pas sortir du
                // mode enfant pour autant (ADR 0072) : il ramène à l'accueil.
                if (surface == SurfaceEnfant.SERIE) serieOuverte = false
                modele.fermerLeChoix()
            }
            // `moveTaskToBack(true)` et non `finish()` : voir l'en-tête.
            EffetDuRetour.METTRE_EN_ARRIERE_PLAN -> { activite?.moveTaskToBack(true) }
        }
    }

    when (surface) {
        SurfaceEnfant.AIDE -> AideEcran(onFermer = { aideOuverte = false })

        SurfaceEnfant.SERIE -> SerieComplete(
            passerelle = passerelle,
            idDeLEnfant = enfant.id,
            locale = OverlearnLocale.resolve(langue),
            demarrage = demarrage,
            onRetourAccueil = fermerLaSerie,
        )

        SurfaceEnfant.CHOIX_DE_MATIERE -> ChoixDeMatiereEcran(
            etat = etat,
            onFermer = modele::fermerLeChoix,
            onCommencer = { genre, matiere ->
                demarrage = DemarrageDeSerie(genre, matiere)
                serieOuverte = true
            },
        )

        SurfaceEnfant.ACCUEIL -> AccueilEnfantEcran(
            prenom = enfant.prenom,
            niveau = enfant.niveau(langue),
            etat = etat,
            onEntrainement = modele::ouvrirLeChoix,
            onCommencerLaSerie = { matiere ->
                demarrage = DemarrageDeSerie("practice", matiere)
                serieOuverte = true
            },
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

/** Le genre d'une série et sa matière : ce que `start_attempt_session` attend. */
public data class DemarrageDeSerie(val genre: String, val codeDeMatiere: String?)

private val SAUVEGARDE_DU_DEMARRAGE: Saver<DemarrageDeSerie, Any> = listSaver(
    save = { listOf(it.genre, it.codeDeMatiere.orEmpty()) },
    restore = {
        DemarrageDeSerie(
            genre = it[0] as String,
            codeDeMatiere = (it[1] as String).takeIf { code -> code.isNotEmpty() },
        )
    },
)

/**
 * LA SÉRIE, AVEC SON PROPRE MODÈLE.
 *
 * Il est fabriqué à l'entrée dans la série et jeté à la sortie : aucune donnée
 * de série ne traîne sur l'accueil, et une série finie ne laisse rien derrière
 * elle. `ouvrir` ne part qu'UNE FOIS par démarrage — sans cela, une recomposition
 * ouvrirait une deuxième série en base, et l'enfant en aurait deux ouvertes
 * pour un seul geste.
 */
@Composable
private fun SerieComplete(
    passerelle: PasserelleEnfant,
    idDeLEnfant: String,
    locale: OverlearnLocale,
    demarrage: DemarrageDeSerie,
    onRetourAccueil: () -> Unit,
) {
    val modele: SerieViewModel = viewModel(
        factory = SerieViewModel.fabrique(passerelle, idDeLEnfant, locale),
    )
    val etat by modele.etat.collectAsStateWithLifecycle()

    LaunchedEffect(demarrage) { modele.ouvrir(demarrage.genre, demarrage.codeDeMatiere) }

    SerieEcran(
        etat = etat,
        onRepondre = modele::repondre,
        onContinuer = modele::continuer,
        onTerminer = modele::terminer,
        onRetourAccueil = { modele.quitter(onRetourAccueil) },
    )
}

@Composable
private fun ModeEnfantSansPasserelle(onSortie: () -> Unit) {
    LaunchedEffect(Unit) { onSortie() }
}
