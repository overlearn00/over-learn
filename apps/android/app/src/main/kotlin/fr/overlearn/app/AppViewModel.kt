package fr.overlearn.app

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.core.api.ErrorKeys
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import fr.overlearn.core.i18n.mergeStrings
import io.github.jan.supabase.auth.status.SessionStatus
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch

/**
 * L'ÉTAT DE L'APPLICATION — ce que l'écran racine a besoin de savoir.
 *
 * `Chargement` existe pour une raison précise : entre le démarrage et la
 * relecture du coffre, on ne SAIT PAS si le parent est connecté. Afficher
 * l'écran de connexion pendant ce temps le ferait clignoter chez quelqu'un qui
 * était déjà connecté (ADR 0069, divergence 4).
 */
public sealed interface EtatApplication {
    public data object Chargement : EtatApplication
    public data object NonConfigure : EtatApplication
    public data object Deconnecte : EtatApplication

    /**
     * [visite] change à chaque connexion. Les modèles d'écran vivent aussi
     * longtemps que l'activité : sans ce numéro dans leur clé, le compte suivant
     * retrouvait l'état du précédent, verrou parental et administration compris.
     */
    public data class Connecte(val adresse: String, val visite: Int = 0) : EtatApplication
}

/**
 * LE `ViewModel` DE L'APPLICATION : session, thème, textes.
 *
 * Il survit à la rotation et au changement de thème, qui détruisent l'activité
 * (ADR 0070). Il ne porte AUCUN jeton : ni dans son état, ni dans un
 * `SavedStateHandle` — le système écrit ce dernier sur le disque en clair.
 * L'adresse électronique du parent connecté, elle, est affichée à l'écran : ce
 * n'est pas un secret, c'est le nom du compte.
 */
public class AppViewModel(private val conteneur: AppContainer) : ViewModel() {

    private val _etat = MutableStateFlow<EtatApplication>(EtatApplication.Chargement)
    public val etat: StateFlow<EtatApplication> = _etat.asStateFlow()

    private val _theme = MutableStateFlow(ModeDeTheme.AUTOMATIQUE)
    public val theme: StateFlow<ModeDeTheme> = _theme.asStateFlow()

    private val _textes = MutableStateFlow(
        Translator(strings = emptyMap(), locale = OverlearnLocale.DEFAULT),
    )
    public val textes: StateFlow<Translator> = _textes.asStateFlow()

    /** La clé du dernier refus de chargement des textes, jamais son message. */
    private val _problemeDeTextes = MutableStateFlow<String?>(null)
    public val problemeDeTextes: StateFlow<String?> = _problemeDeTextes.asStateFlow()

    private val _enfantQuiJoue = MutableStateFlow<String?>(null)
    private var visites = 0

    init {
        viewModelScope.launch { suivreLeTheme() }
        viewModelScope.launch { chargerLesTextes() }
        viewModelScope.launch { suivreLaSession() }
    }

    private suspend fun suivreLeTheme() {
        conteneur.reglages.theme.collect { _theme.value = it }
    }

    public fun choisirLeTheme(mode: ModeDeTheme) {
        viewModelScope.launch { conteneur.reglages.choisirLeTheme(mode) }
    }

    /**
     * REPLI, PUIS CACHE, PUIS BASE — et un échec n'efface jamais ce qu'on a.
     *
     * Le repli embarqué est posé AVANT toute attente réseau : le premier dessin
     * a donc déjà ses phrases. Un réseau coupé ne doit pas vider l'écran.
     */
    private suspend fun chargerLesTextes() {
        val langue = OverlearnLocale.DEFAULT
        val repli = conteneur.replisEmbarques.lire()
        val cache = conteneur.cacheDeTextes.lire(langue)
        _textes.value = Translator(
            strings = cache ?: emptyMap(),
            locale = langue,
            bundledFallback = repli,
        )

        val passerelle = conteneur.passerelleDeTextes ?: return
        try {
            val depuisLaBase = passerelle.charger(langue)
            conteneur.cacheDeTextes.ecrire(depuisLaBase, langue)
            _textes.value = Translator(
                strings = mergeStrings(depuisLaBase, depuisLaBase),
                locale = langue,
                bundledFallback = repli,
            )
            _problemeDeTextes.value = null
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (echec: Exception) {
            // On garde les textes qu'on avait. L'écran peut dire qu'il y a eu
            // un souci ; il ne doit pas devenir muet.
            _problemeDeTextes.value = ErrorKeys.GENERIC
        }
    }

    private suspend fun suivreLaSession() {
        val authentification = conteneur.authentification
        if (authentification == null) {
            _etat.value = EtatApplication.NonConfigure
            return
        }
        // LE VERROU ENFANT D'ABORD. Il est lu sur le disque, la session aussi, et
        // rien ne disait lequel arriverait le premier : annoncer « connecté »
        // avant lui ouvrait un instant la surface adulte, donc l'administration
        // d'un compte d'équipe, à l'enfant qui tenait l'appareil.
        _enfantQuiJoue.value = conteneur.reglages.enfantQuiJoue.first()
        viewModelScope.launch {
            conteneur.reglages.enfantQuiJoue.collect { _enfantQuiJoue.value = it }
        }
        authentification.attendreInitialisation()
        authentification.statut.collect { statut ->
            _etat.value = when (statut) {
                is SessionStatus.Authenticated -> {
                    // Un jeton rafraîchi, ou une session passée en `aal2`, n'est
                    // pas une nouvelle connexion.
                    if (_etat.value !is EtatApplication.Connecte) visites += 1
                    EtatApplication.Connecte(statut.session.user?.email.orEmpty(), visites)
                }
                is SessionStatus.Initializing -> EtatApplication.Chargement
                else -> EtatApplication.Deconnecte
            }
        }
    }

    /**
     * QUI JOUE, lu sur l'appareil et non gardé dans la composition : le mode
     * enfant doit survivre à une mise en arrière-plan et à la mort du
     * processus, sinon le système fait sortir l'enfant du mode enfant à la
     * place du code parental.
     */
    public val enfantQuiJoue: StateFlow<String?> = _enfantQuiJoue.asStateFlow()

    public fun choisirLEnfantQuiJoue(id: String?) {
        viewModelScope.launch { conteneur.reglages.retenirLEnfantQuiJoue(id) }
    }

    public fun seDeconnecter() {
        viewModelScope.launch {
            // Se déconnecter ferme aussi le mode enfant : la session suivante
            // ne doit pas rouvrir sur l'enfant d'un compte qu'on vient de
            // quitter.
            conteneur.reglages.retenirLEnfantQuiJoue(null)
            conteneur.authentification?.deconnecter()
        }
    }

    public companion object {
        public fun fabrique(conteneur: AppContainer): ViewModelProvider.Factory =
            object : ViewModelProvider.Factory {
                @Suppress("UNCHECKED_CAST")
                override fun <T : ViewModel> create(modelClass: Class<T>): T =
                    AppViewModel(conteneur) as T
            }
    }
}
