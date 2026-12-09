package fr.overlearn.app

import android.app.Application

/**
 * L'APPLICATION — le seul endroit où vivent les objets de longue vie.
 *
 * Le processus peut être tué et recréé à tout moment par le système ; cette
 * classe est alors reconstruite, et le conteneur avec elle. C'est pourquoi rien
 * d'important ne vit en mémoire ici : la session est dans le coffre, les
 * réglages dans le `DataStore`, les textes dans le cache de fichiers.
 */
public class OverlearnApplication : Application() {

    public lateinit var conteneur: AppContainer
        private set

    override fun onCreate() {
        super.onCreate()
        conteneur = AppContainer(this)
    }
}
