package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.Modifier
import fr.overlearn.core.enfant.OngletEnfant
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
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.PasserelleParent
import fr.overlearn.app.i18n.texte
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.app.ui.parent.EtatDuFormulaire
import fr.overlearn.app.ui.parent.VerrouEcran
import fr.overlearn.core.enfant.EffetDuRetour
import fr.overlearn.core.enfant.SaisieDeSerie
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
    passerelle: PasserelleEnfant?,
    /** Ne sert qu'à la porte du code : `verify_parent_pin`. */
    passerelleParent: PasserelleParent?,
    enfant: ProfilEnfant,
    langue: String,
    /**
     * LE THÈME DESCEND JUSQU'ICI (lot A10), parce que l'enfant le règle
     * désormais lui-même.
     *
     * Il reste un réglage de l'APPAREIL (`Reglages`, ADR 0044) et non du
     * profil : il ne part pas en base, et il est le même pour l'enfant et pour
     * le parent sur ce téléphone-là. C'est l'ÉCRAN qui change, pas la nature du
     * réglage — un enfant qui lit mal en sombre n'a plus à appeler un adulte
     * pour changer les couleurs.
     */
    theme: ModeDeTheme,
    onTheme: (ModeDeTheme) -> Unit,
    /** Le bon code a été tapé : retour à « Qui joue ? ». */
    onSortie: () -> Unit,
) {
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

    /*
      LE TEXTE QU'ON EST ALLÉ RELIRE, PAR SON `slug` (lot A9).

      Il vit ICI, à côté de la série, et non dans l'écran de série : c'est cet
      hôte qui tient le retour arrière système, et le retour depuis un texte
      relu doit faire EXACTEMENT ce que fait le bouton « Revenir aux
      questions ». Deux endroits auraient fini par ne plus dire la même chose.

      Enregistré comme le reste : un enfant peut tourner son téléphone pendant
      qu'il relit, et il doit retrouver sa page de texte, puis sa question.
    */
    var slugARelire by rememberSaveable { mutableStateOf<String?>(null) }

    val demanderUneSerie: (String, String?) -> Unit = { genre, matiere ->
        demarrage = DemarrageDeSerie(genre, matiere)
        idDeLaSerie = null
        // Une série neuve ne garde pas le texte de l'ancienne : sans cela, la
        // première question de la nouvelle série s'ouvrirait sur un lecteur.
        slugARelire = null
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

    /**
     * « MON CONFORT DE LECTURE » (lot A10), enregistré comme les autres : un
     * enfant qui passe l'application en sombre DEPUIS cet écran recrée
     * l'activité, et il doit retrouver l'écran où il règle, pas l'accueil.
     * C'est le cas le plus courant de cette surface, pas un cas limite.
     */
    var confortOuvert by rememberSaveable { mutableStateOf(false) }

    val surface = SurfaceEnfant.depuis(
        aideOuverte = aideOuverte,
        choixOuvert = etat.choixOuvert,
        serieOuverte = serieOuverte,
        coursOuverts = coursOuverts,
        lectureOuverte = coursOuverts && idDeLaRessource != null,
        progresOuverts = progresOuverts,
        badgesOuverts = badgesOuverts,
        avatarOuvert = avatarOuvert,
        confortOuvert = confortOuvert,
        relectureOuverte = slugARelire != null,
    )
    val activite = LocalContext.current as? Activity

    if (porteDuCode) {
        // La porte du code a son propre retour, et il ramène EN MODE ENFANT.
        PorteDuCode(
            passerelle = passerelleParent,
            onOuverte = onSortie,
            onAnnuler = { porteDuCode = false },
        )
        return
    }

    val fermerLaSerie: () -> Unit = {
        serieOuverte = false
        idDeLaSerie = null
        slugARelire = null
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

            /*
              REFERMER LE TEXTE RELU, ET RIEN D'AUTRE.

              La série n'est ni close ni relancée : `serieOuverte` et
              `idDeLaSerie` ne bougent pas, le modèle de série n'a rien à
              redemander, et la réponse cochée est toujours cochée. Le geste
              système fait donc la MÊME chose que le bouton « Revenir aux
              questions » — et c'est un défaut que seule une vraie main aurait
              trouvé si les deux chemins avaient divergé.
            */
            EffetDuRetour.REVENIR_AUX_QUESTIONS -> { slugARelire = null }

            EffetDuRetour.REVENIR_A_L_ACCUEIL -> {
                aideOuverte = false
                // Quitter une série la REFERME : une série laissée ouverte
                // compte encore le temps passé. Le retour ne fait pas sortir du
                // mode enfant pour autant (ADR 0072) : il ramène à l'accueil.
                if (surface == SurfaceEnfant.SERIE) {
                    serieOuverte = false
                    idDeLaSerie = null
                    slugARelire = null
                }
                coursOuverts = false
                idDeLaRessource = null
                progresOuverts = false
                badgesOuverts = false
                avatarOuvert = false
                confortOuvert = false
                modele.fermerLeChoix()
            }
            // `moveTaskToBack(true)` et non `finish()` : voir l'en-tête.
            EffetDuRetour.METTRE_EN_ARRIERE_PLAN -> { activite?.moveTaskToBack(true) }
        }
    }

    /*
      CHANGER D'ONGLET REFERME TOUT CE QUI ÉTAIT OUVERT, série comprise : une
      série laissée derrière compterait encore le temps passé. C'est le même
      état que le retour à l'accueil, puis la destination par-dessus.
    */
    val allerA: (OngletEnfant) -> Unit = { onglet ->
        aideOuverte = false
        serieOuverte = false
        idDeLaSerie = null
        slugARelire = null
        idDeLaRessource = null
        badgesOuverts = false
        avatarOuvert = false
        confortOuvert = false
        coursOuverts = onglet == OngletEnfant.COURS
        progresOuverts = onglet == OngletEnfant.PROGRES
        modele.fermerLeChoix()
        when (onglet) {
            OngletEnfant.ACCUEIL -> modele.chargerLAccueil()
            OngletEnfant.EXERCICES -> modele.ouvrirLeChoix()
            OngletEnfant.COURS, OngletEnfant.PROGRES -> Unit
        }
    }

    Column(modifier = Modifier.fillMaxSize()) {
        // UN SEUL EMPLACEMENT pour toutes les surfaces : la barre peut
        // disparaître (relecture) sans démonter la série derrière le texte.
        Box(modifier = Modifier.weight(1f)) {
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

                SurfaceEnfant.CONFORT -> ConfortDeLEnfant(
                    passerelle = passerelle,
                    idDeLEnfant = enfant.id,
                    locale = OverlearnLocale.resolve(langue),
                    theme = theme,
                    onTheme = onTheme,
                    onFermer = { confortOuvert = false },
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

                /*
                  LA SÉRIE ET LA RELECTURE PARTAGENT UN SEUL APPEL, et ce n'est pas une
                  économie de lignes : c'est la condition pour que la série NE BOUGE
                  PAS pendant qu'on relit.

                  Deux branches auraient fait deux emplacements de composition, donc un
                  `SerieComplete` démonté puis remonté — et avec lui le modèle de série,
                  la question en cours et la réponse cochée. Un seul appel garde le même
                  emplacement : le lecteur se pose DEVANT la série, dedans. C'est
                  exactement ce que font déjà `COURS` et `LECTURE` pour la bibliothèque.
                */
                SurfaceEnfant.SERIE,
                SurfaceEnfant.RELECTURE,
                -> SerieComplete(
                    passerelle = passerelle,
                    idDeLEnfant = enfant.id,
                    locale = OverlearnLocale.resolve(langue),
                    demarrage = demarrage,
                    idDeLaSerie = idDeLaSerie,
                    onSerieOuverte = { id -> idDeLaSerie = id },
                    onRetourAccueil = fermerLaSerie,
                    slugARelire = slugARelire,
                    onRelire = { slug -> slugARelire = slug },
                    onRetourAuxQuestions = { slugARelire = null },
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
                    onConfort = { confortOuvert = true },
                    onAide = { aideOuverte = true },
                    onSortir = { porteDuCode = true },
                    // CHANGER D'ENFANT PASSE PAR LA MÊME PORTE (décision
                    // d'Ibrahima, ADR 0076) : « Qui joue ? » montre la fratrie,
                    // et jouer sous un autre prénom est un geste d'adulte.
                    onChangerDEnfant = { porteDuCode = true },
                    // REPRENDRE OUVRE LE LECTEUR, pas la bibliothèque : la surface des
                    // cours s'ouvre AVEC l'identifiant, et `LectureComplete` retrouve
                    // la ressource dans ce que la base vient de rendre, à la page
                    // qu'elle a gardée. Le retour ramène ensuite à la bibliothèque,
                    // comme pour toute ressource ouverte.
                    onReprendre = { id -> coursOuverts = true; idDeLaRessource = id },
                )
            }
        }
        OngletEnfant.depuis(surface)?.let { actif ->
            BarreDOnglets(actif = actif, onOnglet = allerA)
        }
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
 * LA PORTE DU CODE, CÔTÉ ENFANT : le code parental, vérifié PAR LE SERVEUR.
 *
 * Trois gestes y mènent — sortir du mode enfant, changer d'enfant, et la
 * reprise d'un profil disparu (`RepriseDuModeEnfant`) —, et il n'y a qu'une
 * porte : une seconde aurait fini par ne plus demander la même chose.
 *
 * Rien n'est comparé ici. `verify_parent_pin` rend un STATUT — et pas une
 * exception —, parce qu'un code faux doit être COMPTÉ : lever aurait annulé la
 * transaction, et donc le compteur d'essais.
 */
@Composable
internal fun PorteDuCode(
    passerelle: PasserelleParent?,
    onOuverte: () -> Unit,
    /** Revenir chez l'enfant en cours. `null` : il n'y a plus d'enfant. */
    onAnnuler: (() -> Unit)?,
    // Le code oublié ne se règle pas depuis le mode enfant : c'est un geste
    // d'adulte, et il vit derrière la même porte, côté parent.
    onSeReconnecter: () -> Unit = { onAnnuler?.invoke() },
) {
    val modele: SortieViewModel = viewModel(
        factory = SortieViewModel.fabrique(passerelle),
    )
    val enCours by modele.enCours.collectAsStateWithLifecycle()
    var cleDErreur by rememberSaveable { mutableStateOf<String?>(null) }

    BackHandler(enabled = onAnnuler != null) { onAnnuler?.invoke() }

    VerrouEcran(
        code = null,
        formulaire = EtatDuFormulaire(cleDErreur = cleDErreur, enCours = enCours),
        onOuvrir = { code ->
            modele.verifier(code) { verdict ->
                cleDErreur = verdict.cleDErreur
                if (verdict == VerdictDuCode.OK) onOuverte()
            }
        },
        onReinitialiser = { _, _ -> },
        onSeReconnecter = onSeReconnecter,
        cleDeContexte = "pin.gate.why.childMode",
        cleDuRetour = if (onAnnuler != null) "pin.gate.backToChild" else null,
        onRetour = { onAnnuler?.invoke() },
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
 *
 * LE TEXTE RELU SE POSE DEVANT, ICI MÊME (lot A9). Tant que `slugARelire` porte
 * un texte, c'est le lecteur qui s'affiche — mais cette fonction, elle, reste
 * composée : le modèle de série garde sa question, son avancement et son
 * horloge, et la SAISIE (le choix coché) est tenue ici, au-dessus de l'écran,
 * pour la même raison. Rien n'est redemandé à la base au retour, parce que rien
 * n'a été abandonné.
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
    slugARelire: String?,
    onRelire: (String) -> Unit,
    onRetourAuxQuestions: () -> Unit,
) {
    val modele: SerieViewModel = viewModel(
        factory = SerieViewModel.fabrique(passerelle, idDeLEnfant, locale),
    )
    val etat by modele.etat.collectAsStateWithLifecycle()

    /*
      LE CHOIX COCHÉ, AU-DESSUS DE L'ÉCRAN DE SÉRIE.

      Il vivait DANS `SerieEcran`, dans un `rememberSaveable` dont la clé était
      l'identifiant de la question. Depuis qu'on peut aller relire, cet écran
      sort de la composition le temps de la lecture — et un `rememberSaveable`
      qui sort de la composition meurt. L'enfant revenait sur sa question avec sa
      réponse décochée.
      La remise à zéro quand la question change n'est pas perdue pour autant :
      elle est devenue la règle de `SaisieDeSerie`, qui porte l'identifiant de
      la question avec le choix — et elle se vérifie en JVM.
    */
    var saisie by rememberSaveable(stateSaver = SAUVEGARDE_DE_LA_SAISIE) {
        mutableStateOf(SaisieDeSerie.VIDE)
    }

    val idEnCours = etat.serie?.session?.id
    LaunchedEffect(idEnCours) { if (idEnCours != null) onSerieOuverte(idEnCours) }

    LaunchedEffect(demarrage) {
        if (idDeLaSerie == null) {
            modele.ouvrir(demarrage.genre, demarrage.codeDeMatiere)
        } else {
            modele.reprendre(idDeLaSerie)
        }
    }

    if (slugARelire != null) {
        RelectureDuTexte(
            passerelle = passerelle,
            idDeLEnfant = idDeLEnfant,
            locale = locale,
            slug = slugARelire,
            onRetourAuxQuestions = onRetourAuxQuestions,
        )
        return
    }

    SerieEcran(
        etat = etat,
        saisie = saisie,
        onCocher = { saisie = it },
        onRepondre = modele::repondre,
        onContinuer = modele::continuer,
        onTerminer = modele::terminer,
        onRetourAccueil = { modele.quitter(onRetourAccueil) },
        onRelire = onRelire,
    )
}

/** Le choix coché, enregistré. La FORME est décrite dans `:core`, où elle se
 *  vérifie sans appareil — un champ oublié ici ne se verrait qu'après avoir
 *  tourné un téléphone. */
private val SAUVEGARDE_DE_LA_SAISIE: Saver<SaisieDeSerie, Any> = listSaver(
    save = { it.aEnregistrer() },
    restore = { SaisieDeSerie.depuisLEnregistrement(it.map(Any::toString)) },
)

/**
 * LE TEXTE D'UNE QUESTION, RELU PENDANT LA SÉRIE.
 *
 * SON PROPRE MODÈLE DE LECTURE, SOUS UNE CLÉ À PART (`relecture`). Sans clé,
 * `viewModel()` rendrait LE MÊME modèle que l'onglet « Cours » — même classe,
 * même magasin — et les deux lectures se marcheraient dessus : refermer le texte
 * relu relirait la bibliothèque de l'onglet, et la ressource ouverte dans
 * l'onglet s'afficherait au milieu d'une série.
 *
 * LE MÊME LECTEUR QUE L'ONGLET « COURS », et c'est une décision produit : un
 * enfant n'a pas à apprendre deux façons de lire. Seule la SORTIE change — elle
 * ramène aux questions, et le dit.
 *
 * LA VOIX SUIT L'ENFANT ICI (lot A8 branché par A9). Un enfant qui demande à
 * relire est précisément celui qui bute sur le texte : lui retirer la voix au
 * moment où il en a le plus besoin n'aurait eu d'autre raison qu'un découpage
 * en lots.
 *
 * ELLE EST CRÉÉE DANS CETTE FONCTION, et c'est la décision qui compte. Quand
 * l'enfant revient aux questions, `RelectureDuTexte` quitte la composition :
 * `rememberVoix` rend alors le moteur (`onDispose` → `liberer()`), ce qui
 * l'arrête. Un moteur de synthèse n'est donc lié que pendant qu'un texte est
 * ouvert, jamais pendant qu'une question est posée. La hisser d'un cran —
 * dans `SerieComplete`, qui reste composée derrière — ferait exactement le
 * défaut inverse : une voix qui continue de lire par-dessus la question.
 */
@Composable
private fun RelectureDuTexte(
    passerelle: PasserelleEnfant,
    idDeLEnfant: String,
    locale: OverlearnLocale,
    slug: String,
    onRetourAuxQuestions: () -> Unit,
) {
    val modele: LectureViewModel = viewModel(
        key = "relecture",
        factory = LectureViewModel.fabrique(passerelle, idDeLEnfant, locale),
    )
    val etat by modele.etat.collectAsStateWithLifecycle()

    val voix = rememberVoix(locale)
    val etatDeLaVoix by voix.etat.collectAsStateWithLifecycle()

    // `slug` et non `Unit` : relire un AUTRE texte dans la même série rouvre, et
    // relire le même après une rotation ne relance pas un second appel.
    LaunchedEffect(slug) { modele.relire(slug) }

    // Tourner la page fait taire la voix de la page précédente — même raison
    // que dans l'onglet « Cours » : sans cela, l'enfant voit une page et en
    // entend une autre, et le surlignage tombe sur des mots absents.
    LaunchedEffect(etat.ouverte?.entree?.id, etat.ouverte?.page) { voix.arreter() }

    if (etat.reglagesOuverts && etat.ouverte != null) {
        ReglagesDeLectureEcran(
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
        return
    }

    LecteurEcran(
        etat = etat,
        voix = etatDeLaVoix,
        onPagePrecedente = modele::pagePrecedente,
        onPageSuivante = modele::pageSuivante,
        onMot = { mot -> voix.lireUnMot(mot, etat.confort.vitesse) },
        onEcouter = {
            etat.ouverte?.courante?.let { page ->
                voix.lireLaPage(page.corps, motsDeLecture(page.corps), etat.confort.vitesse)
            }
        },
        onArreterLaVoix = voix::arreter,
        onReglages = modele::ouvrirLesReglages,
        // LA SÉRIE N'EST PAS TOUCHÉE : on referme le texte, c'est tout. Le
        // modèle de lecture, lui, est laissé tel quel — la page où l'enfant
        // s'est arrêté est déjà enregistrée par la base, et il n'y a pas de
        // bibliothèque à relire derrière.
        onFermer = onRetourAuxQuestions,
        retourAuxQuestions = true,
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
    onConfort: () -> Unit,
    onAide: () -> Unit,
    onSortir: () -> Unit,
    onReprendre: (String) -> Unit,
    onChangerDEnfant: (() -> Unit)?,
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
        onConfort = onConfort,
        onAide = onAide,
        onSortir = onSortir,
        onChangerDEnfant = onChangerDEnfant,
    )
}

/**
 * « MON CONFORT DE LECTURE » EN ENTIER (lot A10) : le modèle, la voix, l'écran.
 *
 * LE MODÈLE DE LECTURE EST RÉEMPLOYÉ, et sous SA PROPRE CLÉ. C'est lui qui sait
 * lire le confort et l'enregistrer (`set_reading_preferences`, ADR 0059) ; en
 * écrire un deuxième aurait donné deux chemins vers la même fonction SQL. La
 * clé le sépare de celui de l'onglet « Cours » : les deux ne sont jamais
 * composés ensemble, mais un modèle partagé aurait fait de l'écran de confort
 * un endroit où la bibliothèque reste chargée pour rien.
 *
 * `ouvrirLeConfort` ET NON `ouvrir` : cet écran n'affiche aucune ressource, et
 * lire `child_library` puis `resume_reading` pour grossir un texte serait deux
 * appels pour rien.
 *
 * LA VOIX VIT AVEC CET ÉCRAN. `rememberVoix` rend le moteur dans son
 * `onDispose` : revenir à l'accueil fait taire l'exemple, et aucun moteur de
 * synthèse n'est lié pendant qu'un enfant fait autre chose. C'est la règle
 * posée par le lot A8 et tenue par `scripts/check-android-voix.mjs` pour le
 * lecteur ; elle vaut ici pour la même raison.
 *
 * LES RÉGLAGES SUIVENT L'ENFANT, ET C'EST LA BASE QUI LE FAIT, non un objet
 * partagé entre les deux écrans : fermer cet écran et ouvrir un texte fait
 * relire le confort par `LectureViewModel.ouvrir`, donc par la base. C'est ce
 * qui fait qu'un enfant retrouve son confort sur le site, sur la tablette et
 * sur le téléphone de sa sœur — ce que `child.settings.intro` lui promet.
 */
@Composable
private fun ConfortDeLEnfant(
    passerelle: PasserelleEnfant,
    idDeLEnfant: String,
    locale: OverlearnLocale,
    theme: ModeDeTheme,
    onTheme: (ModeDeTheme) -> Unit,
    onFermer: () -> Unit,
) {
    val modele: LectureViewModel = viewModel(
        key = "confort",
        factory = LectureViewModel.fabrique(passerelle, idDeLEnfant, locale),
    )
    val etat by modele.etat.collectAsStateWithLifecycle()
    val voix = rememberVoix(locale)
    val etatDeLaVoix by voix.etat.collectAsStateWithLifecycle()

    LaunchedEffect(Unit) { modele.ouvrirLeConfort() }

    /*
      CHANGER LA VITESSE FAIT TAIRE L'EXEMPLE EN COURS.

      Le moteur garde la vitesse de l'énoncé qu'il a commencé : sans cela, un
      enfant qui règle la vitesse pendant que l'exemple parle n'entendrait
      aucune différence, et conclurait que le réglage ne marche pas. On arrête,
      et « Écouter » redit la phrase à la nouvelle vitesse. Les autres crans ne
      coupent rien : ils ne changent pas ce qui s'entend.
    */
    LaunchedEffect(etat.confort.vitesse) { voix.arreter() }

    // La phrase d'exemple est lue UNE fois ici : c'est elle qu'on affiche et
    // c'est elle qu'on écoute, et les deux doivent être la même.
    val exemple = texte("child.settings.sample")

    ReglagesEnfantEcran(
        confort = etat.confort,
        theme = theme,
        voix = etatDeLaVoix,
        cleDErreur = etat.cleDErreur,
        onTheme = onTheme,
        onCran = modele::regler,
        onPolice = modele::choisirLaPolice,
        onTaille = modele::choisirLaTaille,
        onMot = { mot -> voix.lireUnMot(mot, etat.confort.vitesse) },
        onEcouter = {
            voix.lireLaPage(exemple, motsDeLecture(exemple), etat.confort.vitesse)
        },
        onArreterLaVoix = voix::arreter,
        onFermer = onFermer,
    )
}
