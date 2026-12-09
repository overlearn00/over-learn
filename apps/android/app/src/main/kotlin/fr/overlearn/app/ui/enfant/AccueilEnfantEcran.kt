package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.enfant.ExerciceDuJour
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.designtokens.OverLearnComponent
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * L'ACCUEIL DE L'ÉLÈVE.
 *
 * L'EXERCICE DU JOUR EST EN PREMIER, et c'est une correction que le web a déjà
 * faite : sur un téléphone, l'avatar, la série et les badges occupaient le
 * premier écran, et « Exercice du jour » arrivait après — l'élève devait faire
 * défiler pour trouver la seule chose qu'il vient faire.
 *
 * UNE SEULE SALUTATION, celle qui porte le prénom. « Bonjour » puis « Salut
 * Lina » disaient deux fois la même chose, à deux tailles.
 *
 * UN SEUL ACCENT : le corail n'habille que le bouton qui commence. L'aide et la
 * sortie sont au contour — sur l'écran d'un enfant, rien ne doit attirer l'œil
 * vers la sortie, et l'aide doit être trouvable sans être criarde.
 */
@Composable
public fun AccueilEnfantEcran(
    prenom: String,
    niveau: String,
    etat: EtatModeEnfant,
    onEntrainement: (codeDeMatiere: String?) -> Unit,
    /**
     * COMMENCER LA SÉRIE DU JOUR, sans repasser par le choix de matière.
     *
     * La carte du jour dit déjà quelle matière, combien de questions et combien
     * de minutes : rouvrir un écran pour faire rechoisir ce qui est écrit
     * au-dessus serait un geste de plus pour rien. Les pastilles « Mes
     * matières », elles, mènent bien au choix : là, rien n'est encore décidé.
     */
    onCommencerLaSerie: (codeDeMatiere: String?) -> Unit,
    /** Ouvrir l'onglet « Cours » : la bibliothèque de textes et de leçons. */
    onCours: () -> Unit,
    onAide: () -> Unit,
    onSortir: () -> Unit,
) {
    CadreDEcran(
        titre = texte("child.home.greeting", mapOf("name" to prenom)),
        etiquette = EtiquettesEnfant.ACCUEIL,
        action = {
            // L'AIDE RESTE SUR L'ÉCRAN, hors de tout menu : une aide qu'il faut
            // d'abord trouver ne sert à personne. C'est le seul chemin dont on
            // peut avoir besoin dans l'urgence.
            LienSecondaire(
                libelle = texte("help.menu"),
                onClick = onAide,
                etiquetteDeTest = EtiquettesEnfant.AIDE_OUVRIR,
            )
            LienSecondaire(
                libelle = texte("child.home.exit"),
                onClick = onSortir,
                etiquetteDeTest = EtiquettesEnfant.SORTIR,
            )
        },
    ) {
        Text(
            text = texte("child.home.level", mapOf("level" to niveau)),
            style = MaterialTheme.typography.bodyLarge,
            modifier = Modifier.testTag(EtiquettesEnfant.SALUTATION),
        )

        etat.cleDErreur?.let {
            Encart(texte(it), etiquetteDeTest = EtiquettesEnfant.ERREUR)
        }

        CarteDuJour(
            duJour = etat.exerciceDuJour,
            nomDeMatiere = etat::nomDeMatiere,
            onCommencer = onCommencerLaSerie,
        )

        /*
          L'ENTRÉE DES COURS EST UNE CARTE, PAS UN BOUTON CORAIL.

          La charte ne tolère qu'un accent par écran, et sur l'accueil il
          habille déjà « Commencer » : c'est l'exercice du jour qui fait
          avancer. Lire un cours est une autre proposition, offerte et non
          poussée — une seconde carte corail aurait mis les deux à égalité et
          l'œil n'aurait plus su où aller.
        */
        Card(
            onClick = onCours,
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = OverLearnSize.touchTarget)
                .testTag(EtiquettesEnfant.COURS_OUVRIR),
        ) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
                verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
            ) {
                Text(
                    text = texte("courses.title"),
                    style = MaterialTheme.typography.titleMedium,
                )
                Text(
                    text = texte("courses.intro"),
                    style = MaterialTheme.typography.bodyMedium,
                )
            }
        }

        if (etat.matieres.isNotEmpty()) {
            Text(
                text = texte("child.home.subjects"),
                style = MaterialTheme.typography.titleMedium,
            )
            PastillesDeMatieres(
                matieres = etat.matieres,
                langue = etat.langue,
                onMatiere = onEntrainement,
            )
        }
    }
}

/**
 * L'EXERCICE DU JOUR — trois états, et ils ne disent pas la même chose.
 *
 * Il y a une série à faire, elle est déjà faite (on en propose une autre), ou
 * rien n'est publié pour ce niveau. L'état « fait » existe parce qu'il
 * manquait : l'accueil reproposait « Commencer » comme si la série du jour
 * n'avait pas eu lieu, et l'élève qui venait de finir n'avait aucun retour.
 *
 * Les trois états viennent de `daily_exercise` — `available` et `done_today` —,
 * jamais d'un calcul local : « aujourd'hui » est le jour de la FAMILLE, dans
 * son fuseau et sur l'heure applicative.
 */
@Composable
private fun CarteDuJour(
    duJour: ExerciceDuJour?,
    nomDeMatiere: (String?) -> String,
    onCommencer: (String?) -> Unit,
) {
    Card(modifier = Modifier.fillMaxWidth().testTag(EtiquettesEnfant.CARTE_DU_JOUR)) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
        ) {
            Text(
                text = texte("child.home.daily"),
                style = MaterialTheme.typography.labelLarge,
            )

            when {
                duJour == null -> Unit

                !duJour.disponible -> Text(
                    text = texte("child.home.daily.empty"),
                    style = MaterialTheme.typography.bodyLarge,
                )

                duJour.faitAujourdHui -> {
                    Text(
                        text = texte("child.home.daily.done"),
                        style = MaterialTheme.typography.labelLarge,
                        modifier = Modifier.testTag(EtiquettesEnfant.FAIT_AUJOURD_HUI),
                    )
                    Text(
                        text = texte("child.home.daily.another"),
                        style = MaterialTheme.typography.titleMedium,
                    )
                    Text(
                        text = texte(
                            "child.home.daily.another.meta",
                            mapOf("subject" to nomDeMatiere(duJour.codeDeMatiere)),
                        ),
                        style = MaterialTheme.typography.bodyMedium,
                    )
                    BoutonDuJour(duJour, onCommencer)
                }

                else -> {
                    Text(
                        text = texte(
                            "child.home.daily.title",
                            mapOf("subject" to nomDeMatiere(duJour.codeDeMatiere)),
                        ),
                        style = MaterialTheme.typography.titleMedium,
                    )
                    // LE COMPTE ET LA DURÉE NE SONT ÉCRITS QUE S'ILS EXISTENT :
                    // `daily_exercise` ne les rend pas quand rien n'est publié,
                    // et un zéro inventé donnerait « 0 question · environ
                    // 0 min ».
                    val questions = duJour.nombreDeQuestions
                    val minutes = duJour.minutes
                    if (questions != null && minutes != null) {
                        Text(
                            text = texte(
                                "child.home.daily.meta",
                                mapOf("count" to questions, "minutes" to minutes),
                            ),
                            style = MaterialTheme.typography.bodyMedium,
                        )
                    }
                    BoutonDuJour(duJour, onCommencer)
                }
            }
        }
    }
}

@Composable
private fun BoutonDuJour(duJour: ExerciceDuJour, onCommencer: (String?) -> Unit) {
    BoutonPrincipal(
        libelle = texte("practice.start"),
        onClick = { onCommencer(duJour.codeDeMatiere) },
        etiquetteDeTest = EtiquettesEnfant.COMMENCER,
    )
}

/**
 * « MES MATIÈRES » : des pastilles, et elles mènent au choix déjà filtré.
 *
 * L'enfant qui touche « Français » ne doit pas rechoisir sa matière de l'autre
 * côté.
 */
@Composable
private fun PastillesDeMatieres(
    matieres: List<Matiere>,
    langue: String,
    onMatiere: (String) -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .horizontalScroll(rememberScrollState())
            .testTag(EtiquettesEnfant.MATIERES),
        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
    ) {
        matieres.forEach { matiere ->
            LienSecondaire(
                libelle = matiere.nomCourt(langue),
                onClick = { onMatiere(matiere.code) },
                etiquetteDeTest = EtiquettesEnfant.matiere(matiere.code),
                modifier = Modifier.heightIn(min = OverLearnSize.touchTarget),
            )
        }
    }
}
