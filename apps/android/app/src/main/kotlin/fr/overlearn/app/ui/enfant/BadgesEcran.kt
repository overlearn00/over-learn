package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Card
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.enfant.BadgeDeLEnfant
import fr.overlearn.core.vides.EtatDuContenu
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.core.vides.etatDuContenu
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LA GALERIE — gagnés ET à gagner, dans l'ordre rangé par `:core`.
 *
 * Les gagnés d'abord : montrer les gagnés SEULS cacherait ce qui reste à faire,
 * et un enfant ne travaille pas pour un objectif qu'il ignore. L'ordre est
 * partagé avec l'accueil et la progression, pour que le même badge ne soit pas
 * à deux places selon l'écran.
 *
 * LE COMPTE EST DIT EN MOTS, et positivement : « 1 badge gagné sur 5 » plutôt
 * qu'un pourcentage. Un enfant qui lit « 20 % » n'apprend rien sur ce qu'il
 * peut faire ensuite.
 *
 * AUCUN ACCENT CORAIL : cet écran ne fait rien avancer, il se regarde. Le seul
 * bouton est le retour, et il est secondaire.
 */
@Composable
public fun BadgesEcran(
    etat: EtatDesRecompenses,
    onFermer: () -> Unit,
) {
    CadreDEcran(
        titre = texte("badges.title"),
        etiquette = EtiquettesEnfant.BADGES,
        action = {
            LienSecondaire(
                libelle = texte("common.back"),
                onClick = onFermer,
                etiquetteDeTest = EtiquettesEnfant.BADGES_FERMER,
            )
        },
    ) {
        /*
          TROIS ÉTATS, ET ILS NE DISENT PAS LA MÊME CHOSE (lot A11).

          L'ÉCHEC d'abord, parce qu'il est le seul à exclure les deux autres :
          sans réponse, on ne sait pas s'il y a des badges. Puis le CHARGEMENT,
          un voyant et rien d'autre. Puis le VIDE, qui se nomme.

          L'ORDRE EST LA CORRECTION. Avant ce lot, cet écran écrivait « Aucun
          badge pour l'instant. Le premier arrive vite. » dès que la liste était
          vide — c'est-à-dire AUSSI pendant le chargement, et aussi après un
          refus. Un enfant qui en avait cinq lisait qu'il n'en avait aucun.
        */
        val refus = etat.cleDErreur
        if (refus != null) {
            Encart(texte(refus), etiquetteDeTest = EtiquettesEnfant.ERREUR)
            return@CadreDEcran
        }

        when (etatDuContenu(lu = etat.badgesLus, garni = etat.badges.isNotEmpty())) {
            EtatDuContenu.CHARGEMENT -> CircularProgressIndicator(
                modifier = Modifier.testTag(EtiquettesEnfant.CHARGEMENT),
            )

            EtatDuContenu.VIDE -> EtatVide(
                vide = VideNomme.BADGES_GALERIE,
                etiquetteDeTest = EtiquettesEnfant.BADGES_VIDE,
            )

            EtatDuContenu.GARNI -> {
                Text(
                    text = texte(
                        "badges.count",
                        mapOf(
                            "earned" to etat.badgesGagnes.size,
                            "total" to etat.badges.size,
                        ),
                    ),
                    style = MaterialTheme.typography.bodyMedium,
                    modifier = Modifier.testTag(EtiquettesEnfant.BADGES_COMPTE),
                )

                etat.badges.forEach { CarteDeBadge(it) }
            }
        }
    }
}

/**
 * UNE CARTE DE BADGE. Les deux états se distinguent au premier regard — la
 * vignette gagnée est pleine, l'objectif est au contour — ET en mots.
 *
 * LA CONDITION EST ÉCRITE DANS LES DEUX CAS, et elle vient de
 * `badges.description`, donc d'Aïda : un badge dont on ignore la règle n'est
 * pas un objectif, c'est une surprise.
 */
@Composable
private fun CarteDeBadge(badge: BadgeDeLEnfant) {
    val palette = LocalPalette.current
    Card(
        modifier = Modifier
            .fillMaxWidth()
            .testTag(EtiquettesEnfant.badge(badge.code)),
    ) {
        Column(
            modifier = Modifier.padding(OverLearnSpace.stackSm),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
        ) {
            Surface(
                color = if (badge.gagne) palette.surfaceCelebrate else palette.surfaceSunken,
                contentColor = if (badge.gagne) palette.textOnCelebrate else palette.textSecondary,
                shape = CircleShape,
                modifier = Modifier.size(OverLearnSize.touchTarget),
            ) {
                Column(
                    modifier = Modifier.padding(OverLearnSpace.stackXs),
                    verticalArrangement = Arrangement.Center,
                    horizontalAlignment = androidx.compose.ui.Alignment.CenterHorizontally,
                ) {
                    IconeDeBadge(badge.nomDIcone, OverLearnSize.iconLarge)
                }
            }

            Text(text = badge.nom, style = MaterialTheme.typography.titleMedium)
            Text(
                text = texte(badge.cleDeLEtat),
                style = MaterialTheme.typography.labelLarge,
            )
            if (badge.condition.isNotEmpty()) {
                Text(text = badge.condition, style = MaterialTheme.typography.bodyMedium)
            }
        }
    }
}
