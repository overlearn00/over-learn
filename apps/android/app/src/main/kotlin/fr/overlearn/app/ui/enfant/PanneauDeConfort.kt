package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.selection.selectable
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.enfant.CranDeConfort
import fr.overlearn.core.enfant.TailleNommee
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LES MORCEAUX COMMUNS AUX DEUX ÉCRANS DE CONFORT (lot A10).
 *
 * Le confort de lecture se règle à deux endroits : dans le lecteur
 * (`ReglagesDeLectureEcran`, lot A4) et sur l'écran que l'enfant ouvre depuis
 * son accueil (`ReglagesEnfantEcran`, ce lot). Les rangées sont écrites ICI,
 * une fois : deux copies auraient fini par ne plus proposer les mêmes crans, ni
 * les mêmes cibles, ni les mêmes annonces — et c'est l'enfant qui l'aurait
 * découvert, en ne retrouvant pas d'un écran à l'autre ce qu'il venait de
 * régler.
 *
 * LA LISTE DES CRANS, ELLE, EST DANS `:core` (`CranDeConfort`) et s'y prouve
 * sans appareil.
 */

/**
 * UN TITRE DE SECTION, ANNONCÉ COMME UN TITRE.
 *
 * `heading()` n'est pas une décoration : c'est ce qui permet à TalkBack de
 * SAUTER de section en section. Sans lui, un enfant qui navigue à l'oreille
 * parcourt l'écran bouton par bouton — et sur un écran de réglages, il entend
 * « A moins, bouton », « A plus, bouton », six fois de suite, sans jamais
 * savoir lequel règle quoi. Le titre est aussi ce qui donne leur contexte aux
 * deux gestes qui le suivent.
 */
@Composable
internal fun TitreDeSection(cle: String, etiquetteDeTest: String? = null) {
    Text(
        text = texte(cle),
        style = MaterialTheme.typography.titleMedium,
        modifier = Modifier
            .semantics { heading() }
            .then(if (etiquetteDeTest != null) Modifier.testTag(etiquetteDeTest) else Modifier),
    )
}

/**
 * UN CRAN DU CONFORT : son titre, et deux gestes.
 *
 * PAS DE CURSEUR, et c'est la décision d'iOS reprise telle quelle : un curseur
 * se manque au doigt, et la charte dys demande des cibles de 44 dp. Quatre
 * valeurs atteignables valent mieux qu'un rail de deux millimètres.
 *
 * AUCUNE BORNE, et c'est la décision d'Android : les deux boutons restent
 * actifs au bout de course. `set_reading_preferences` ramène la valeur, et
 * c'est CELLE-LÀ que l'écran affiche ensuite (ADR 0059). Le bout est un MUR,
 * pas une erreur — un enfant qui appuie encore ne doit pas voir un message.
 * iOS, lui, DÉSACTIVE le bouton au bout ; l'écart est écrit dans
 * `docs/android/parite-avec-ios.md`.
 *
 * CE QUE TALKBACK ANNONCE N'EST PAS CE QUI EST ÉCRIT. « A− » se voit à côté de
 * son titre ; lu seul, il ne dit rien. Les deux clés d'annonce
 * (`reading.size.smaller.label` / `.bigger.label`) sont celles qu'iOS pose déjà
 * sur ses quatre crans — y compris là où « Réduire le texte » est une
 * approximation pour un interligne. Reprendre l'approximation plutôt que
 * d'écrire un troisième texte laisse UN seul lot corriger les deux clients le
 * jour où Aïda tranchera.
 */
@Composable
internal fun CranDeConfortLigne(
    cran: CranDeConfort,
    onMoins: () -> Unit,
    onPlus: () -> Unit,
) {
    val annonceMoins = texte(CranDeConfort.CLE_MOINS_ANNONCE)
    val annoncePlus = texte(CranDeConfort.CLE_PLUS_ANNONCE)
    TitreDeSection(cran.cleDuTitre)
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineMd),
    ) {
        LienSecondaire(
            libelle = texte(CranDeConfort.CLE_MOINS),
            onClick = onMoins,
            etiquetteDeTest = EtiquettesEnfant.cranMoins(cran),
            modifier = Modifier.semantics { contentDescription = annonceMoins },
        )
        LienSecondaire(
            libelle = texte(CranDeConfort.CLE_PLUS),
            onClick = onPlus,
            etiquetteDeTest = EtiquettesEnfant.cranPlus(cran),
            modifier = Modifier.semantics { contentDescription = annoncePlus },
        )
    }
}

/**
 * UN CHOIX DANS UNE LISTE : une case ronde et son libellé.
 *
 * L'ÉTAT CHOISI NE TIENT PAS À LA COULEUR, et c'est la règle qui compte ici :
 * un enfant daltonien doit voir lequel est actif. La case de Material est
 * pleine quand elle est choisie et vide sinon — une DIFFÉRENCE DE FORME, qui
 * reste visible en noir et blanc. iOS, lui, habille le choix retenu d'un aplat
 * `chipBg` : c'est joli, et c'est de la couleur seule.
 *
 * `selectable(role = Role.RadioButton)` fait deux choses d'un coup : la cible
 * entière devient touchable — pas seulement la petite case — et TalkBack
 * annonce « sélectionné ». La case elle-même reçoit `onClick = null` pour que
 * la rangée ne soit pas annoncée deux fois.
 */
@Composable
internal fun ChoixEnListe(
    libelle: String,
    choisi: Boolean,
    onChoisir: () -> Unit,
    etiquetteDeTest: String,
    /**
     * LA FAMILLE DU LIBELLÉ, quand le libellé EST l'aperçu du choix.
     *
     * Le nom d'une police composé dans une autre police ne montre rien de ce
     * qu'on choisit : « OpenDyslexic » écrit en Lexend est un nom, pas un
     * aperçu. Nulle part ailleurs ce paramètre ne sert — les thèmes, eux, se
     * voient par l'écran entier.
     */
    famille: FontFamily? = null,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = OverLearnSize.touchTarget)
            .selectable(selected = choisi, onClick = onChoisir, role = Role.RadioButton)
            .testTag(etiquetteDeTest),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
    ) {
        RadioButton(selected = choisi, onClick = null)
        Text(
            text = libelle,
            style = MaterialTheme.typography.bodyLarge.let {
                if (famille == null) it else it.copy(fontFamily = famille)
            },
        )
    }
}

/**
 * LES CRANS OFFERTS, DANS L'ORDRE, chacun avec ses deux gestes.
 *
 * `onCran` reçoit le cran et le PAS demandé (−1 ou +1) : c'est le modèle de
 * lecture qui traduit cela en champ du confort, une seule fois, pour les deux
 * écrans (`LectureViewModel.regler`).
 */
@Composable
internal fun ColumnCransDeConfort(
    voixDisponible: Boolean,
    /** La taille en place et le choix par son nom. `null` : les gestes seuls. */
    taille: Double? = null,
    onTaille: (Double) -> Unit = {},
    onCran: (CranDeConfort, Double) -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
        CranDeConfort.offerts(voixDisponible).forEach { cran ->
            CranDeConfortLigne(
                cran = cran,
                onMoins = { onCran(cran, -1.0) },
                onPlus = { onCran(cran, 1.0) },
            )
            if (cran == CranDeConfort.TAILLE && taille != null) {
                val enPlace = TailleNommee.depuis(taille)
                TailleNommee.entries.forEach { nommee ->
                    ChoixEnListe(
                        libelle = texte(nommee.cle),
                        choisi = nommee == enPlace,
                        onChoisir = { onTaille(nommee.valeur) },
                        etiquetteDeTest = EtiquettesEnfant.confortTaille(nommee),
                    )
                }
            }
        }
    }
}
