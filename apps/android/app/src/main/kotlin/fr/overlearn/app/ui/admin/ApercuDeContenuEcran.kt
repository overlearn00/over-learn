package fr.overlearn.app.ui.admin

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.widthIn
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import fr.overlearn.app.ui.enfant.EtapeDeSerie
import fr.overlearn.app.ui.enfant.EtatDeLecture
import fr.overlearn.app.ui.enfant.EtatDeSerie
import fr.overlearn.app.ui.enfant.LecteurEcran
import fr.overlearn.app.ui.enfant.ReglagesDeLectureEcran
import fr.overlearn.app.ui.enfant.RessourceOuverte
import fr.overlearn.app.ui.enfant.SerieEcran
import fr.overlearn.app.ui.enfant.rememberVoix
import fr.overlearn.core.admin.ApercuDeContenu
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.QuestionDExercice
import fr.overlearn.core.enfant.SaisieDeSerie
import fr.overlearn.core.enfant.motsDeLecture
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.designtokens.OverLearnComponent

/**
 * CE QUE L'ENFANT VERRA, PAR LES ÉCRANS DE L'ENFANT.
 *
 * `SerieEcran` et `LecteurEcran` sont ceux du mode enfant, pas des copies : un
 * aperçu dessiné à part finirait par mentir. Rien ne part : aucune réponse,
 * aucune page lue, aucun confort. Tout vit ici et s'oublie en fermant.
 */
@Composable
internal fun ApercuDeContenuEcran(
    entite: EntiteDeContenu,
    etat: EtatDesContenus,
    onFermer: () -> Unit,
) {
    val formulaire = etat.formulaire ?: return
    // La largeur d'un téléphone, même sur une tablette.
    Box(modifier = Modifier.fillMaxSize(), contentAlignment = Alignment.TopCenter) {
        Box(
            modifier = Modifier
                .widthIn(max = OverLearnComponent.previewWidth)
                .testTag(EtiquettesAdmin.APERCU),
        ) {
            if (entite == EntiteDeContenu.EXERCICE) {
                ApercuDExercice(
                    question = ApercuDeContenu.question(
                        formulaire, etat.langue, etat.fiche?.type,
                    ),
                    bonneReponse = ApercuDeContenu.bonneReponse(
                        formulaire, etat.fiche, etat.bonneReponse,
                    ),
                    onFermer = onFermer,
                )
            } else {
                etat.apercu?.let {
                    ApercuDeLecture(it, OverlearnLocale.resolve(etat.langue.code), onFermer)
                }
            }
        }
    }
}

/**
 * Le verdict se rend ICI, sur la réponse que l'équipe a sous les yeux. Chez
 * l'enfant, c'est la base qui tranche, et elle seule.
 */
@Composable
private fun ApercuDExercice(
    question: QuestionDExercice,
    bonneReponse: String?,
    onFermer: () -> Unit,
) {
    var saisie by remember { mutableStateOf(SaisieDeSerie.VIDE) }
    var reponse by rememberSaveable { mutableStateOf<String?>(null) }
    var cleDErreur by rememberSaveable { mutableStateOf<String?>(null) }
    val attendue = question.choix.firstOrNull { it.id == bonneReponse }

    SerieEcran(
        etat = EtatDeSerie(
            etape = if (reponse == null) {
                EtapeDeSerie.Question(question)
            } else {
                EtapeDeSerie.Retour(
                    question = question,
                    reussie = reponse == attendue?.id,
                    bonneReponse = attendue?.libelle,
                    encoreUneQuestion = false,
                )
            },
            cleDErreur = cleDErreur,
        ),
        saisie = saisie,
        onCocher = { saisie = it },
        onRepondre = { _, choix ->
            cleDErreur = when {
                choix.isEmpty() -> "practice.choose.answer"
                // Aucune bonne réponse désignée : pas de verdict à inventer.
                attendue == null -> "admin.error.correct"
                else -> null
            }
            if (cleDErreur == null) reponse = choix
        },
        onContinuer = onFermer,
        onTerminer = onFermer,
        onRetourAccueil = onFermer,
    )
}

@Composable
private fun ApercuDeLecture(
    ouverte: RessourceOuverte,
    locale: OverlearnLocale,
    onFermer: () -> Unit,
) {
    var page by rememberSaveable { mutableIntStateOf(1) }
    var confort by remember { mutableStateOf(ConfortDeLecture.DEFAUT) }
    var reglages by rememberSaveable { mutableStateOf(false) }
    val voix = rememberVoix(locale)
    val etatDeLaVoix by voix.etat.collectAsStateWithLifecycle()
    val courante = ouverte.copy(page = page)

    LaunchedEffect(page) { voix.arreter() }
    BackHandler(enabled = reglages) { reglages = false }

    fun regler(suivant: ConfortDeLecture) {
        confort = ApercuDeContenu.borner(suivant)
    }

    if (reglages) {
        ReglagesDeLectureEcran(
            confort = confort,
            voixDisponible = etatDeLaVoix.disponible,
            onPlusGrand = { regler(confort.plusGrand()) },
            onPlusPetit = { regler(confort.plusPetit()) },
            onInterligne = { regler(confort.avecInterligne(it)) },
            onLettres = { regler(confort.avecLettres(it)) },
            onVitesse = { regler(confort.avecVitesse(it)) },
            onPoliceDys = { regler(confort.policeBasculee()) },
            onFermer = { reglages = false },
        )
        return
    }
    LecteurEcran(
        etat = EtatDeLecture(ouverte = courante, confort = confort),
        voix = etatDeLaVoix,
        onPagePrecedente = { if (!courante.premiere) page -= 1 },
        onPageSuivante = { if (!courante.derniere) page += 1 },
        onMot = { mot -> voix.lireUnMot(mot, confort.vitesse) },
        onEcouter = {
            courante.courante?.let { lue ->
                voix.lireLaPage(lue.corps, motsDeLecture(lue.corps), confort.vitesse)
            }
        },
        onArreterLaVoix = voix::arreter,
        onReglages = { reglages = true },
        onFermer = onFermer,
    )
}
