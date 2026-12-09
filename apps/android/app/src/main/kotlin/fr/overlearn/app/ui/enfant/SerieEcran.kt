package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.enfant.QuestionDExercice
import fr.overlearn.designtokens.OverLearnComponent
import fr.overlearn.designtokens.OverLearnShape
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LE LECTEUR D'EXERCICE.
 *
 * Cinq états, nommés dans [EtapeDeSerie] et jamais devinés : l'attente, la
 * question, le retour sur la réponse, la fin de série, l'échec de lecture.
 *
 * QUAND MONTRE-T-ON L'EXPLICATION ? Dès que la question est RÉGLÉE : bonne
 * réponse, ou essais épuisés. Pas avant. L'afficher après un premier essai raté
 * donnerait la réponse juste avant le second essai, et le second essai ne
 * mesurerait plus rien. La règle du produit — « chaque exercice s'explique » —
 * est tenue : aucune question ne se termine sans son explication.
 *
 * CET ÉCRAN NE TIENT QU'UNE CHOSE, ET C'EST DE LA SAISIE : le choix coché, qui
 * n'existe pas encore pour la base. Tout le reste est redemandé à la base après
 * chaque réponse.
 */
@Composable
public fun SerieEcran(
    etat: EtatDeSerie,
    onRepondre: (idDeLaQuestion: String, idDuChoix: String) -> Unit,
    onContinuer: () -> Unit,
    onTerminer: () -> Unit,
    onRetourAccueil: () -> Unit,
) {
    /*
      LE CHOIX COCHÉ, ET RIEN D'AUTRE.

      Il est remis à zéro quand la question CHANGE — pas à chaque essai : sans
      cela, la réponse « b » de la question précédente resterait cochée sur la
      suivante, et l'enfant validerait sans avoir choisi. C'est l'identifiant de
      la question qui dit qu'on a changé, et non le compteur, qui ne bouge pas
      entre deux essais sur la même.
    */
    var choixCoche by rememberSaveable(idDeLaQuestionPosee(etat.etape)) { mutableStateOf("") }

    when (val etape = etat.etape) {
        is EtapeDeSerie.Chargement -> CadreDEcran(
            titre = texte("practice.title"),
            etiquette = EtiquettesEnfant.SERIE,
        ) {
            CircularProgressIndicator(modifier = Modifier.testTag(EtiquettesEnfant.CHARGEMENT))
            Text(text = texte("common.loading"), style = MaterialTheme.typography.bodyMedium)
        }

        is EtapeDeSerie.Question -> QuestionPosee(
            etape = etape,
            etat = etat,
            choixCoche = choixCoche,
            onChoix = { choixCoche = it },
            onValider = { onRepondre(etape.question.id, choixCoche) },
            onTerminer = onTerminer,
        )

        is EtapeDeSerie.Retour -> RetourSurLaReponse(etape, etat, onContinuer)

        is EtapeDeSerie.Finie -> FinDeSerie(etape, etat, onRetourAccueil)

        is EtapeDeSerie.Echec -> CadreDEcran(
            titre = texte("practice.title"),
            etiquette = EtiquettesEnfant.SERIE,
            action = {
                LienSecondaire(
                    libelle = texte("practice.done.home"),
                    onClick = onRetourAccueil,
                    etiquetteDeTest = EtiquettesEnfant.SERIE_RETOUR_ACCUEIL,
                )
            },
        ) {
            Encart(texte(etape.cleDErreur), etiquetteDeTest = EtiquettesEnfant.ERREUR)
        }
    }
}

/** L'identifiant de la question posée, ou vide : c'est lui qui dit qu'on a
 *  changé de question. */
private fun idDeLaQuestionPosee(etape: EtapeDeSerie): String =
    (etape as? EtapeDeSerie.Question)?.question?.id.orEmpty()

@Composable
private fun QuestionPosee(
    etape: EtapeDeSerie.Question,
    etat: EtatDeSerie,
    choixCoche: String,
    onChoix: (String) -> Unit,
    onValider: () -> Unit,
    onTerminer: () -> Unit,
) {
    val serie = etat.serie
    CadreDEcran(
        titre = texte("practice.title"),
        etiquette = EtiquettesEnfant.SERIE,
        action = {
            // Le seul aplat corail de l'écran : c'est lui qui fait avancer.
            BoutonPrincipal(
                libelle = texte("practice.answer"),
                onClick = onValider,
                actif = !etat.enCoursDAppel,
                etiquetteDeTest = EtiquettesEnfant.SERIE_VALIDER,
            )
            /*
              ARRÊTER EN COURS DE ROUTE MÈNE AU MÊME ÉCRAN DE FIN qu'une série
              menée jusqu'au bout. La recette du 11 novembre 2026 avait relevé
              l'inverse sur le web : « Terminer » au milieu d'une série
              renvoyait sur « Mes progrès », sans récapitulatif ni
              félicitations. L'enfant qui s'arrête à la troisième question sur
              cinq a quand même travaillé trois questions.
            */
            LienSecondaire(
                libelle = texte("practice.finish"),
                onClick = onTerminer,
                etiquetteDeTest = EtiquettesEnfant.SERIE_TERMINER,
            )
        },
    ) {
        if (serie != null) {
            // L'AVANCEMENT SE VOIT, IL NE SE COMPTE PAS — mais le compteur reste
            // écrit, pour le lecteur d'écran et pour qui préfère les chiffres.
            Text(
                text = texte(
                    "practice.question.counter",
                    mapOf("current" to serie.nombreDeReglees + 1, "total" to serie.total),
                ),
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.testTag(EtiquettesEnfant.SERIE_COMPTEUR),
            )
            LinearProgressIndicator(
                progress = { serie.avancement },
                // Le compteur de série suit la même règle : l'accent de cet
                // écran est le bouton « Valider ».
                modifier = Modifier.fillMaxWidth(),
                color = LocalPalette.current.pisteRemplissage,
                trackColor = LocalPalette.current.pisteFond,
            )
        }

        etat.cleDErreur?.let { Encart(texte(it), etiquetteDeTest = EtiquettesEnfant.ERREUR) }
        // `info` et non `erreur` : une question RETIRÉE n'est pas une faute de
        // l'enfant. Le message est neutre et passé.
        etat.cleDInfo?.let {
            Encart(texte(it), erreur = false, etiquetteDeTest = EtiquettesEnfant.SERIE_INFO)
        }

        Card(modifier = Modifier.fillMaxWidth()) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
                verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
            ) {
                Text(
                    text = etape.question.consigne,
                    style = MaterialTheme.typography.bodyLarge,
                    modifier = Modifier.testTag(EtiquettesEnfant.SERIE_CONSIGNE),
                )

                // IL RESTE UN ESSAI : on annonce l'erreur, et PAS l'explication.
                val restants = etape.essaisRestants
                if (restants != null && restants > 0) {
                    Text(
                        text = texte("practice.try.again", mapOf("count" to restants)),
                        style = MaterialTheme.typography.bodyMedium,
                        color = LocalPalette.current.feedbackErrorFg,
                        modifier = Modifier.testTag(EtiquettesEnfant.SERIE_ESSAIS_RESTANTS),
                    )
                }

                Reponses(
                    question = etape.question,
                    choixCoche = choixCoche,
                    actif = !etat.enCoursDAppel,
                    onChoix = onChoix,
                )
            }
        }
    }
}

/**
 * LES RÉPONSES : un groupe de boutons radio, et c'en est un pour le lecteur
 * d'écran aussi (`selectableGroup`). La ligne entière est cliquable, pas
 * seulement la pastille — 44 dp de haut, la cible tactile de la charte.
 */
@Composable
private fun Reponses(
    question: QuestionDExercice,
    choixCoche: String,
    actif: Boolean,
    onChoix: (String) -> Unit,
) {
    val palette = LocalPalette.current
    Text(text = texte("practice.choose.answer"), style = MaterialTheme.typography.bodyMedium)
    Column(
        modifier = Modifier.fillMaxWidth().selectableGroup(),
        // L'ESPACE ENTRE DEUX RÉPONSES N'EST PAS DU CONFORT, C'EST LA CIBLE.
        // Sans lui, deux réponses se touchent dès qu'un libellé passe à la
        // ligne, et le doigt d'un enfant — sept à dix millimètres — valide
        // celle d'à côté. Relevé en recette A5 le 2026-12-09, mesuré à 0 dp.
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
    ) {
        question.choix.forEach { choix ->
            val coche = choixCoche == choix.id
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = OverLearnSize.touchTarget)
                    .clip(RoundedCornerShape(OverLearnComponent.cardRadius))
                    .background(if (coche) palette.chipBg else palette.surfaceCard)
                    .border(
                        width = if (coche) {
                            OverLearnShape.borderControl
                        } else {
                            OverLearnShape.borderHairline
                        },
                        color = if (coche) palette.borderStrong else palette.borderSubtle,
                        shape = RoundedCornerShape(OverLearnComponent.cardRadius),
                    )
                    .selectable(
                        selected = coche,
                        enabled = actif,
                        role = Role.RadioButton,
                        onClick = { onChoix(choix.id) },
                    )
                    .padding(
                        horizontal = OverLearnSpace.stackSm,
                        vertical = OverLearnSpace.stackXs,
                    )
                    .testTag(EtiquettesEnfant.choix(choix.id)),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
            ) {
                // LA PASTILLE RESTE UN RadioButton DE LA PLATEFORME, là où iOS
                // dessine sa propre marque : c'est le contrôle qu'un lecteur
                // d'écran Android annonce sans qu'on ait à le lui apprendre, et
                // que l'enfant reconnaît du reste du téléphone. L'écart avec
                // iOS est voulu, et il ne change ni ce qui est choisi ni ce qui
                // part à la base.
                RadioButton(selected = coche, onClick = null, enabled = actif)
                Text(text = choix.libelle, style = MaterialTheme.typography.bodyLarge)
            }
        }
    }
}

/**
 * LE RETOUR SUR LA RÉPONSE : verdict, bonne réponse, puis « pourquoi ».
 *
 * JAMAIS LA COULEUR SEULE : la phrase dit le verdict, et c'est elle que le
 * lecteur d'écran annonce.
 *
 * LA BONNE RÉPONSE VIENT AVANT LE « POURQUOI ». Un élève qui s'est trompé deux
 * fois lit d'abord ce qu'il fallait répondre ; l'explication n'a de sens
 * qu'une fois la réponse connue.
 */
@Composable
private fun RetourSurLaReponse(
    etape: EtapeDeSerie.Retour,
    etat: EtatDeSerie,
    onContinuer: () -> Unit,
) {
    val palette = LocalPalette.current
    CadreDEcran(
        titre = texte("practice.title"),
        etiquette = EtiquettesEnfant.SERIE,
        action = {
            // C'est l'action qui fait avancer, donc le corail de l'écran.
            BoutonPrincipal(
                libelle = texte(
                    if (etape.encoreUneQuestion) "practice.next" else "practice.finish",
                ),
                onClick = onContinuer,
                actif = !etat.enCoursDAppel,
                etiquetteDeTest = EtiquettesEnfant.SERIE_SUIVANT,
            )
        },
    ) {
        etat.cleDErreur?.let { Encart(texte(it), etiquetteDeTest = EtiquettesEnfant.ERREUR) }

        Card(
            modifier = Modifier.fillMaxWidth(),
            colors = CardDefaults.cardColors(
                containerColor =
                    if (etape.reussie) palette.feedbackSuccessBg else palette.feedbackErrorBg,
            ),
        ) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
                verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
            ) {
                Text(
                    text = texte(if (etape.reussie) "practice.correct" else "practice.wrong"),
                    style = MaterialTheme.typography.titleMedium,
                    color =
                        if (etape.reussie) palette.feedbackSuccessFg else palette.feedbackErrorFg,
                    modifier = Modifier.testTag(EtiquettesEnfant.SERIE_VERDICT),
                )

                Text(text = etape.question.consigne, style = MaterialTheme.typography.bodyLarge)

                etape.bonneReponse?.let { libelle ->
                    Text(
                        text = texte("practice.correct.answer", mapOf("answer" to libelle)),
                        style = MaterialTheme.typography.bodyLarge,
                        modifier = Modifier.testTag(EtiquettesEnfant.SERIE_BONNE_REPONSE),
                    )
                }

                if (etape.question.explication.isNotEmpty()) {
                    Text(
                        text = texte("practice.explanation"),
                        style = MaterialTheme.typography.titleSmall,
                    )
                    Text(
                        text = etape.question.explication,
                        style = MaterialTheme.typography.bodyLarge,
                        modifier = Modifier.testTag(EtiquettesEnfant.SERIE_EXPLICATION),
                    )
                }
            }
        }
    }
}

/**
 * LA FIN DE SÉRIE — et le score vient de la base, dit POSITIVEMENT.
 *
 * « 2 bonnes réponses sur 2 » est un constat ; « Tu as réussi 2 questions sur
 * 2 » est un travail reconnu. Et jamais de pourcentage : un enfant qui lit
 * « 50 % » n'apprend rien sur ce qu'il doit revoir.
 */
@Composable
private fun FinDeSerie(
    etape: EtapeDeSerie.Finie,
    etat: EtatDeSerie,
    onRetourAccueil: () -> Unit,
) {
    CadreDEcran(
        titre = texte("practice.done.title"),
        etiquette = EtiquettesEnfant.SERIE_FIN,
        action = {
            BoutonPrincipal(
                libelle = texte("practice.done.home"),
                onClick = onRetourAccueil,
                actif = !etat.enCoursDAppel,
                etiquetteDeTest = EtiquettesEnfant.SERIE_RETOUR_ACCUEIL,
            )
        },
    ) {
        etat.cleDErreur?.let { Encart(texte(it), etiquetteDeTest = EtiquettesEnfant.ERREUR) }

        Card(modifier = Modifier.fillMaxWidth()) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
                verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
            ) {
                Text(
                    text = texte(
                        if (etape.chiffres.sansFaute) {
                            "practice.done.perfect"
                        } else {
                            "practice.done.praise"
                        },
                    ),
                    style = MaterialTheme.typography.bodyLarge,
                    modifier = Modifier.testTag(EtiquettesEnfant.SERIE_FELICITATIONS),
                )

                Text(
                    text = texte(
                        "practice.done.score",
                        mapOf(
                            "correct" to etape.chiffres.trouvees,
                            "total" to etape.chiffres.questionsCommencees,
                        ),
                    ),
                    style = MaterialTheme.typography.titleMedium,
                    modifier = Modifier.testTag(EtiquettesEnfant.SERIE_SCORE),
                )

                /*
                  FIN D'UN POSITIONNEMENT : on dit le score, et on dit aussi ce
                  qui NE SE PASSE PAS. Le niveau n'est pas changé — la règle qui
                  traduirait un score en niveau suggéré n'est pas tranchée
                  (décision d'Aïda), et un enfant déplacé sur un critère inventé
                  serait pire qu'un enfant non positionné.
                */
                if (etape.positionnement) {
                    Text(
                        text = texte("practice.placement.done"),
                        style = MaterialTheme.typography.bodyMedium,
                        modifier = Modifier
                            .testTag(EtiquettesEnfant.SERIE_POSITIONNEMENT_SANS_EFFET),
                    )
                }
            }
        }

        /*
          LES BADGES GAGNÉS PENDANT LA SÉRIE ne sont pas ici, comme sur iOS :
          leurs icônes sont des formes dessinées, et c'est une phase à part. La
          base les attribue quand même — un trigger sur `attempts` —, donc rien
          n'est perdu.
        */
    }
}
