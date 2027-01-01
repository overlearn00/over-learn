package fr.overlearn.app.ui.parent

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Card
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.Numbers
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.parent.LigneDePositionnement
import fr.overlearn.core.parent.NiveauScolaire
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LA PROGRESSION D'UN ENFANT, POUR SON PARENT — le pendant de
 * `/espace-parent/enfants/[id]/progres`.
 *
 * Ce qui n'y est PAS : le détail des réponses. La base le ferme, et la note du
 * bas le dit au parent : un enfant qui se sait relu réponse par réponse n'ose
 * plus se tromper.
 */
@Composable
public fun ProgresDeLEnfantEcran(
    prenom: String,
    progres: ProgresDUnEnfant,
    matieres: List<Matiere>,
    niveaux: List<NiveauScolaire>,
    langue: String,
    fuseau: String?,
    onRetour: () -> Unit,
) {
    val locale = OverlearnLocale.resolve(langue)
    CadreDEcran(
        titre = texte("progress.parent.title", mapOf("name" to prenom)),
        etiquette = EtiquettesParent.PROGRES,
        action = {
            LienSecondaire(
                libelle = texte("common.back"),
                onClick = onRetour,
                etiquetteDeTest = EtiquettesParent.PROGRES_FERMER,
            )
        },
    ) {
        progres.cleDErreur?.let { Encart(texte(it), etiquetteDeTest = EtiquettesParent.ERREUR) }

        val chiffres = progres.chiffres
        when {
            chiffres == null -> if (progres.cleDErreur == null) {
                CircularProgressIndicator(
                    modifier = Modifier.testTag(EtiquettesParent.CHARGEMENT),
                )
            }

            chiffres.questionsCommencees == 0 -> EtatVide(
                vide = VideNomme.PROGRES_DU_PARENT,
                etiquetteDeTest = EtiquettesParent.PROGRES_VIDE,
            )

            else -> {
                LesQuatreChiffres(chiffres, locale)
                ParMatiere(chiffres, matieres, langue)
                ARevoir(progres, matieres, langue)
            }
        }

        if (progres.positionnementLu) {
            Bloc(etiquette = EtiquettesParent.PROGRES_POSITIONNEMENT) {
                Titre(texte("placement.title"))
                Text(
                    text = leTestPasse(progres.positionnement, niveaux, langue, fuseau),
                    style = MaterialTheme.typography.bodyLarge,
                )
            }
        }
        Text(
            text = texte("progress.aggregate.note"),
            style = MaterialTheme.typography.bodyMedium,
        )
    }
}

/** Le niveau conseillé, sinon la date du test, sinon « aucun test ». */
@Composable
private fun leTestPasse(
    test: LigneDePositionnement?,
    niveaux: List<NiveauScolaire>,
    langue: String,
    fuseau: String?,
): String {
    test?.niveauSuggere?.let { code ->
        val nom = niveaux.firstOrNull { it.code == code }?.nom(langue) ?: code
        return texte("placement.suggestion", mapOf("level" to nom))
    }
    val jour = Dates.jourLong(test?.termineLe, OverlearnLocale.resolve(langue), fuseau)
    return if (jour.isEmpty()) {
        texte("placement.none")
    } else {
        texte("placement.taken", mapOf("date" to jour))
    }
}

@Composable
private fun LesQuatreChiffres(chiffres: ChiffresDeLEnfant, locale: OverlearnLocale) {
    listOf(
        "progress.answered" to Numbers.format(chiffres.questionsCommencees.toLong(), locale),
        "progress.correct" to Numbers.format(chiffres.trouvees.toLong(), locale),
        "progress.without.hints" to Numbers.format(chiffres.trouveesSansAide.toLong(), locale),
        "progress.minutes" to Numbers.format(chiffres.minutes, locale),
    ).forEach { (cle, valeur) ->
        Bloc(etiquette = EtiquettesParent.chiffre(cle)) {
            Text(text = texte(cle), style = MaterialTheme.typography.labelLarge)
            Text(text = valeur, style = MaterialTheme.typography.displayMedium)
        }
    }
}

/** Dans l'ordre des matières de la base, et seulement celles commencées. */
@Composable
private fun ParMatiere(chiffres: ChiffresDeLEnfant, matieres: List<Matiere>, langue: String) {
    val commencees = matieres.filter { chiffres.parMatiere.containsKey(it.code) }
    if (commencees.isEmpty()) return
    Titre(texte("progress.by.subject"))
    commencees.forEach { matiere ->
        val ligne = chiffres.parMatiere.getValue(matiere.code)
        Bloc {
            Text(text = matiere.nom(langue), style = MaterialTheme.typography.titleMedium)
            Text(
                text = texte(
                    "progress.ratio",
                    mapOf("correct" to ligne.solved, "total" to ligne.attempted),
                ),
                style = MaterialTheme.typography.bodyMedium,
            )
        }
    }
}

@Composable
private fun ARevoir(progres: ProgresDUnEnfant, matieres: List<Matiere>, langue: String) {
    if (progres.aRevoir.isEmpty()) return
    Titre(texte("progress.review.title"))
    Text(text = texte("progress.review.intro"), style = MaterialTheme.typography.bodyLarge)
    progres.aRevoir.forEach { question ->
        Bloc {
            matieres.firstOrNull { it.code == question.codeDeMatiere }?.let {
                Text(text = it.nom(langue), style = MaterialTheme.typography.titleMedium)
            }
            Text(text = question.consigne, style = MaterialTheme.typography.bodyLarge)
        }
    }
}

@Composable
private fun Titre(libelle: String) {
    Text(
        text = libelle,
        style = MaterialTheme.typography.titleMedium,
        modifier = Modifier.semantics { heading() },
    )
}

@Composable
private fun Bloc(etiquette: String? = null, contenu: @Composable () -> Unit) {
    val base = Modifier.fillMaxWidth()
    Card(modifier = if (etiquette == null) base else base.testTag(etiquette)) {
        Column(
            modifier = Modifier.padding(OverLearnSpace.stackSm),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
        ) { contenu() }
    }
}
