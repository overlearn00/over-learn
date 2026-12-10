package fr.overlearn.app.ui.enfant

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.core.enfant.BadgeDeLEnfant
import fr.overlearn.core.enfant.CategorieDAvatar
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.enfant.MessageDAvatar
import fr.overlearn.core.enfant.PieceDAvatar
import fr.overlearn.core.enfant.QuestionARevoir
import fr.overlearn.core.i18n.OverlearnLocale
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/**
 * L'ÉTAT DE LA PROGRESSION, DES BADGES ET DE L'AVATAR.
 *
 * `chiffresLus` existe pour la même raison que `bibliothequeLue` dans la
 * lecture : tant que `child_metrics` n'a pas répondu, l'écran ATTEND au lieu
 * d'annoncer « tu n'as encore rien fait ». Montrer « 0 question » pendant un
 * chargement serait un mensonge, et à un enfant.
 */
public data class EtatDesRecompenses(
    val chiffres: ChiffresDeLEnfant? = null,
    val serie: Int = 0,
    val badges: List<BadgeDeLEnfant> = emptyList(),
    /**
     * LA LECTURE DES BADGES A RÉPONDU — et c'est la même raison que `chiffres`.
     *
     * `badges` part à vide, et une liste vide ne dit PAS si la base ne publie
     * aucun badge ou si `student_badges` n'a pas encore répondu. La galerie
     * annonçait donc « Aucun badge pour l'instant. Le premier arrive vite. »
     * pendant le chargement, à un enfant qui en avait peut-être cinq (lot A11).
     *
     * Le drapeau ne passe à vrai que sur une réponse REÇUE : une lecture
     * refusée laisse l'écran en attente et son refus s'affiche, au lieu de se
     * faire passer pour un vide.
     */
    val badgesLus: Boolean = false,
    val aRevoir: List<QuestionARevoir> = emptyList(),
    val formes: Map<String, String> = emptyMap(),
    val choixPorte: ChoixDAvatar = ChoixDAvatar(),
    val pieces: List<PieceDAvatar> = emptyList(),
    val message: MessageDAvatar = MessageDAvatar.DEFAUT,
    val cleDErreur: String? = null,
    val cleDeSucces: String? = null,
    val enCoursDEcriture: Boolean = false,
) {
    /** Les badges gagnés, dans l'ordre déjà rangé par `:core`. */
    val badgesGagnes: List<BadgeDeLEnfant> get() = badges.filter { it.gagne }

    /** Le profil a disparu depuis que cet appareil l'a choisi. */
    val enfantIntrouvable: Boolean get() = cleDErreur == "error.OL010"
}

/**
 * LA PROGRESSION, LES BADGES ET L'AVATAR — six lectures, une écriture, aucune
 * décision.
 *
 * CE QUE CE MODÈLE NE FAIT PAS : il ne compte aucune question, ne calcule
 * aucune série, ne décerne aucun badge et ne vérifie aucun déblocage. Les
 * chiffres viennent de `child_metrics`, les jours de `child_streak` (fuseau de
 * la famille, heure applicative), la liste « à revoir » de `child_to_review`,
 * les badges de `student_badges`, et `set_child_avatar` refuse une pièce non
 * gagnée.
 *
 * LES MORCEAUX SONT INDÉPENDANTS, à la différence de la série d'entraînement :
 * un échec laisse SON morceau vide et n'emporte pas les autres. Sans la série,
 * l'accueil tient encore ; sans la bulle, il tient aussi — son repli est le
 * message neutre, et une bulle vide n'apparaît jamais.
 */
public class RecompensesViewModel(
    private val passerelle: PasserelleEnfant,
    private val idDeLEnfant: String,
    private val locale: OverlearnLocale,
) : ViewModel() {

    private val _etat = MutableStateFlow(EtatDesRecompenses())
    public val etat: StateFlow<EtatDesRecompenses> = _etat.asStateFlow()

    /**
     * CE QUE L'ACCUEIL DEMANDE : l'avatar, sa bulle, la série, les badges.
     *
     * Quatre lectures qui partent ENSEMBLE — aucune ne dépend d'une autre, et
     * les enchaîner quadruplerait l'attente sur un réseau lent.
     */
    public fun ouvrirLAccueil() {
        viewModelScope.launch {
            val formes = async { sansBruit { passerelle.formesDAvatar() } }
            val porte = async { sansBruit { passerelle.choixDAvatar(idDeLEnfant) } }
            val bulle = async { sansBruit { passerelle.messageDAvatar(idDeLEnfant) } }
            val jours = async { sansBruit { passerelle.joursDeSerie(idDeLEnfant) } }
            val gagnes = async { sansBruit { passerelle.badges(idDeLEnfant, locale) } }

            val lus = gagnes.await()
            _etat.update { etat ->
                etat.copy(
                    formes = formes.await() ?: etat.formes,
                    choixPorte = porte.await() ?: etat.choixPorte,
                    message = bulle.await() ?: etat.message,
                    serie = jours.await() ?: etat.serie,
                    badges = lus ?: etat.badges,
                    badgesLus = etat.badgesLus || lus != null,
                )
            }
        }
    }

    /**
     * CE QUE « MES PROGRÈS » DEMANDE.
     *
     * Les chiffres et « à revoir » répondent à DEUX questions différentes, et
     * c'est pourquoi il y a deux lectures : les nombres comptent le MEILLEUR
     * résultat par question — une erreur corrigée disparaît, et c'est voulu —,
     * donc ils ne peuvent jamais montrer ce qui a coincé. `child_to_review` le
     * montre, et ne change aucun nombre.
     */
    public fun ouvrirLaProgression() {
        viewModelScope.launch {
            val comptes = async { sansBruit { passerelle.chiffres(idDeLEnfant, null) } }
            val jours = async { sansBruit { passerelle.joursDeSerie(idDeLEnfant) } }
            val gagnes = async { sansBruit { passerelle.badges(idDeLEnfant, locale) } }
            val revoir = async { sansBruit { passerelle.aRevoir(idDeLEnfant, A_REVOIR) } }

            val chiffres = comptes.await()
            val lus = gagnes.await()
            _etat.update { etat ->
                etat.copy(
                    chiffres = chiffres ?: etat.chiffres,
                    serie = jours.await() ?: etat.serie,
                    badges = lus ?: etat.badges,
                    badgesLus = etat.badgesLus || lus != null,
                    aRevoir = revoir.await() ?: etat.aRevoir,
                    // Les chiffres sont le SUJET de cet écran : s'ils
                    // manquent, l'erreur se dit. Les autres morceaux se
                    // taisent, comme sur l'accueil.
                    cleDErreur = if (chiffres == null) dernierRefus else null,
                )
            }
        }
    }

    /** La galerie : une seule lecture, celle des badges. */
    public fun ouvrirLesBadges() {
        viewModelScope.launch {
            val gagnes = sansBruit { passerelle.badges(idDeLEnfant, locale) }
            _etat.update {
                it.copy(
                    badges = gagnes ?: it.badges,
                    badgesLus = it.badgesLus || gagnes != null,
                    cleDErreur = if (gagnes == null) dernierRefus else null,
                )
            }
        }
    }

    /**
     * L'ÉDITEUR : le catalogue et le choix en cours.
     *
     * Le catalogue porte aussi les formes : l'aperçu dessine donc une pièce dès
     * qu'elle est lue, sans seconde lecture.
     */
    public fun ouvrirLAvatar() {
        viewModelScope.launch {
            val catalogue = async { sansBruit { passerelle.piecesDAvatar(idDeLEnfant, locale) } }
            val porte = async { sansBruit { passerelle.choixDAvatar(idDeLEnfant) } }

            val pieces = catalogue.await()
            _etat.update { etat ->
                etat.copy(
                    pieces = pieces ?: etat.pieces,
                    formes = pieces?.associate { it.cleDeLaPiece to it.cleDeForme }
                        ?: etat.formes,
                    choixPorte = porte.await() ?: etat.choixPorte,
                    cleDErreur = if (pieces == null) dernierRefus else null,
                )
            }
        }
    }

    /**
     * ENREGISTRER L'AVATAR — et RELIRE ce que la base a gardé.
     *
     * La relecture n'est pas une précaution de style : `set_child_avatar` peut
     * refuser une pièce, et le jour où une règle de déblocage change entre
     * l'affichage et l'envoi, ce qui est stocké peut différer de ce qui a été
     * demandé. Relire, c'est montrer ce qui EST enregistré, et non ce qu'on
     * croit avoir envoyé.
     */
    public fun enregistrerLAvatar(choix: ChoixDAvatar) {
        viewModelScope.launch {
            _etat.update {
                it.copy(enCoursDEcriture = true, cleDErreur = null, cleDeSucces = null)
            }
            try {
                passerelle.enregistrerLAvatar(idDeLEnfant, choix)
                val relu = sansBruit { passerelle.choixDAvatar(idDeLEnfant) } ?: choix
                _etat.update {
                    it.copy(
                        choixPorte = relu,
                        cleDeSucces = "avatar.saved",
                        enCoursDEcriture = false,
                    )
                }
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                _etat.update { it.copy(cleDErreur = refus.cle, enCoursDEcriture = false) }
            }
        }
    }

    /** Effacer les messages en quittant un écran : ils appartiennent au geste. */
    public fun effacerLesMessages() {
        _etat.update { it.copy(cleDErreur = null, cleDeSucces = null) }
    }

    /**
     * LES DÉFAUTS DE L'ÉDITEUR : teint et fond reçoivent la PREMIÈRE pièce de
     * leur catégorie quand rien n'est choisi — la première dans l'ordre d'Aïda
     * (`sort_order`), et non un hasard. Un avatar sans teint n'est pas un choix
     * de style, c'est un trou.
     */
    public fun avecLesDefauts(choix: ChoixDAvatar): ChoixDAvatar {
        var complet = choix
        val pieces = _etat.value.pieces
        CategorieDAvatar.entries.filter { it.toujoursRemplie }.forEach { categorie ->
            if (complet[categorie] == null) {
                val premiere = pieces.firstOrNull { it.categorie == categorie }
                if (premiere != null) complet = complet.avec(categorie, premiere.cleDeLaPiece)
            }
        }
        return complet
    }

    /**
     * UNE LECTURE QUI PEUT ÉCHOUER SANS BRUIT.
     *
     * Elle rend `null` au lieu de lever, et garde la clé du refus pour l'écran
     * qui VEUT la dire. C'est le raisonnement des cartes de l'espace parent :
     * un morceau manquant laisse sa place vide, il n'emporte pas l'écran.
     */
    private var dernierRefus: String? = null

    private suspend fun <T> sansBruit(bloc: suspend () -> T): T? =
        try {
            bloc()
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (refus: RefusDuServeur) {
            dernierRefus = refus.cle
            null
        }

    public companion object {
        /**
         * Combien de questions « à revoir » demander. C'est l'argument
         * `p_limit` de la fonction, et c'est elle qui coupe : la même valeur
         * que le web et iOS, pour que les trois écrans montrent la même liste.
         */
        public const val A_REVOIR: Int = 10

        public fun fabrique(
            passerelle: PasserelleEnfant,
            idDeLEnfant: String,
            locale: OverlearnLocale,
        ): ViewModelProvider.Factory = object : ViewModelProvider.Factory {
            @Suppress("UNCHECKED_CAST")
            override fun <T : ViewModel> create(modelClass: Class<T>): T =
                RecompensesViewModel(passerelle, idDeLEnfant, locale) as T
        }
    }
}
