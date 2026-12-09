package fr.overlearn.app.ui.enfant

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.QuestionDExercice
import fr.overlearn.core.enfant.SerieDEntrainement
import fr.overlearn.core.i18n.OverlearnLocale
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/**
 * OÙ EN EST L'ÉCRAN DE SÉRIE — les cinq états, nommés.
 *
 * Le web les porte dans son adresse (`?f=`, `?x=`, `?left=`) parce qu'une page
 * rendue côté serveur n'a pas d'autre mémoire. Les reproduire ici en
 * « adresses internes » serait le piège que `docs/ios/parite.md` nomme : on les
 * modélise, dans un type fermé, donc une branche oubliée ne compile pas.
 */
public sealed interface EtapeDeSerie {
    /** La série se charge, ou se recharge après une réponse. */
    public data object Chargement : EtapeDeSerie

    /**
     * Une question est posée. `essaisRestants` n'est rempli que lorsqu'un essai
     * vient d'échouer ET qu'il en reste : l'écran annonce l'erreur, mais PAS
     * l'explication — la donner ici rendrait le second essai sans objet.
     */
    public data class Question(
        val question: QuestionDExercice,
        val essaisRestants: Int? = null,
    ) : EtapeDeSerie

    /** La question vient d'être réglée : verdict, bonne réponse, explication. */
    public data class Retour(
        val question: QuestionDExercice,
        val reussie: Boolean,
        /**
         * Le LIBELLÉ de la bonne réponse, ou `null`. Il vient de
         * `settled_exercise_answer`, qui ne répond que sur une question déjà
         * réglée : `null` est donc un cas normal, pas une erreur.
         */
        val bonneReponse: String?,
        /** Reste-t-il une question après celle-ci ? Décide du libellé du
         *  bouton (« Question suivante » ou « Terminer »). */
        val encoreUneQuestion: Boolean,
    ) : EtapeDeSerie

    /** Fin de série : les chiffres de la base, et la phrase qui félicite. */
    public data class Finie(
        val chiffres: ChiffresDeLEnfant,
        val positionnement: Boolean,
    ) : EtapeDeSerie

    /** La série n'a pas pu être lue : la clé du message, et un retour. */
    public data class Echec(val cleDErreur: String) : EtapeDeSerie
}

/**
 * L'ÉTAT DE L'ÉCRAN DE SÉRIE.
 *
 * `cleDInfo` est à part de `cleDErreur`, et ce n'est pas cosmétique : une
 * question RETIRÉE pendant la série n'est pas une faute de l'enfant. Le message
 * est neutre et passé.
 */
public data class EtatDeSerie(
    val etape: EtapeDeSerie = EtapeDeSerie.Chargement,
    val serie: SerieDEntrainement? = null,
    val cleDErreur: String? = null,
    val cleDInfo: String? = null,
    val enCoursDAppel: Boolean = false,
)

/**
 * LE LECTEUR D'EXERCICE — et il ne conclut rien.
 *
 * Il n'écrit pas « j'ai bon » (il envoie le choix coché et lit ce que
 * `record_attempt` répond), ne décide pas qu'une question est réglée (`settled`
 * vient de la base), ne cherche pas la question suivante (la base la désigne)
 * et ne compte pas les bonnes réponses de la fin (`child_metrics` les compte,
 * et c'est la même fonction que la progression du parent).
 *
 * L'ÉTAT N'EST JAMAIS GARDÉ ENTRE DEUX RÉPONSES. La série est relue EN ENTIER
 * après chaque réponse — les questions aussi, pas seulement leur état : une
 * question dépubliée pendant la série sort de la liste rendue par la fonction,
 * et l'écran doit la voir sortir.
 */
public class SerieViewModel(
    private val passerelle: PasserelleEnfant,
    private val idDeLEnfant: String,
    private val locale: OverlearnLocale,
    private val horloge: () -> Long = System::currentTimeMillis,
) : ViewModel() {

    private val _etat = MutableStateFlow(EtatDeSerie())
    public val etat: StateFlow<EtatDeSerie> = _etat.asStateFlow()

    /** Quand la question a été POSÉE : sert au temps annoncé, à rien d'autre. */
    private var questionPoseeA: Long? = null

    /**
     * OUVRIR UNE SÉRIE : la base l'ouvre, et on la lit aussitôt.
     *
     * Le genre (`practice` ou `placement`) et la matière vont à la base ; le
     * niveau, non — il vient de `children.level_code`.
     */
    public fun ouvrir(genre: String, codeDeMatiere: String?) {
        viewModelScope.launch {
            _etat.value = EtatDeSerie(etape = EtapeDeSerie.Chargement)
            val id = try {
                passerelle.ouvrirUneSerie(idDeLEnfant, genre, codeDeMatiere)
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                _etat.value = EtatDeSerie(etape = EtapeDeSerie.Echec(refus.cle))
                return@launch
            }
            lire(id)
        }
    }

    /** Reprendre une série déjà ouverte, par son identifiant. */
    public fun reprendre(idDeLaSerie: String) {
        viewModelScope.launch {
            _etat.value = EtatDeSerie(etape = EtapeDeSerie.Chargement)
            lire(idDeLaSerie)
        }
    }

    private suspend fun lire(idDeLaSerie: String) {
        val serie = try {
            passerelle.serie(idDeLaSerie, locale)
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (refus: RefusDuServeur) {
            /*
              UNE SÉRIE REFUSÉE EST UNE SÉRIE INTROUVABLE, PAS UN PROFIL PERDU.

              `practice_session_view` refuse par OL010 la série d'une autre
              famille comme une série inexistante — c'est voulu, on ne
              distingue pas les deux. Mais OL010 sert aussi à dire « ce profil
              n'existe plus » : sans cette traduction, une série devinée aurait
              fait sortir l'enfant de son profil. L'écran dit donc
              « introuvable », comme le `notFound()` du web.
            */
            val cle = if (refus.cle == "error.OL010") "error.notFound" else refus.cle
            _etat.value = EtatDeSerie(etape = EtapeDeSerie.Echec(cle))
            return
        }
        _etat.update { it.copy(serie = serie, cleDErreur = null) }
        poserLaSuite(serie)
    }

    /**
     * RÉPONDRE — et c'est la base qui dit ce qui s'est passé.
     *
     * Trois suites possibles, et elles ne se devinent pas :
     *   - `skipped` : la question a été retirée pendant la série. Message
     *     neutre, et on passe à la suivante ;
     *   - réglée (trouvée, ou essais épuisés) : on montre le retour sur la
     *     réponse — verdict, bonne réponse, explication ;
     *   - encore ouverte : on reste sur la question, on annonce l'erreur et le
     *     nombre d'essais restants, et SURTOUT PAS l'explication.
     *
     * Le choix vide est refusé AVANT l'appel, et ce n'est pas une règle : c'est
     * de la saisie. L'envoyer ferait compter un essai pour rien.
     */
    public fun repondre(idDeLaQuestion: String, idDuChoix: String) {
        val serie = _etat.value.serie ?: return
        if (idDuChoix.isEmpty()) {
            _etat.update { it.copy(cleDErreur = "practice.choose.answer") }
            return
        }
        viewModelScope.launch {
            _etat.update { it.copy(enCoursDAppel = true, cleDErreur = null, cleDInfo = null) }
            try {
                val resultat = passerelle.repondre(
                    idDeLaSerie = serie.session.id,
                    idDeLaQuestion = idDeLaQuestion,
                    idDuChoix = idDuChoix,
                    millisecondes = tempsDepuisLaQuestion(),
                )
                // LA SÉRIE EST RELUE : c'est la base qui dit si la question est
                // réglée, et non l'arithmétique du retour.
                val fraiche = passerelle.serie(serie.session.id, locale)
                _etat.update { it.copy(serie = fraiche) }

                if (resultat.sautee) {
                    _etat.update { it.copy(cleDInfo = "practice.skipped") }
                    poserLaSuite(fraiche)
                    return@launch
                }

                val repondue = fraiche.question(idDeLaQuestion)
                if (repondue == null) {
                    poserLaSuite(fraiche)
                    return@launch
                }

                if (repondue.reglee) {
                    // LA BONNE RÉPONSE EST DITE, au même moment que
                    // l'explication. Un refus de cette lecture ne retient pas
                    // l'enfant : l'écran s'affiche sans elle.
                    val idBon = try {
                        passerelle.bonneReponse(serie.session.id, idDeLaQuestion)
                    } catch (annulation: CancellationException) {
                        throw annulation
                    } catch (refus: RefusDuServeur) {
                        null
                    }
                    _etat.update {
                        it.copy(
                            etape = EtapeDeSerie.Retour(
                                question = repondue.question,
                                reussie = resultat.correcte,
                                bonneReponse = repondue.question.choix
                                    .firstOrNull { choix -> choix.id == idBon }?.libelle,
                                encoreUneQuestion = fraiche.enCours != null,
                            ),
                        )
                    }
                } else {
                    _etat.update {
                        it.copy(
                            etape = EtapeDeSerie.Question(
                                question = repondue.question,
                                essaisRestants = resultat.essaisRestants,
                            ),
                        )
                    }
                    questionPoseeA = horloge()
                }
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                _etat.update { it.copy(cleDErreur = refus.cle) }
            } finally {
                _etat.update { it.copy(enCoursDAppel = false) }
            }
        }
    }

    /** Après le retour sur la réponse : la suite, ou la fin. L'état est RELU —
     *  il a pu changer ailleurs pendant la lecture de l'explication. */
    public fun continuer() {
        val serie = _etat.value.serie ?: return
        viewModelScope.launch {
            _etat.update { it.copy(enCoursDAppel = true, cleDInfo = null) }
            try {
                val fraiche = passerelle.serie(serie.session.id, locale)
                _etat.update { it.copy(serie = fraiche) }
                poserLaSuite(fraiche)
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                _etat.update { it.copy(cleDErreur = refus.cle) }
            } finally {
                _etat.update { it.copy(enCoursDAppel = false) }
            }
        }
    }

    /**
     * TERMINER — et arrêter en cours de route mène AU MÊME ÉCRAN DE FIN.
     *
     * La recette du 11 novembre 2026 avait relevé l'inverse sur le web :
     * « Terminer » au milieu d'une série renvoyait sur « Mes progrès », sans
     * récapitulatif ni félicitations. L'enfant qui s'arrête à la troisième
     * question sur cinq a quand même travaillé trois questions, et il ne
     * l'apprenait nulle part.
     */
    public fun terminer() {
        val serie = _etat.value.serie ?: return
        viewModelScope.launch {
            _etat.update { it.copy(enCoursDAppel = true) }
            try {
                passerelle.cloreLaSerie(serie.session.id)
            } catch (annulation: CancellationException) {
                throw annulation
            } catch (refus: RefusDuServeur) {
                _etat.update { it.copy(cleDErreur = refus.cle) }
            }
            montrerLaFin(serie)
            _etat.update { it.copy(enCoursDAppel = false) }
        }
    }

    /**
     * QUITTER L'ÉCRAN DE FIN, en refermant la série si elle est encore ouverte.
     *
     * Une série laissée ouverte compte encore le temps passé, et
     * `close_abandoned_sessions` devrait la balayer plus tard. Un échec de la
     * fermeture ne retient PAS l'enfant sur cet écran : garder un enfant
     * prisonnier d'un écran de fin à cause d'un réseau serait pire.
     */
    public fun quitter(apres: () -> Unit) {
        val serie = _etat.value.serie
        viewModelScope.launch {
            if (serie != null && !serie.session.close) {
                try {
                    passerelle.cloreLaSerie(serie.session.id)
                } catch (annulation: CancellationException) {
                    throw annulation
                } catch (refus: RefusDuServeur) {
                    // La série sera close en base par l'entretien.
                }
            }
            questionPoseeA = null
            apres()
        }
    }

    /** La suite : une question, ou la fin de série avec ses chiffres. */
    private suspend fun poserLaSuite(serie: SerieDEntrainement) {
        val suivante = serie.enCours
        if (suivante != null && !serie.session.close) {
            _etat.update { it.copy(etape = EtapeDeSerie.Question(suivante.question)) }
            questionPoseeA = horloge()
            return
        }
        montrerLaFin(serie)
    }

    /**
     * LES CHIFFRES DE LA FIN VIENNENT DE LA BASE, pas de cet écran.
     *
     * Une lecture ratée ne fait pas disparaître l'écran de fin : l'enfant a
     * travaillé, il voit sa page, avec des chiffres à zéro et le refus affiché.
     * Cacher la page serait lui retirer son travail à cause d'un réseau.
     */
    private suspend fun montrerLaFin(serie: SerieDEntrainement) {
        val chiffres = try {
            passerelle.chiffres(idDeLEnfant, serie.session.id)
        } catch (annulation: CancellationException) {
            throw annulation
        } catch (refus: RefusDuServeur) {
            _etat.update { it.copy(cleDErreur = refus.cle) }
            ChiffresDeLEnfant()
        }
        _etat.update {
            it.copy(
                etape = EtapeDeSerie.Finie(
                    chiffres = chiffres,
                    positionnement = serie.session.positionnement,
                ),
            )
        }
        questionPoseeA = null
    }

    private fun tempsDepuisLaQuestion(): Int? =
        questionPoseeA?.let { (horloge() - it).coerceAtLeast(0L).toInt() }

    public companion object {
        public fun fabrique(
            passerelle: PasserelleEnfant,
            idDeLEnfant: String,
            locale: OverlearnLocale,
        ): ViewModelProvider.Factory = object : ViewModelProvider.Factory {
            @Suppress("UNCHECKED_CAST")
            override fun <T : ViewModel> create(modelClass: Class<T>): T =
                SerieViewModel(passerelle, idDeLEnfant, locale) as T
        }
    }
}
