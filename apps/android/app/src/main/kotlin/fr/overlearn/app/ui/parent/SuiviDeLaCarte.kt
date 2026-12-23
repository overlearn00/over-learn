package fr.overlearn.app.ui.parent

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.enfant.PastilleDeBadge
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.parent.ApercuDEnfant
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LE SUIVI SUR LA CARTE D'UN ENFANT, dans l'ordre des questions du web : est-ce
 * qu'il travaille (dernière série, jours de suite), est-ce que ça avance (un
 * anneau par matière), qu'a-t-il gagné (ses trois derniers badges).
 */
@Composable
internal fun SuiviDeLaCarte(
    idDeLEnfant: String,
    apercu: ApercuDEnfant,
    matieres: List<Matiere>,
    langue: String,
    fuseau: String?,
) {
    val locale = OverlearnLocale.resolve(langue)
    Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
        if (apercu.activiteLue) {
            val date = Dates.jour(apercu.derniereActivite, locale, fuseau)
            Text(
                text = if (date.isEmpty()) {
                    texte("parent.overview.noActivity")
                } else {
                    texte("parent.overview.lastActivity", mapOf("date" to date))
                },
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.testTag(EtiquettesParent.derniereSerie(idDeLEnfant)),
            )
        }
        // « 0 jour de suite » n'apprend rien : la ligne n'existe que s'il y a une série.
        apercu.serie?.takeIf { it > 0 }?.let { jours ->
            Text(
                text = texte("child.home.streak", mapOf("days" to jours)),
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.testTag(EtiquettesParent.joursDeSuite(idDeLEnfant)),
            )
        }
    }

    val chiffres = apercu.chiffres
    if (chiffres != null && matieres.isNotEmpty()) {
        Row(
            modifier = Modifier.fillMaxWidth().padding(vertical = OverLearnSpace.stackXs),
            horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
        ) {
            matieres.forEachIndexed { rang, matiere ->
                val ligne = chiffres.parMatiere[matiere.code]
                AnneauDeMatiere(
                    libelle = matiere.nomCourt(langue),
                    legende = if (ligne == null) {
                        texte("parent.overview.subject.none")
                    } else {
                        texte(
                            "progress.ratio",
                            mapOf("correct" to ligne.solved, "total" to ligne.attempted),
                        )
                    },
                    trouvees = ligne?.solved ?: 0,
                    commencees = ligne?.attempted ?: 0,
                    rang = rang,
                    modifier = Modifier
                        .weight(1f)
                        .testTag(EtiquettesParent.anneau(idDeLEnfant, matiere.code)),
                )
            }
        }
    }

    if (apercu.derniersBadges.isNotEmpty()) {
        Column(
            modifier = Modifier.testTag(EtiquettesParent.derniersBadges(idDeLEnfant)),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
        ) {
            Text(
                text = texte("parent.overview.badges"),
                style = MaterialTheme.typography.labelLarge,
            )
            apercu.derniersBadges.forEach { PastilleDeBadge(it) }
        }
    }
}

/**
 * UN ANNEAU PAR MATIÈRE. Il ne porte jamais l'information seul : la phrase est
 * dessous, et c'est elle que TalkBack lit — le dessin est muet.
 */
@Composable
private fun AnneauDeMatiere(
    libelle: String,
    legende: String,
    trouvees: Int,
    commencees: Int,
    rang: Int,
    modifier: Modifier = Modifier,
) {
    val piste = LocalPalette.current.pisteDeMatiere(rang)
    val part = if (commencees > 0) (trouvees.toFloat() / commencees).coerceIn(0f, 1f) else 0f
    Column(
        modifier = modifier.semantics(mergeDescendants = true) {},
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stack2xs),
    ) {
        Canvas(modifier = Modifier.size(OverLearnSize.touchTarget)) {
            val epaisseur = OverLearnSize.trackHeight.toPx()
            val coin = Offset(epaisseur / 2, epaisseur / 2)
            val taille = Size(size.width - epaisseur, size.height - epaisseur)
            drawArc(
                color = piste.fond,
                startAngle = 0f,
                sweepAngle = 360f,
                useCenter = false,
                topLeft = coin,
                size = taille,
                style = Stroke(width = epaisseur),
            )
            // Rien à tracer à zéro : un bout arrondi de longueur nulle dessine
            // un point, qui se lit comme un début de progression.
            if (part > 0f) {
                drawArc(
                    color = piste.remplissage,
                    startAngle = -90f,
                    sweepAngle = 360f * part,
                    useCenter = false,
                    topLeft = coin,
                    size = taille,
                    style = Stroke(width = epaisseur, cap = StrokeCap.Round),
                )
            }
        }
        Text(
            text = libelle,
            style = MaterialTheme.typography.labelLarge,
            textAlign = TextAlign.Center,
        )
        Text(
            text = legende,
            style = MaterialTheme.typography.bodySmall,
            textAlign = TextAlign.Center,
        )
    }
}
