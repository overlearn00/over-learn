package fr.overlearn.app.navigation

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import androidx.lifecycle.viewmodel.compose.viewModel
import fr.overlearn.app.AppContainer
import fr.overlearn.app.AppViewModel
import fr.overlearn.app.EtatApplication
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.i18n.texte
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.ui.enfant.ModeEnfantComplet
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.app.ui.parent.EspaceParentComplet
import fr.overlearn.app.ui.connexion.ConnexionEcran
import fr.overlearn.app.ui.connexion.ConnexionViewModel
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LA RACINE — et la machine qui décide QUEL écran, d'après l'état de session.
 *
 * Ce n'est pas un `NavHost` : en A1 il n'y a pas de pile à empiler, et la
 * décision « connecté / déconnecté » ne doit JAMAIS être un écran que l'on
 * empile. Si l'écran de connexion était une destination poussée sur une pile,
 * le bouton « retour » du système ramènerait un parent déconnecté dans
 * l'espace parent (ADR 0072). La pile est arrivée en A2 : elle est à l'intérieur de
 * l'espace parent, DERRIÈRE le verrou, et jamais au-dessus de cette
 * décision-ci ni au-dessus du verrou lui-même.
 *
 * `collectAsStateWithLifecycle` et non `collectAsState` : un flux collecté sans
 * conscience du cycle de vie continue de tourner quand l'application passe en
 * arrière-plan. Sur Android, l'application y passe dix fois par heure.
 */
public object EtiquettesRacine {
    public const val CHARGEMENT: String = "racine.chargement"
    public const val NON_CONFIGURE: String = "racine.nonConfigure"
}

@Composable
public fun RacineOverLearn(conteneur: AppContainer) {
    val modele: AppViewModel = viewModel(factory = AppViewModel.fabrique(conteneur))
    val etat by modele.etat.collectAsStateWithLifecycle()
    val theme by modele.theme.collectAsStateWithLifecycle()
    val textes by modele.textes.collectAsStateWithLifecycle()
    val enfantQuiJoue by modele.enfantQuiJoue.collectAsStateWithLifecycle()

    ThemeOverLearn(mode = theme) {
        CompositionLocalProvider(LocalTextes provides textes) {
            // LES ENCOCHES ET LES BARRES, ÉCARTÉES UNE SEULE FOIS, ICI.
            //
            // `enableEdgeToEdge()` (MainActivity) dessine sous la barre d'état
            // et sous la barre de navigation : c'est imposé à partir
            // d'Android 15, et ce n'est pas optionnel. Sans cette marge, le
            // titre de l'écran passe DERRIÈRE l'heure et les icônes du haut —
            // vu sur la première capture de recette d'A1, et parfaitement
            // illisible.
            //
            // `safeDrawing` et non `systemBars` : il couvre aussi l'encoche,
            // les coins arrondis et le CLAVIER. Posée au niveau de la racine,
            // la marge vaut pour tous les écrans — un écran qui l'oublierait
            // ne peut pas exister.
            // LE FOND DE L'APPLICATION VA JUSQU'AUX BORDS ; LE CONTENU, NON.
            //
            // La `Surface` portait la marge : tout ce qui se trouve SOUS la
            // barre d'état n'était donc peint par personne, et montrait le fond
            // de fenêtre du manifeste — clair, même en thème sombre. D'où la
            // bande blanche relevée en recette A5. La couleur remplit
            // maintenant toute la fenêtre, et c'est le CONTENU qui s'écarte.
            Surface(
                modifier = Modifier.fillMaxSize(),
                color = MaterialTheme.colorScheme.background,
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxSize()
                        .windowInsetsPadding(WindowInsets.safeDrawing),
                ) {
                when (val courant = etat) {
                    EtatApplication.Chargement -> Attente()
                    EtatApplication.NonConfigure -> NonConfigure()
                    EtatApplication.Deconnecte -> {
                        val connexion: ConnexionViewModel = viewModel(
                            factory = ConnexionViewModel.fabrique(conteneur.authentification),
                        )
                        val etatDuFormulaire by connexion.etat.collectAsStateWithLifecycle()
                        ConnexionEcran(
                            etat = etatDuFormulaire,
                            onAdresse = connexion::saisirLAdresse,
                            onMotDePasse = connexion::saisirLeMotDePasse,
                            onEnvoyer = connexion::envoyer,
                        )
                    }
                    // A2 : un parent connecté entre dans l'espace parent, qui
                    // porte sa propre machine (consentement → code → premier
                    // enfant → « Qui joue ? » → verrou → espace adulte).
                    // L'écran d'accueil d'A1 a disparu : son contenu — adresse,
                    // thème, déconnexion — vit maintenant dans les réglages,
                    // qui sont son vrai endroit.
                    is EtatApplication.Connecte -> SurfaceFamille(
                        conteneur = conteneur,
                        adresse = courant.adresse,
                        theme = theme,
                        langue = textes.locale.code,
                        idEnfantQuiJoue = enfantQuiJoue,
                        onEnfantQuiJoue = modele::choisirLEnfantQuiJoue,
                        onTheme = modele::choisirLeTheme,
                        onSeDeconnecter = modele::seDeconnecter,
                    )
                }
              }
            }
        }
    }
}

/**
 * DEUX SURFACES, ET LE PASSAGE DE L'UNE À L'AUTRE N'EST PAS UNE NAVIGATION.
 *
 * La famille, c'est l'espace parent (avec « Qui joue ? », son verrou et sa
 * pile), ou le mode enfant. Entrer en mode enfant REMPLACE la surface : rien
 * n'est empilé, donc le bouton retour du système n'a rien où revenir — c'est la
 * règle 1 de l'ADR 0072, et c'est elle qui tient toutes les autres.
 *
 * SORTIR DU MODE ENFANT RAMÈNE À « QUI JOUE ? », jamais à l'espace parent.
 * L'enfant qui a vu le code se taper arriverait sinon sur les réglages du
 * compte et sur sa suppression. L'espace parent reste derrière son propre
 * verrou, qui se redemande.
 *
 * L'enfant choisi est gardé par son IDENTIFIANT, et le profil est relu dans la
 * liste du modèle parent : un profil supprimé depuis un autre appareil ramène
 * à « Qui joue ? » au lieu d'ouvrir un accueil au nom de quelqu'un qui n'existe
 * plus.
 */
@Composable
private fun SurfaceFamille(
    conteneur: AppContainer,
    adresse: String,
    theme: ModeDeTheme,
    langue: String,
    idEnfantQuiJoue: String?,
    onEnfantQuiJoue: (String?) -> Unit,
    onTheme: (ModeDeTheme) -> Unit,
    onSeDeconnecter: () -> Unit,
) {
    // LE PROFIL DÉJÀ CONNU, pour ne pas relire ce qu'on vient de lire.
    //
    // À l'entrée, « Qui joue ? » nous tend le profil complet : on le garde le
    // temps de la composition et on n'appelle pas le serveur. Après une mort du
    // processus il n'y en a plus, et c'est seulement là qu'on le relit.
    var profilConnu by remember { mutableStateOf<ProfilEnfant?>(null) }

    if (idEnfantQuiJoue == null) {
        EspaceParentComplet(
            conteneur = conteneur,
            adresse = adresse,
            theme = theme,
            onTheme = onTheme,
            onSeDeconnecter = onSeDeconnecter,
            onEnfantChoisi = { enfant ->
                profilConnu = enfant
                onEnfantQuiJoue(enfant.id)
            },
        )
        return
    }

    val connu = profilConnu?.takeIf { it.id == idEnfantQuiJoue }
    if (connu != null) {
        ModeEnfantComplet(
            conteneur = conteneur,
            enfant = connu,
            langue = langue,
            // LE THÈME DESCEND EN MODE ENFANT (lot A10) : l'enfant le règle
            // depuis son écran de confort. Il reste le réglage de CET appareil
            // (ADR 0044), donc le même objet que celui du parent — l'écran
            // change, pas le réglage.
            theme = theme,
            onTheme = onTheme,
            onSortie = { profilConnu = null; onEnfantQuiJoue(null) },
        )
        return
    }

    // RELECTURE APRÈS UNE MORT DU PROCESSUS.
    //
    // On redemande au serveur QUI est cet enfant : son prénom et son niveau ne
    // sont pas enregistrés sur l'appareil, et un profil supprimé depuis un
    // autre téléphone ne doit pas rouvrir un accueil à son nom.
    //
    // Si la lecture échoue — hors ligne, par exemple —, on retombe sur
    // « Qui joue ? », jamais sur l'espace parent : c'est l'écran neutre, celui
    // qui ne montre ni réglages ni suppression de compte.
    val passerelle = conteneur.passerelleParent
    LaunchedEffect(idEnfantQuiJoue, passerelle) {
        val retrouve = try {
            passerelle?.enfants()?.firstOrNull { it.id == idEnfantQuiJoue }
        } catch (refus: RefusDuServeur) {
            null
        }
        if (retrouve == null) onEnfantQuiJoue(null) else profilConnu = retrouve
    }
    Attente()
}

@Composable
private fun Attente() {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .testTag(EtiquettesRacine.CHARGEMENT),
        contentAlignment = Alignment.Center,
    ) {
        CircularProgressIndicator()
    }
}

/**
 * L'ÉCRAN « PAS CONFIGURÉ ».
 *
 * Il arrive quand `local.properties` n'a pas d'URL ni de clé publiable. Son
 * texte vient quand même de `ui_strings` — par le repli embarqué, qui est dans
 * l'APK et n'a besoin d'aucun réseau. C'est précisément le cas pour lequel le
 * repli existe.
 */
@Composable
private fun NonConfigure() {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(OverLearnSpace.panelPadding)
            .testTag(EtiquettesRacine.NON_CONFIGURE),
        verticalArrangement = Arrangement.Center,
    ) {
        Text(
            text = texte("app.name"),
            style = MaterialTheme.typography.displayMedium,
        )
        Text(
            text = texte("error.generic"),
            style = MaterialTheme.typography.bodyLarge,
            modifier = Modifier.padding(top = OverLearnSpace.stackXs),
        )
    }
}
