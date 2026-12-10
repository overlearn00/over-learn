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
import fr.overlearn.core.enfant.motsDeLecture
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

    /*
      L'IDENTIFIANT DE LA SÉRIE EN COURS — ET POURQUOI IL VIT ICI.

      Une recréation de l'activité — le passage en thème sombre, une rotation,
      le retour après que le système a tué l'application — recompose l'écran de
      série à neuf, alors que le modèle, lui, survit. Si l'écran rouvrait une
      série à chaque fois, l'enfant qui tourne son téléphone au milieu d'une
      série en ouvrirait une DEUXIÈME en base, perdrait ses réponses et
      recommencerait à la question 1. On retient donc l'identifiant, et on
      REPREND la série : la base redit où en est l'enfant.

      Il est remis à zéro EXACTEMENT là où un geste demande une série neuve —
      la carte du jour, une matière choisie — et nulle part ailleurs. Le
      déduire de la composition ne suffisait pas : deux séries demandées avec
      les mêmes paramètres ne se distinguent pas, et la seconde rouvrait la
      première, déjà terminée. Vu le 2026-12-09 sur l'émulateur.
    */
    var idDeLaSerie by rememberSaveable { mutableStateOf<String?>(null) }
    val demanderUneSerie: (String, String?) -> Unit = { genre, matiere ->
        demarrage = DemarrageDeSerie(genre, matiere)
        idDeLaSerie = null
        serieOuverte = true
    }

    /*
      L'ONGLET « COURS », ET LA RESSOURCE OUVERTE PAR SON IDENTIFIANT.

      Même raisonnement que pour la série, et né du même défaut : une
      recréation de l'activité (thème sombre, rotation, retour après que le
      système a tué l'application) recompose l'écran à neuf alors que le modèle
      survit. On retient donc l'identifiant composé de la ressource — et le
      lecteur la ROUVRE, à la page que la base garde (`last_page`), au lieu de
      renvoyer l'enfant à la bibliothèque.
    */
    var coursOuverts by rememberSaveable { mutableStateOf(false) }
    var idDeLaRessource by rememberSaveable { mutableStateOf<String?>(null) }

    /*
      LA PROGRESSION, LES BADGES ET L'AVATAR (A5).

      Trois états de vue, enregistrés comme les autres : une recréation
      d'activité — le passage en thème sombre, une rotation — ne doit pas
      ramener l'enfant à l'accueil au milieu de l'éditeur d'avatar. Les écrans,
      eux, relisent la base : ils ne gardent aucun chiffre.
    */
    var progresOuverts by rememberSaveable { mutableStateOf(false) }
    var badgesOuverts by rememberSaveable { mutableStateOf(false) }
    var avatarOuvert by rememberSaveable { mutableStateOf(false) }

    val surface = SurfaceEnfant.depuis(
        aideOuverte = aideOuverte,
        choixOuvert = etat.choixOuvert,
        serieOuverte = serieOuverte,
        coursOuverts = coursOuverts,
        lectureOuverte = coursOuverts && idDeLaRessource != null,
        progresOuverts = progresOuverts,
        badgesOuverts = badgesOuverts,
        avatarOuvert = avatarOuvert,
    )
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
        idDeLaSerie = null
        modele.fermerLeChoix()
        // L'accueil est RELU : l'exercice du jour vient peut-être d'être fait.
        modele.chargerLAccueil()
    }

    BackHandler {
        when (EffetDuRetour.depuis(surface)) {
            // Fermer la ressource, PAS l'onglet : l'enfant revient à sa
            // bibliothèque, où il en ouvrira peut-être une autre.
            EffetDuRetour.REVENIR_AUX_COURS -> { idDeLaRessource = null }

            // Fermer la galerie, pas la progression : « Voir tous les badges »
            // vient de là, et le retour refait le chemin à l'envers.
            EffetDuRetour.REVENIR_AUX_PROGRES -> { badgesOuverts = false }

            EffetDuRetour.REVENIR_A_L_ACCUEIL -> {
                aideOuverte = false
                // Quitter une série la REFERME : une série laissée ouverte
                // compte encore le temps passé. Le retour ne fait pas sortir du
                // mode enfant pour autant (ADR 0072) : il ramène à l'accueil.
                if (surface == SurfaceEnfant.SERIE) {
                    serieOuverte = false
                    idDeLaSerie = null
                }
                coursOuverts = false
                idDeLaRessource = null
                progresOuverts = false
                badgesOuverts = false
                avatarOuvert = false
                modele.fermerLeChoix()
            }
            // `moveTaskToBack(true)` et non `finish()` : voir l'en-tête.
            EffetDuRetour.METTRE_EN_ARRIERE_PLAN -> { activite?.moveTaskToBack(true) }
        }
    }

    when (surface) {
        SurfaceEnfant.AIDE -> AideEcran(onFermer = { aideOuverte = false })

        SurfaceEnfant.COURS,
        SurfaceEnfant.LECTURE,
        -> LectureComplete(
            passerelle = passerelle,
            idDeLEnfant = enfant.id,
            locale = OverlearnLocale.resolve(langue),
            matieres = etat.matieres.map { it.code },
            nomDeMatiere = etat::nomDeMatiere,
            idDeLaRessource = idDeLaRessource,
            onRessource = { id -> idDeLaRessource = id },
            onFermerLesCours = { coursOuverts = false; idDeLaRessource = null },
        )

        SurfaceEnfant.PROGRES,
        SurfaceEnfant.BADGES,
        SurfaceEnfant.AVATAR,
        -> RecompensesCompletes(
            passerelle = passerelle,
            idDeLEnfant = enfant.id,
            locale = OverlearnLocale.resolve(langue),
            surface = surface,
            nomDeMatiere = { code -> etat.nomDeMatiere(code) },
            onBadges = { badgesOuverts = true },
            onEntrainement = {
                progresOuverts = false
                badgesOuverts = false
                avatarOuvert = false
                modele.ouvrirLeChoix()
            },
            onFermer = {
                when {
                    badgesOuverts -> badgesOuverts = false
                    else -> {
                        progresOuverts = false
                        avatarOuvert = false
                        // L'accueil est RELU : un badge vient peut-être d'être
                        // gagné, et l'avatar peut avoir changé.
                        modele.chargerLAccueil()
                    }
                }
            },
        )

        SurfaceEnfant.SERIE -> SerieComplete(
            passerelle = passerelle,
            idDeLEnfant = enfant.id,
            locale = OverlearnLocale.resolve(langue),
            demarrage = demarrage,
            idDeLaSerie = idDeLaSerie,
            onSerieOuverte = { id -> idDeLaSerie = id },
            onRetourAccueil = fermerLaSerie,
        )

        SurfaceEnfant.CHOIX_DE_MATIERE -> ChoixDeMatiereEcran(
            etat = etat,
            onFermer = modele::fermerLeChoix,
            onCommencer = demanderUneSerie,
        )

        SurfaceEnfant.ACCUEIL -> AccueilAvecSesRecompenses(
            passerelle = passerelle,
            idDeLEnfant = enfant.id,
            locale = OverlearnLocale.resolve(langue),
            prenom = enfant.prenom,
            niveau = enfant.niveau(langue),
            etat = etat,
            onEntrainement = modele::ouvrirLeChoix,
            onCommencerLaSerie = { matiere -> demanderUneSerie("practice", matiere) },
            onCours = { coursOuverts = true; idDeLaRessource = null },
            onProgres = { progresOuverts = true },
            onBadges = { progresOuverts = true; badgesOuverts = true },
            onAvatar = { avatarOuvert = true },
            onAide = { aideOuverte = true },
            onSortir = { porteDuCode = true },
            // REPRENDRE OUVRE LE LECTEUR, pas la bibliothèque : la surface des
            // cours s'ouvre AVEC l'identifiant, et `LectureComplete` retrouve
            // la ressource dans ce que la base vient de rendre, à la page
            // qu'elle a gardée. Le retour ramène ensuite à la bibliothèque,
            // comme pour toute ressource ouverte.
            onReprendre = { id -> coursOuverts = true; idDeLaRessource = id },
        )
    }
}

/**
 * L'ONGLET « COURS » EN ENTIER : la bibliothèque, le lecteur, les réglages.
 *
 * LE MODÈLE EST ICI ET PAS DANS `ModeEnfantComplet`, pour qu'il meure avec
 * l'onglet : garder une bibliothèque lue en mémoire pendant une série
 * afficherait, au retour, un avancement d'avant la lecture.
 *
 * LA RESSOURCE EST ROUVERTE APRÈS UNE RECRÉATION D'ACTIVITÉ. `idDeLaRessource`
 * survit (il est `rememberSaveable` chez l'appelant) ; l'état du modèle, lui,
 * disparaît si le système a tué l'application. On rouvre donc dès que la liste
 * est relue, à la page que la base garde — c'est le défaut corrigé en A3b sur
 * la série, repris ici avant qu'il ne se reproduise.
 */
@Composable
private fun LectureComplete(
    passerelle: PasserelleEnfant,
    idDeLEnfant: String,
    locale: OverlearnLocale,
    matieres: List<String>,
    nomDeMatiere: (String?) -> String,
    idDeLaRessource: String?,
    onRessource: (String?) -> Unit,
    onFermerLesCours: () -> Unit,
) {
    val modele: LectureViewModel = viewModel(
        factory = LectureViewModel.fabrique(passerelle, idDeLEnfant, locale),
    )
    val etat by modele.etat.collectAsStateWithLifecycle()

    /*
      LA VOIX VIT AVEC L'ONGLET (A8).

      Elle est créée ici et rendue quand l'onglet se ferme : aucun moteur de
      synthèse n'est lié pendant qu'un enfant fait une série. `rememberVoix`
      l'arrête aussi quand l'écran passe en arrière-plan — verrouillage, appel
      entrant, bascule d'application — parce qu'une voix qui continue dans la
      poche est un défaut, pas un détail.

      Elle est ici plutôt que dans la branche du lecteur parce que l'écran de
      confort en a besoin lui aussi : il n'affiche le réglage de vitesse que
      s'il y a une voix à régler.
    */
    val voix = rememberVoix(locale)
    val etatDeLaVoix by voix.etat.collectAsStateWithLifecycle()

    LaunchedEffect(Unit) { modele.ouvrir() }

    /*
      TOURNER LA PAGE, OU CHANGER DE RESSOURCE, FAIT TAIRE LA VOIX.

      Sans cela, la voix de la page précédente continuerait sur le texte
      suivant : l'enfant verrait une page et en entendrait une autre, et le
      surlignage tomberait sur des mots qui ne sont plus là. C'est ce que le
      web fait depuis toujours (`goTo` appelle `stop`).
    */
    LaunchedEffect(etat.ouverte?.entree?.id, etat.ouverte?.page) { voix.arreter() }

    // L'identifiant remonte à l'appelant : c'est lui qui décide de la surface,
    // et donc de ce que fait le retour arrière.
    val idEnCours = etat.ouverte?.entree?.id
    LaunchedEffect(idEnCours) { if (idEnCours != null) onRessource(idEnCours) }

    // La reprise après recréation : la ressource retenue, retrouvée dans la
    // liste que la base vient de rendre.
    LaunchedEffect(etat.bibliothequeLue, idDeLaRessource) {
        if (idDeLaRessource != null && etat.ouverte == null && etat.bibliothequeLue) {
            val entree = (etat.aReprendre + etat.entrees).firstOrNull { it.id == idDeLaRessource }
            if (entree != null) {
                modele.ouvrirLaRessource(entree)
            } else {
                // La ressource a été dépubliée entre-temps : on revient à la
                // bibliothèque plutôt que d'ouvrir un lecteur vide.
                onRessource(null)
            }
        }
    }

    when {
        etat.reglagesOuverts && etat.ouverte != null -> ReglagesDeLectureEcran(
            confort = etat.confort,
            voixDisponible = etatDeLaVoix.disponible,
            onPlusGrand = modele::plusGrand,
            onPlusPetit = modele::plusPetit,
            onInterligne = modele::interligne,
            onLettres = modele::lettres,
            onVitesse = modele::vitesse,
            onPoliceDys = modele::basculerLaPoliceDys,
            onFermer = modele::fermerLesReglages,
        )

        etat.ouverte != null -> LecteurEcran(
            etat = etat,
            voix = etatDeLaVoix,
            onPagePrecedente = modele::pagePrecedente,
            onPageSuivante = modele::pageSuivante,
            /*
              TOUCHER UN MOT LE FAIT LIRE (A8) — c'est ce qu'`onMot` attendait.

              LA VITESSE VIENT DE LA BASE et non d'une constante : c'est la
              préférence du profil (`set_reading_preferences`, ADR 0059),
              partagée par les trois clients. Elle est un facteur autour de 1 ;
              `vitesseDuMoteur` la traduit dans l'échelle d'Android et la borne
              à ce que le moteur sait faire.
            */
            onMot = { mot -> voix.lireUnMot(mot, etat.confort.vitesse) },
            onEcouter = {
                etat.ouverte?.courante?.let { page ->
                    voix.lireLaPage(page.corps, motsDeLecture(page.corps), etat.confort.vitesse)
                }
            },
            onArreterLaVoix = voix::arreter,
            onReglages = modele::ouvrirLesReglages,
            onFermer = {
                modele.fermerLaRessource()
                onRessource(null)
            },
        )

        else -> CoursEcran(
            etat = etat,
            nomDeMatiere = nomDeMatiere,
            matieres = matieres,
            onFiltrer = modele::filtrer,
            onOuvrir = modele::ouvrirLaRessource,
            onFermer = onFermerLesCours,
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
 *
 * UNE SÉRIE SE REPREND, ELLE NE SE REFAIT PAS : `idDeLaSerie` vaut `null`
 * quand l'enfant vient de demander une série, et porte son identifiant une
 * fois la base l'ayant ouverte. Le premier cas ouvre, le second reprend. La
 * décision de l'oublier appartient au mode enfant, pas à cet écran.
 */
@Composable
private fun SerieComplete(
    passerelle: PasserelleEnfant,
    idDeLEnfant: String,
    locale: OverlearnLocale,
    demarrage: DemarrageDeSerie,
    idDeLaSerie: String?,
    onSerieOuverte: (String) -> Unit,
    onRetourAccueil: () -> Unit,
) {
    val modele: SerieViewModel = viewModel(
        factory = SerieViewModel.fabrique(passerelle, idDeLEnfant, locale),
    )
    val etat by modele.etat.collectAsStateWithLifecycle()

    val idEnCours = etat.serie?.session?.id
    LaunchedEffect(idEnCours) { if (idEnCours != null) onSerieOuverte(idEnCours) }

    LaunchedEffect(demarrage) {
        if (idDeLaSerie == null) {
            modele.ouvrir(demarrage.genre, demarrage.codeDeMatiere)
        } else {
            modele.reprendre(idDeLaSerie)
        }
    }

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

/**
 * LA PROGRESSION, LES BADGES ET L'AVATAR, AUTOUR D'UN SEUL MODÈLE.
 *
 * Un modèle pour les trois écrans, parce qu'ils lisent les MÊMES choses : les
 * badges servent à la galerie, à la progression et au déblocage des pièces. En
 * ouvrir trois ferait trois fois les mêmes appels, et trois listes rangées
 * séparément — c'est ainsi qu'un badge finit « à gagner » sur un écran et
 * « gagné » sur l'autre.
 *
 * CHAQUE SURFACE RELIT CE QU'ELLE MONTRE en s'ouvrant : un badge gagné pendant
 * une série doit apparaître au retour, et l'avatar enregistré doit se revoir.
 */
@Composable
private fun RecompensesCompletes(
    passerelle: PasserelleEnfant,
    idDeLEnfant: String,
    locale: OverlearnLocale,
    surface: SurfaceEnfant,
    nomDeMatiere: (String?) -> String,
    onBadges: () -> Unit,
    onEntrainement: () -> Unit,
    onFermer: () -> Unit,
) {
    val modele: RecompensesViewModel = viewModel(
        factory = RecompensesViewModel.fabrique(passerelle, idDeLEnfant, locale),
    )
    val etat by modele.etat.collectAsStateWithLifecycle()

    LaunchedEffect(surface) {
        when (surface) {
            SurfaceEnfant.PROGRES -> modele.ouvrirLaProgression()
            SurfaceEnfant.BADGES -> modele.ouvrirLesBadges()
            SurfaceEnfant.AVATAR -> modele.ouvrirLAvatar()
            else -> Unit
        }
    }

    when (surface) {
        SurfaceEnfant.BADGES -> BadgesEcran(
            etat = etat,
            onFermer = onFermer,
        )

        SurfaceEnfant.AVATAR -> AvatarEcran(
            etat = etat,
            onEnregistrer = modele::enregistrerLAvatar,
            onFermer = { modele.effacerLesMessages(); onFermer() },
            avecLesDefauts = modele::avecLesDefauts,
        )

        else -> ProgresEcran(
            etat = etat,
            locale = locale,
            nomDeMatiere = { code -> nomDeMatiere(code) },
            onBadges = onBadges,
            onEntrainement = onEntrainement,
            onFermer = onFermer,
        )
    }
}

/**
 * L'ACCUEIL ET SA COLONNE DE CÔTÉ.
 *
 * L'écran d'accueil ne lit rien, comme tous les écrans de cette application :
 * c'est cet hôte qui tient le modèle des récompenses et lui passe son état. La
 * colonne (avatar, bulle, série, badges) vient d'un AUTRE modèle que le reste
 * de l'accueil parce que ses morceaux peuvent manquer sans que l'accueil
 * manque — sans l'exercice du jour, non.
 */
@Composable
private fun AccueilAvecSesRecompenses(
    passerelle: PasserelleEnfant,
    idDeLEnfant: String,
    locale: OverlearnLocale,
    prenom: String,
    niveau: String,
    etat: EtatModeEnfant,
    onEntrainement: (String?) -> Unit,
    onCommencerLaSerie: (String?) -> Unit,
    onCours: () -> Unit,
    onProgres: () -> Unit,
    onBadges: () -> Unit,
    onAvatar: () -> Unit,
    onAide: () -> Unit,
    onSortir: () -> Unit,
    onReprendre: (String) -> Unit,
) {
    val modele: RecompensesViewModel = viewModel(
        factory = RecompensesViewModel.fabrique(passerelle, idDeLEnfant, locale),
    )
    val recompenses by modele.etat.collectAsStateWithLifecycle()

    // `Unit` et non la surface : l'accueil se recompose souvent, et relire
    // quatre fonctions à chaque passage ferait quatre appels pour rien. Les
    // retours d'écran relisent, eux, par `chargerLAccueil`.
    LaunchedEffect(Unit) { modele.ouvrirLAccueil() }

    AccueilEnfantEcran(
        prenom = prenom,
        niveau = niveau,
        etat = etat,
        recompenses = recompenses,
        onEntrainement = onEntrainement,
        onCommencerLaSerie = onCommencerLaSerie,
        onCours = onCours,
        onReprendre = onReprendre,
        onProgres = onProgres,
        onBadges = onBadges,
        onAvatar = onAvatar,
        onAide = onAide,
        onSortir = onSortir,
    )
}
