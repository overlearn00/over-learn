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
            Surface(
                modifier = Modifier
                    .fillMaxSize()
                    .windowInsetsPadding(WindowInsets.safeDrawing),
                color = MaterialTheme.colorScheme.background,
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
                    is EtatApplication.Connecte -> EspaceParentComplet(
                        conteneur = conteneur,
                        adresse = courant.adresse,
                        theme = theme,
                        onTheme = modele::choisirLeTheme,
                        onSeDeconnecter = modele::seDeconnecter,
                    )
                }
            }
        }
    }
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
