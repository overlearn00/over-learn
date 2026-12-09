package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import android.content.Intent
import android.net.Uri
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.enfant.LIGNES_DAIDE
import fr.overlearn.core.enfant.numeroComposable
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LA CARTE D'AIDE.
 *
 * Atteignable à tout moment depuis le mode enfant, sans condition. Elle ne
 * déclenche rien, n'alerte personne et ne journalise pas qui l'ouvre : aucune
 * tentative n'est enregistrée, aucune notification n'est créée. C'est le
 * pendant assumé d'une décision écrite : l'application ne détecte pas la
 * détresse d'un enfant, parce que détecter sans personne pour lire serait une
 * promesse qu'on ne tient pas. Alors on ne promet rien, et on donne les numéros
 * de ceux dont c'est le métier.
 *
 * ELLE NE LIT RIEN ET NE DÉPEND D'AUCUN APPEL RÉSEAU. C'est pour cela qu'elle
 * ne prend pas le modèle en paramètre : un écran d'aide doit s'ouvrir même
 * quand `daily_exercise` a échoué, même hors ligne, même si le modèle est en
 * erreur. Son seul état est « est-elle ouverte », et il vit dans la vue qui
 * l'ouvre.
 *
 * AUCUNE PORTE PARENTALE DEVANT LES NUMÉROS : demander un code à un enfant qui
 * veut appeler le 119 serait lui opposer l'adulte dont il cherche peut-être à
 * parler.
 */
@Composable
public fun AideEcran(onFermer: () -> Unit) {
    val contexte = LocalContext.current

    CadreDEcran(
        titre = texte("help.title"),
        intro = texte("help.intro"),
        etiquette = EtiquettesEnfant.AIDE,
        action = {
            LienSecondaire(
                libelle = texte("common.back"),
                onClick = onFermer,
                etiquetteDeTest = EtiquettesEnfant.AIDE_FERMER,
            )
        },
    ) {
        LIGNES_DAIDE.forEach { ligne ->
            val numero = texte(ligne.cleDuNumero)
            val intitule = texte(ligne.cleDeLIntitule)
            OutlinedButton(
                onClick = {
                    /*
                      L'APPEL PART PAR LE SYSTÈME, pas par l'application.
                      `ACTION_DIAL` ouvre le clavier avec le numéro déjà
                      composé : c'est l'enfant qui appuie sur « appeler », et
                      l'application n'a besoin d'aucune permission d'appel.
                      `ACTION_CALL`, lui, appellerait tout seul et demanderait
                      CALL_PHONE — une permission qu'on ne veut pas réclamer
                      dans une application pour enfants.
                    */
                    numeroComposable(numero)?.let { chiffres ->
                        contexte.startActivity(
                            Intent(Intent.ACTION_DIAL, Uri.parse("tel:$chiffres")),
                        )
                    }
                },
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = OverLearnSize.control)
                    .testTag(ligne.etiquetteDeTest)
                    // Le lecteur d'écran annonce le numéro ET ce qu'il est :
                    // « 119 » seul ne dit pas qui décroche.
                    .clearAndSetSemantics { contentDescription = "$numero, $intitule" },
            ) {
                Column(
                    modifier = Modifier.fillMaxWidth(),
                    verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
                ) {
                    Text(text = numero, style = MaterialTheme.typography.titleMedium)
                    Text(text = intitule, style = MaterialTheme.typography.bodyMedium)
                }
            }
        }

        Text(text = texte("help.note"), style = MaterialTheme.typography.bodySmall)
    }
}
