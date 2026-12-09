package fr.overlearn.app.ui.enfant

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.core.enfant.ChoixDEntrainement
import fr.overlearn.core.enfant.EntreeDeBibliotheque
import fr.overlearn.core.enfant.ExerciceDuJour
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.enfant.OffreDeMatiere
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.parent.EtatDAcces
import fr.overlearn.core.parent.ProfilEnfant
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/**
 * L'ÉTAT DU MODE ENFANT. Il ne décide rien.
 *
 * `acces` nul veut dire « pas encore lu » : on n'affiche alors NI le contenu NI
 * le mur, on attend. Montrer le mur sur une lecture qui n'a pas abouti dirait à
 * un enfant que son abonnement a pris fin alors que personne n'en sait rien.
 */
public data class EtatModeEnfant(
    val chargement: Boolean = true,
    val cleDErreur: String? = null,
    val exerciceDuJour: ExerciceDuJour? = null,
    val matieres: List<Matiere> = emptyList(),
    val acces: EtatDAcces? = null,
    val choixOuvert: Boolean = false,
    val choix: ChoixDEntrainement? = null,
    val langue: String = "fr",
    /**
     * LES LECTURES COMMENCÉES ET NON FINIES, rendues par `resume_reading`.
     *
     * Ni la liste, ni son ordre, ni son nombre ne sont décidés ici : le nombre
     * est un réglage de la base (`resume_reading_count`).
     */
    val aReprendre: List<EntreeDeBibliotheque> = emptyList(),
) {
    /** Le droit d'accès est-il FERMÉ ? « Pas encore lu » n'est pas « fermé ». */
    public val accesFerme: Boolean get() = acces?.accesOuvert == false

    /** Le nom d'une matière, par son code. Vide quand la matière n'est pas (ou
     *  pas encore) connue : l'écran écrit alors « Questions de  » plutôt que le
     *  code brut d'une table. */
    public fun nomDeMatiere(code: String?): String =
        matieres.firstOrNull { it.code == code }?.nom(langue).orEmpty()
}

/**
 * LE MODE ENFANT, et ce qu'il ne fait pas.
 *
 * Il ne choisit pas la matière du jour (`daily_exercise` le fait, dans le
 * fuseau de la famille), ne décide d'aucun droit d'accès (`access_state` le
 * fait), ne montre jamais de prix à un enfant, et n'appelle jamais l'horloge
 * pour décider quoi que ce soit.
 *
 * Il est fabriqué à l'ENTRÉE en mode enfant et jeté à la sortie, pas gardé pour
 * la session : c'est la règle `force-dynamic` des pages famille du web, portée
 * telle quelle. Aucune donnée métier ne survit, donc un exercice dépublié dans
 * la journée ne réapparaît pas, et l'exercice du jour d'hier ne traîne pas sur
 * l'accueil de ce matin.
 */
/** Les quatre lectures de l'accueil, tenues ensemble le temps d'un `update`. */
private class LAccueilLu(
    val acces: EtatDAcces,
    val matieres: List<Matiere>,
    val duJour: ExerciceDuJour?,
    val aReprendre: List<EntreeDeBibliotheque>,
)

public class EnfantViewModel(
    private val passerelle: PasserelleEnfant,
    private val enfant: ProfilEnfant,
    private val langue: String,
) : ViewModel() {

    private val _etat = MutableStateFlow(EtatModeEnfant(langue = langue))
    public val etat: StateFlow<EtatModeEnfant> = _etat.asStateFlow()

    init {
        chargerLAccueil()
    }

    /**
     * L'ACCUEIL : le droit d'accès, les matières, l'exercice du jour.
     *
     * Les trois lectures partent ENSEMBLE — elles ne dépendent pas l'une de
     * l'autre, et les enchaîner tripleraient l'attente sur un réseau lent.
     *
     * C'est TOUT OU RIEN, comme le `Promise.all` du web : aucune des trois
     * n'est une décoration. Sans l'exercice du jour il n'y a pas de carte, sans
     * les matières la carte ne sait pas nommer la matière, et sans le droit
     * d'accès l'écran suivant ne sait pas s'il doit montrer le mur. Un échec
     * pose donc sa clé, et n'affiche pas une moitié d'écran.
     */
    public fun chargerLAccueil() {
        viewModelScope.launch {
            _etat.update { it.copy(chargement = true, cleDErreur = null) }
            try {
                val quatreLectures = coroutineScope {
                    val acces = async { passerelle.etatDAcces() }
                    val matieres = async { passerelle.matieres() }
                    val duJour = async { passerelle.exerciceDuJour(enfant.id) }
                    /*
                      LA QUATRIÈME LECTURE N'EST PAS DU MÊME ORDRE : elle
                      ÉCHOUE SANS BRUIT.

                      Les trois premières sont tout ou rien — sans elles il n'y
                      a pas d'accueil. « Reprendre » est une section de côté :
                      un enfant qui n'a rien commencé en a une vide, et un refus
                      de la base ne doit pas faire disparaître sa carte du jour.
                      Le `try` est DANS le `async` : une exception qui remonte
                      jusqu'au `coroutineScope` annule ses frères, et on
                      perdrait l'accueil entier pour une bande (leçon d'A5).
                    */
                    val reprises = async {
                        try {
                            passerelle.reprendreLaLecture(
                                enfant.id,
                                OverlearnLocale.resolve(langue),
                            )
                        } catch (annulation: CancellationException) {
                            throw annulation
                        } catch (refus: RefusDuServeur) {
                            emptyList()
                        }
                    }
                    LAccueilLu(
                        acces = acces.await(),
                        matieres = matieres.await(),
                        duJour = duJour.await(),
                        aReprendre = reprises.await(),
                    )
                }
                _etat.update {
                    it.copy(
                        chargement = false,
                        acces = quatreLectures.acces,
                        matieres = quatreLectures.matieres,
                        exerciceDuJour = quatreLectures.duJour,
                        aReprendre = quatreLectures.aReprendre,
                    )
                }
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                _etat.update { it.copy(chargement = false, cleDErreur = refus.cle) }
            }
        }
    }

    /**
     * OUVRIR LE CHOIX D'UNE MATIÈRE — et compter ce qui est réellement jouable.
     *
     * Une lecture par matière, plus une pour le positionnement, toutes
     * ensemble. C'est la seule façon de savoir ce qui existe AU NIVEAU DE
     * L'ENFANT : la base filtre par niveau, par statut et par fenêtre de
     * publication, et aucun de ces trois filtres n'est refait ici.
     *
     * `codeDeMatiere` vient des pastilles « Mes matières » de l'accueil :
     * l'enfant qui vient de toucher « Français » ne doit pas rechoisir sa
     * matière. Le test de positionnement reste proposé dans les deux cas — il
     * ne dépend d'aucune matière, et un enfant qui arrive doit pouvoir le
     * trouver.
     *
     * L'écran est posé AVANT la lecture, pour qu'il s'affiche en attente plutôt
     * que de rester sur l'accueil pendant qu'on compte.
     */
    public fun ouvrirLeChoix(codeDeMatiere: String? = null) {
        viewModelScope.launch {
            _etat.update { it.copy(choixOuvert = true, choix = null, cleDErreur = null) }
            try {
                val voulues = _etat.value.matieres
                    .let { toutes ->
                        if (codeDeMatiere == null) toutes
                        else toutes.filter { it.code == codeDeMatiere }
                    }
                val choix = coroutineScope {
                    val positionnement = async {
                        passerelle.compterLesQuestions(
                            codeDeNiveau = enfant.codeDeNiveau,
                            codeDeMatiere = null,
                            types = listOf(TypeDExercice.POSITIONNEMENT),
                            langue = langue,
                        )
                    }
                    val comptes = voulues.map { matiere ->
                        async {
                            matiere to passerelle.compterLesQuestions(
                                codeDeNiveau = enfant.codeDeNiveau,
                                codeDeMatiere = matiere.code,
                                types = TypeDExercice.ENTRAINEMENT,
                                langue = langue,
                            )
                        }
                    }.awaitAll()
                    ChoixDEntrainement(
                        offres = comptes.map { (matiere, nombre) ->
                            OffreDeMatiere(matiere, nombre)
                        },
                        positionnementDisponible = positionnement.await() > 0,
                        filtreeSur = codeDeMatiere,
                    )
                }
                _etat.update { it.copy(choix = choix) }
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                _etat.update { it.copy(cleDErreur = refus.cle) }
            }
        }
    }

    /** Refermer le choix : on revient à l'accueil sans rien relire — il n'a pas
     *  bougé pendant qu'on regardait la liste. */
    public fun fermerLeChoix() {
        _etat.update { it.copy(choixOuvert = false, choix = null) }
    }

    public companion object {
        public fun fabrique(
            passerelle: PasserelleEnfant,
            enfant: ProfilEnfant,
            langue: String,
        ): ViewModelProvider.Factory = object : ViewModelProvider.Factory {
            @Suppress("UNCHECKED_CAST")
            override fun <T : ViewModel> create(modelClass: Class<T>): T =
                EnfantViewModel(passerelle, enfant, langue) as T
        }
    }
}
