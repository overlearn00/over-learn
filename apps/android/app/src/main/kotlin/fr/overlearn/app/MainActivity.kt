package fr.overlearn.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.layout.Box
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.testTagsAsResourceId
import fr.overlearn.app.navigation.RacineOverLearn

/**
 * L'UNIQUE ACTIVITÉ (ADR 0070).
 *
 * `enableEdgeToEdge()` : à partir d'Android 15, le plein écran est imposé, et
 * une application qui ne le déclare pas se fait dessiner sous la barre d'état.
 * Le déclarer ici plutôt que de le découvrir sur l'appareil d'un parent.
 *
 * Aucune donnée n'est confiée à `onSaveInstanceState` : ce que le système
 * écrirait là finit sur le disque, en clair (ADR 0070, ADR 0071). Tout ce qui
 * doit survivre survit par le `ViewModel`, le coffre ou le `DataStore`.
 */
public class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        val conteneur = (application as OverlearnApplication).conteneur
        setContent {
            if (BuildConfig.DEBUG) {
                // LES ÉTIQUETTES DE TEST, VISIBLES POUR UiAutomator — en debug
                // SEULEMENT.
                //
                // Une étiquette Compose (`Modifier.testTag`) vit dans l'arbre
                // sémantique et n'apparaît PAS dans la hiérarchie de vues que
                // lit `adb shell uiautomator dump`. Sans cette ligne, un script
                // de recette devrait taper à des coordonnées devinées sur une
                // capture — ce qui se casse au premier changement de mise en
                // page, et se casse en silence.
                //
                // Avec elle, `scripts/recette-android.sh` trouve le champ et le
                // bouton PAR LEUR NOM, et le script ne mentionne aucune
                // coordonnée. En `release`, rien de tout cela n'est exposé.
                Box(Modifier.semantics { testTagsAsResourceId = true }) {
                    RacineOverLearn(conteneur)
                }
            } else {
                RacineOverLearn(conteneur)
            }
        }
    }
}
