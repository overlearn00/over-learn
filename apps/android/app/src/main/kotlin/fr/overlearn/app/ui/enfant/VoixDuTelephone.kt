package fr.overlearn.app.ui.enfant

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.platform.LocalContext
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.compose.LocalLifecycleOwner
import fr.overlearn.core.enfant.CeQueLaVoixLit
import fr.overlearn.core.enfant.EtatDeLaVoix
import fr.overlearn.core.enfant.MotDeLecture
import fr.overlearn.core.enfant.arret
import fr.overlearn.core.enfant.demarrage
import fr.overlearn.core.enfant.fin
import fr.overlearn.core.enfant.progression
import fr.overlearn.core.enfant.rangPrononce
import fr.overlearn.core.enfant.vitesseDuMoteur
import fr.overlearn.core.i18n.OverlearnLocale
import java.util.Locale
import java.util.concurrent.atomic.AtomicLong
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update

/**
 * CE QUI PARLE — et rien de plus.
 *
 * Tout ce qui RAISONNE est dans `:core` (`VoixDeLecture.kt`) et s'y prouve en
 * JVM : la vitesse à demander, le mot à surligner, l'état du bouton, le repli
 * sans moteur. Ce fichier-ci confie un énoncé à `TextToSpeech` et retransmet
 * ses annonces à ces fonctions. C'est la part qui demande un appareil, et c'est
 * pour cela qu'elle est aussi mince.
 *
 * LA VOIX EST CELLE DU TÉLÉPHONE, HORS LIGNE. `TextToSpeech` parle avec un
 * moteur installé sur l'appareil : aucun fichier audio n'est produit, et le
 * texte qu'un enfant écoute ne part chez personne. Une synthèse distante serait
 * un traceur, et le projet n'en a aucun. C'est la décision du web
 * (`SpeechSynthesis`) et d'iOS (`AVSpeechSynthesizer`), reprise ici.
 *
 * CONTREPARTIE ASSUMÉE, la même que sur iOS : la qualité dépend de l'appareil,
 * et le moteur français peut être absent. D'où `disponible`, et un écran qui
 * DIT que la voix manque au lieu d'offrir un bouton mort.
 */
public class VoixDuTelephone(
    contexte: Context,
    private val locale: OverlearnLocale,
) {
    private val _etat = MutableStateFlow(EtatDeLaVoix())
    public val etat: StateFlow<EtatDeLaVoix> = _etat.asStateFlow()

    /**
     * LES MOTS DE L'ÉNONCÉ EN COURS, pour traduire une position en rang.
     *
     * `@Volatile` parce que les annonces du moteur arrivent sur un fil de
     * liaison, pas sur celui de l'interface : sans cela, le fil qui lit
     * pourrait voir la liste de la page précédente.
     */
    @Volatile
    private var motsEnCours: List<MotDeLecture> = emptyList()

    /** Un numéro par énoncé. C'est lui qui distingue deux lectures enchaînées. */
    private val compteur = AtomicLong(0)

    private val gestionnaireAudio =
        contexte.getSystemService(Context.AUDIO_SERVICE) as? AudioManager

    /**
     * LES ATTRIBUTS AUDIO : de l'ACCESSIBILITÉ, pas du média.
     *
     * `USAGE_ASSISTANCE_ACCESSIBILITY` est ce que la lecture d'un texte à un
     * enfant dys est réellement. Le système en tient compte : la voix suit le
     * volume de l'accessibilité plutôt que celui de la musique, et elle n'est
     * pas coupée comme le serait un lecteur de média.
     */
    private val attributs = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_ACCESSIBILITY)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    /**
     * LE FOCUS AUDIO : LA MUSIQUE BAISSE, ELLE NE S'ARRÊTE PAS.
     *
     * Décision, puisque le brief demande qu'elle soit écrite. Un enfant qui
     * écoute de la musique en lisant ne doit pas voir sa musique coupée parce
     * qu'il a touché un mot — il la relancerait, et la lecture à voix haute
     * deviendrait une gêne qu'on évite. `GAIN_TRANSIENT_MAY_DUCK` demande au
     * système d'atténuer les autres sources le temps de l'énoncé, puis de les
     * remonter. L'écart est court, le geste est réversible, et rien n'est
     * perdu.
     *
     * LE REFUS EST ACCEPTÉ : un appel en cours refuse le focus, et la voix se
     * tait alors au lieu de parler par-dessus. L'écran, lui, n'affiche pas
     * d'erreur — ce serait annoncer une panne là où le téléphone fait son
     * travail.
     */
    private val demandeDeFocus = AudioFocusRequest
        .Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
        .setAudioAttributes(attributs)
        .build()

    private var focusTenu = false

    private val moteur: TextToSpeech = TextToSpeech(contexte.applicationContext) { statut ->
        _etat.update { it.copy(disponible = statut == TextToSpeech.SUCCESS && langueInstallee()) }
    }

    init {
        moteur.setAudioAttributes(attributs)
        moteur.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            /**
             * LA PROGRESSION VIENT DU MOTEUR. `onRangeStart` annonce la
             * position, en UTF-16, du fragment attaqué — la même unité que
             * `MotDeLecture.debut`. Un surlignage mené par une minuterie se
             * décale au bout de trois phrases ; celui-ci ne peut pas.
             */
            override fun onRangeStart(
                utteranceId: String?,
                start: Int,
                end: Int,
                frame: Int,
            ) {
                val identifiant = utteranceId ?: return
                _etat.update { it.progression(identifiant, rangPrononce(motsEnCours, start)) }
            }

            override fun onDone(utteranceId: String?) = terminer(utteranceId)

            override fun onStop(utteranceId: String?, interrupted: Boolean) =
                terminer(utteranceId)

            @Deprecated("Remplacée par onError(String, Int), appelée par les moteurs anciens")
            override fun onError(utteranceId: String?) = terminer(utteranceId)

            override fun onError(utteranceId: String?, errorCode: Int) = terminer(utteranceId)

            override fun onStart(utteranceId: String?) = Unit
        })
    }

    /**
     * LA LANGUE D'AFFICHAGE, PAS CELLE DU TÉLÉPHONE.
     *
     * Même raisonnement que sur iOS : un enfant qui lit un texte français sur
     * un appareil réglé en anglais doit l'entendre en français, sinon la
     * prononciation est méconnaissable et la fonction ne sert à rien.
     *
     * `setLanguage` rend `LANG_MISSING_DATA` ou `LANG_NOT_SUPPORTED` quand
     * aucune voix n'est installée pour cette langue : c'est le cas que
     * `speech.unavailable` nomme, et il est au moins aussi probable que
     * l'autre sur l'appareil d'un enfant.
     */
    private fun langueInstallee(): Boolean {
        val verdict = moteur.setLanguage(Locale.forLanguageTag(locale.code))
        return verdict != TextToSpeech.LANG_MISSING_DATA &&
            verdict != TextToSpeech.LANG_NOT_SUPPORTED
    }

    /** Lire la page entière, en suivant les mots. */
    public fun lireLaPage(corps: String, mots: List<MotDeLecture>, vitesse: Double) {
        if (corps.isBlank()) return
        motsEnCours = mots
        parler(corps, vitesse, CeQueLaVoixLit.LaPage)
    }

    /** Lire UN mot : l'enfant l'a touché et veut l'entendre. */
    public fun lireUnMot(mot: MotDeLecture, vitesse: Double) {
        if (!mot.estUnMot) return
        // Aucun suivi de progression sur un mot seul : il est surligné dès le
        // départ par `demarrage`, et il n'y a rien à suivre.
        motsEnCours = emptyList()
        parler(mot.texte, vitesse, CeQueLaVoixLit.UnMot(mot.rang))
    }

    private fun parler(texte: String, vitesse: Double, quoi: CeQueLaVoixLit) {
        if (!_etat.value.disponible) return
        if (!prendreLeFocus()) return
        val identifiant = compteur.incrementAndGet().toString()
        moteur.setSpeechRate(vitesseDuMoteur(vitesse))
        // L'ÉTAT EST POSÉ AVANT L'APPEL AU MOTEUR : `QUEUE_FLUSH` coupe
        // l'énoncé précédent, et sa fin peut arriver pendant cet appel. Elle
        // porte l'ancien identifiant, donc elle n'éteint rien (défaut D2 d'iOS,
        // tenu par `EtatDeLaVoix.fin`).
        _etat.update { it.demarrage(identifiant, quoi) }
        val lance = moteur.speak(texte, TextToSpeech.QUEUE_FLUSH, null, identifiant)
        if (lance != TextToSpeech.SUCCESS) terminer(identifiant)
    }

    /** Tout se tait : le geste de l'enfant, ou le départ de l'écran. */
    public fun arreter() {
        moteur.stop()
        motsEnCours = emptyList()
        _etat.update { it.arret() }
        rendreLeFocus()
    }

    private fun terminer(identifiant: String?) {
        val numero = identifiant ?: return
        _etat.update { it.fin(numero) }
        // Le focus n'est rendu que si plus rien ne parle : un énoncé périmé qui
        // se termine pendant que le suivant parle ne doit pas remonter la
        // musique au milieu d'une phrase.
        if (_etat.value.lu == null) rendreLeFocus()
    }

    private fun prendreLeFocus(): Boolean {
        val gestionnaire = gestionnaireAudio ?: return true
        if (focusTenu) return true
        val verdict = gestionnaire.requestAudioFocus(demandeDeFocus)
        focusTenu = verdict == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        return focusTenu
    }

    private fun rendreLeFocus() {
        if (!focusTenu) return
        gestionnaireAudio?.abandonAudioFocusRequest(demandeDeFocus)
        focusTenu = false
    }

    /**
     * RENDRE LE MOTEUR. Un `TextToSpeech` non libéré garde un service lié : il
     * survit à l'écran, continue de parler, et le système finit par le
     * signaler. C'est le défaut que seule une vraie session révèle, et il est
     * fermé ici plutôt que découvert sur un appareil.
     */
    public fun liberer() {
        arreter()
        moteur.shutdown()
    }
}

/**
 * LA VOIX, ACCROCHÉE AU CYCLE DE VIE DE L'ÉCRAN.
 *
 * DEUX ARRÊTS, PARCE QU'ILS NE COUVRENT PAS LE MÊME CAS :
 *
 *   - `ON_STOP` : l'écran passe en arrière-plan — verrouillage, appel entrant,
 *     bascule d'application. Une voix qui continue dans la poche est un défaut,
 *     pas un détail ; elle s'arrête, et l'enfant la relance en revenant.
 *   - `onDispose` : l'écran est quitté pour de bon, ou l'activité se recrée
 *     (rotation, thème sombre). Le moteur est rendu, sinon le service lié
 *     survit à l'écran qui l'a ouvert.
 *
 * LA VOIX EST ATTACHÉE À L'ONGLET « COURS », ET PAS AU MODE ENFANT ENTIER :
 * elle naît quand l'onglet s'ouvre et meurt quand il se ferme, donc il
 * n'existe jamais de moteur lié pendant qu'un enfant fait une série. Elle ne
 * descend pas d'un cran — jusqu'au lecteur seul — parce que l'écran de confort
 * doit savoir, lui aussi, s'il y a une voix : sans cela il afficherait un
 * réglage de vitesse sur un appareil muet, ce que ce lot est venu éviter.
 */
@Composable
public fun rememberVoix(locale: OverlearnLocale): VoixDuTelephone {
    val contexte = LocalContext.current
    val proprietaire = LocalLifecycleOwner.current
    val voix = remember(locale) { VoixDuTelephone(contexte, locale) }

    DisposableEffect(voix, proprietaire) {
        val observateur = LifecycleEventObserver { _, evenement ->
            if (evenement == Lifecycle.Event.ON_STOP) voix.arreter()
        }
        proprietaire.lifecycle.addObserver(observateur)
        onDispose {
            proprietaire.lifecycle.removeObserver(observateur)
            voix.liberer()
        }
    }
    return voix
}
