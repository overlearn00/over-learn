package fr.overlearn.app.ui.enfant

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
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.enfant.ChoixDEntrainement
import fr.overlearn.core.enfant.OffreDeMatiere
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.designtokens.OverLearnComponent
import androidx.compose.foundation.layout.heightIn
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LE CHOIX D'UNE MATIÈRE — ce que la base a réellement à proposer.
 *
 * L'écran ne décide rien : il montre les matières publiées et, pour chacune, le
 * nombre de questions montrables AU NIVEAU DE L'ENFANT. Si l'écran annonce une
 * matière jouable, c'est qu'elle l'est.
 *
 * LE MUR D'ACCÈS REMPLACE LA LISTE : proposer des séries qu'on ne peut pas
 * ouvrir serait promettre pour rien. Et tant que le droit d'accès n'a pas été
 * lu, on ne montre NI la liste NI le mur — dire « l'abonnement a pris fin » sur
 * une lecture qui a échoué serait un mensonge.
 */
@Composable
public fun ChoixDeMatiereEcran(
    etat: EtatModeEnfant,
    onFermer: () -> Unit,
    /** Ouvrir une série : son genre (`practice` ou `placement`) et sa matière.
     *  Le niveau n'est pas annoncé — il vient de `children`. */
    onCommencer: (genre: String, codeDeMatiere: String?) -> Unit = { _, _ -> },
) {
    CadreDEcran(
        titre = texte("practice.title"),
        intro = texte("practice.choose.subject"),
        etiquette = EtiquettesEnfant.CHOIX,
        action = {
            LienSecondaire(
                libelle = texte("common.back"),
                onClick = onFermer,
                etiquetteDeTest = EtiquettesEnfant.CHOIX_FERMER,
            )
        },
    ) {
        etat.cleDErreur?.let {
            Encart(texte(it), etiquetteDeTest = EtiquettesEnfant.ERREUR)
        }

        when {
            etat.accesFerme -> MurDAcces()

            etat.choix == null -> CircularProgressIndicator(
                modifier = Modifier.testTag(EtiquettesEnfant.CHARGEMENT),
            )

            else -> ListeDesOffres(etat.choix!!, etat.langue, onCommencer)
        }
    }
}

@Composable
private fun ListeDesOffres(
    choix: ChoixDEntrainement,
    langue: String,
    onCommencer: (genre: String, codeDeMatiere: String?) -> Unit,
) {
    choix.offres.forEach { offre ->
        CarteDOffre(offre, langue) { onCommencer("practice", offre.matiere.code) }
    }

    /*
      LE TEST DE POSITIONNEMENT EST PROPOSÉ DANS LES DEUX CAS — liste complète
      ou matière déjà choisie : il ne dépend d'aucune matière, et un enfant qui
      arrive doit pouvoir le trouver.

      Sa présence n'est pas un réglage : c'est l'existence d'au moins un
      exercice `positioning` publié pour ce niveau.
    */
    if (choix.positionnementDisponible) {
        Card(
            onClick = { onCommencer("placement", null) },
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = OverLearnSize.touchTarget)
                .testTag(EtiquettesEnfant.POSITIONNEMENT),
        ) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
                verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
            ) {
                Text(
                    text = texte("practice.placement.title"),
                    style = MaterialTheme.typography.titleMedium,
                )
                Text(
                    text = texte("practice.placement.intro"),
                    style = MaterialTheme.typography.bodyMedium,
                )
                Text(
                    text = texte("practice.placement.start"),
                    style = MaterialTheme.typography.labelLarge,
                )
            }
        }
    }
}

/**
 * UNE MATIÈRE, AVEC CE QU'ELLE A.
 *
 * POURQUOI MONTRER UNE MATIÈRE VIDE plutôt que la cacher : cacher l'anglais
 * laisserait croire que l'anglais n'existe pas dans le produit ; le laisser
 * cliquable mènerait à un écran vide sans explication. On l'affiche donc, avec
 * sa phrase.
 *
 * CE QUI N'EST PAS LÀ, ET QUI EST ÉCRIT PLUTÔT QUE SUBI : le bouton qui ouvre
 * la série. Ouvrir une série, c'est `start_attempt_session` puis le lecteur
 * d'exercice — c'est A3b, après la fonction SQL de la série. Un bouton qui
 * n'ouvrirait rien serait pire qu'un bouton absent.
 */
@Composable
private fun CarteDOffre(offre: OffreDeMatiere, langue: String, onCommencer: () -> Unit) {
    /*
      UNE MATIÈRE VIDE N'EST PAS CLIQUABLE, et c'est tout le sens du compte.

      `jouable` vient d'une lecture de la base — les questions MONTRABLES au
      niveau de l'enfant. Rendre la carte cliquable sans cela ouvrirait une
      série sans question, qui s'afficherait aussitôt comme terminée.
    */
    val carte: @Composable (@Composable () -> Unit) -> Unit = { contenu ->
        if (offre.jouable) {
            Card(
                onClick = onCommencer,
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = OverLearnSize.touchTarget)
                    .testTag(EtiquettesEnfant.offre(offre.matiere.code)),
            ) { contenu() }
        } else {
            Card(
                modifier = Modifier
                    .fillMaxWidth()
                    .testTag(EtiquettesEnfant.offre(offre.matiere.code)),
            ) { contenu() }
        }
    }
    carte {
        Column(
            modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
        ) {
            Text(
                text = offre.matiere.nom(langue),
                style = MaterialTheme.typography.titleMedium,
            )
            if (offre.jouable) {
                Text(
                    text = texte("practice.start"),
                    style = MaterialTheme.typography.labelLarge,
                )
            } else {
                // LA MATIÈRE EST LÀ, ET ELLE EST VIDE. On le dit, parce qu'un
                // enfant qui ne voit rien conclut que c'est cassé — même
                // phrase et même place qu'iOS (`PracticeChooserView`).
                EtatVide(
                    vide = VideNomme.MATIERE_SANS_EXERCICE,
                    etiquetteDeTest = EtiquettesEnfant.offreVide(offre.matiere.code),
                )
            }
        }
    }
}

/**
 * LE MUR D'ACCÈS, VERSION ENFANT.
 *
 * Pas de prix, pas de bouton d'achat, pas de lien vers la facturation : un
 * enfant n'a rien à acheter, et lui montrer un tarif serait lui faire porter
 * une décision d'adulte. C'est aussi la règle des deux boutiques. On lui dit ce
 * qui est en pause, ce qui ne bouge pas, et à qui en parler.
 */
@Composable
private fun MurDAcces() {
    Card(modifier = Modifier.fillMaxWidth().testTag(EtiquettesEnfant.MUR_D_ACCES)) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
        ) {
            Text(text = texte("paywall.title"), style = MaterialTheme.typography.titleMedium)
            Text(text = texte("paywall.body"), style = MaterialTheme.typography.bodyLarge)
            Text(
                text = texte("paywall.ask.parent"),
                style = MaterialTheme.typography.bodyLarge,
            )
        }
    }
}
