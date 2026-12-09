package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.enfant.CategorieDAvatar
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.enfant.PieceDAvatar
import fr.overlearn.designtokens.OverLearnComponent
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * CONSTRUIRE SON AVATAR — l'aperçu suit la sélection, la base garde la vérité.
 *
 * L'APERÇU EST LOCAL, ET C'EST TOUT CE QUI EST LOCAL. Toucher une pièce change
 * le dessin tout de suite : un enfant qui attendrait un aller-retour réseau à
 * chaque essai n'essaierait pas. Mais rien n'est enregistré avant
 * « Enregistrer », et ce qui est enregistré est RELU — l'écran montre ce que la
 * base a gardé, pas ce qu'on croit avoir envoyé.
 *
 * AUCUN CONTRÔLE DE DÉBLOCAGE ICI. `set_child_avatar` refuse une pièce non
 * gagnée, inconnue ou rangée dans la mauvaise catégorie, et le réglage qui peut
 * tout ouvrir (`avatar_unlock_mode`) vit en base. Le verrou affiché sur une
 * pièce est de l'INFORMATION, pas une barrière : il dit quel badge l'ouvre.
 *
 * LES PIÈCES VERROUILLÉES RESTENT VISIBLES ET DÉSACTIVÉES, avec le nom du
 * badge. Les cacher ferait disparaître l'objectif (ADR 0051).
 *
 * UN SEUL ACCENT : « Enregistrer ». Pas de corail sur la pièce choisie — elle
 * se distingue par son aplat de pastille et par l'état que le lecteur d'écran
 * annonce.
 */
@Composable
public fun AvatarEcran(
    etat: EtatDesRecompenses,
    onEnregistrer: (ChoixDAvatar) -> Unit,
    onFermer: () -> Unit,
    avecLesDefauts: (ChoixDAvatar) -> ChoixDAvatar,
) {
    /*
      LE CHOIX EN COURS D'ÉDITION part de ce que la base a rendu, et il n'y
      retourne qu'à l'enregistrement. `repris` évite qu'une relecture écrase les
      essais en cours : sans lui, chaque réponse du réseau remettrait l'enfant
      sur son ancien avatar au milieu d'un essai.
    */
    var choix by remember { mutableStateOf<ChoixDAvatar?>(null) }
    var repris by remember { mutableStateOf(false) }

    if (!repris && etat.pieces.isNotEmpty()) {
        choix = avecLesDefauts(etat.choixPorte)
        repris = true
    }
    val courant = choix ?: etat.choixPorte

    CadreDEcran(
        titre = texte("avatar.title"),
        etiquette = EtiquettesEnfant.AVATAR,
        action = {
            /*
              LE MESSAGE VA AVEC LE BOUTON, PAS EN HAUT DE LA LISTE.

              C'est la règle que `CadreDEcran` écrit déjà pour les réglages :
              au moment du geste, le regard est sur l'action. Or le catalogue
              fait plusieurs écrans de haut — un « c'est enregistré » posé tout
              en haut n'aurait été vu par personne, et la recette ne le voyait
              pas non plus (le 2026-12-09).
            */
            etat.cleDErreur?.let { Encart(texte(it), etiquetteDeTest = EtiquettesEnfant.ERREUR) }
            etat.cleDeSucces?.let {
                Encart(texte(it), erreur = false, etiquetteDeTest = EtiquettesEnfant.SUCCES)
            }
            BoutonPrincipal(
                libelle = texte("common.save"),
                onClick = { onEnregistrer(courant) },
                actif = !etat.enCoursDEcriture,
                etiquetteDeTest = EtiquettesEnfant.AVATAR_ENREGISTRER,
            )
            LienSecondaire(
                libelle = texte("common.back"),
                onClick = onFermer,
                etiquetteDeTest = EtiquettesEnfant.AVATAR_FERMER,
            )
        },
    ) {
        Apercu(courant, etat.formes)

        CategorieDAvatar.entries.forEach { categorie ->
            Categorie(
                categorie = categorie,
                pieces = etat.pieces.filter { it.categorie == categorie },
                choisie = courant[categorie],
                enCours = etat.enCoursDEcriture,
                onChoisir = { cle -> choix = courant.avec(categorie, cle) },
            )
        }
    }
}

/**
 * L'APERÇU, EN GRAND. La phrase en dessous vient de `ui_strings` : un dessin
 * sans texte ne dit rien à un lecteur d'écran, et celui-ci est décoratif — la
 * carte porte le nom, pas le tracé.
 */
@Composable
private fun Apercu(choix: ChoixDAvatar, formes: Map<String, String>) {
    Card(modifier = Modifier.fillMaxWidth().testTag(EtiquettesEnfant.AVATAR_APERCU)) {
        Column(
            modifier = Modifier.padding(OverLearnSpace.stackSm),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
        ) {
            AvatarDessine(choix = choix, formes = formes, taille = TailleDAvatar.GRAND)
            Text(text = texte("avatar.preview"), style = MaterialTheme.typography.bodyMedium)
        }
    }
}

/**
 * UNE CATÉGORIE ET SES PIÈCES, l'une sous l'autre : des pastilles côte à côte
 * tomberaient sous la cible tactile de 44 dp dès qu'un libellé est long.
 */
@Composable
private fun Categorie(
    categorie: CategorieDAvatar,
    pieces: List<PieceDAvatar>,
    choisie: String?,
    enCours: Boolean,
    onChoisir: (String?) -> Unit,
) {
    if (pieces.isEmpty()) return

    Text(text = texte(categorie.cleDuNom), style = MaterialTheme.typography.titleMedium)

    // « Aucune » n'existe que pour les catégories qui peuvent rester vides : ne
    // pas porter de chapeau est une décision, être sans teint est un trou.
    if (!categorie.toujoursRemplie) {
        Piece(
            libelle = texte("avatar.none"),
            condition = "",
            choisie = choisie == null,
            ouverte = true,
            enCours = enCours,
            etiquette = EtiquettesEnfant.pieceAucune(categorie.code),
            onClick = { onChoisir(null) },
        )
    }

    pieces.forEach { piece ->
        Piece(
            libelle = piece.nom,
            condition = if (piece.ouverte) {
                ""
            } else {
                texte("avatar.locked.short", mapOf("badge" to piece.nomDuBadge))
            },
            choisie = choisie == piece.cleDeLaPiece,
            ouverte = piece.ouverte,
            enCours = enCours,
            etiquette = EtiquettesEnfant.piece(piece.cleDeLaPiece),
            onClick = { onChoisir(piece.cleDeLaPiece) },
        )
    }
}

/**
 * UNE PIÈCE : son nom, son état, et sa condition quand elle est fermée.
 *
 * L'ÉTAT N'EST PAS PORTÉ PAR LA SEULE COULEUR : la pièce choisie est sur un
 * aplat de pastille, les autres sur le fond creux, et le lecteur d'écran
 * l'annonce comme sélectionnée. Un enfant daltonien doit pouvoir dire laquelle
 * il porte.
 */
@Composable
private fun Piece(
    libelle: String,
    condition: String,
    choisie: Boolean,
    ouverte: Boolean,
    enCours: Boolean,
    etiquette: String,
    onClick: () -> Unit,
) {
    val palette = LocalPalette.current
    Surface(
        onClick = onClick,
        enabled = ouverte && !enCours,
        color = if (choisie) palette.chipBg else palette.surfaceSunken,
        contentColor = when {
            !ouverte -> palette.textSecondary
            choisie -> palette.chipFg
            else -> palette.textPrimary
        },
        shape = RoundedCornerShape(OverLearnComponent.buttonRadius),
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = OverLearnSize.touchTarget)
            .semantics { selected = choisie }
            .testTag(etiquette),
    ) {
        Column(
            modifier = Modifier.padding(
                horizontal = OverLearnComponent.buttonPaddingInline,
                vertical = OverLearnComponent.buttonPaddingBlock,
            ),
        ) {
            Text(text = libelle, style = MaterialTheme.typography.bodyLarge)
            if (condition.isNotEmpty()) {
                Text(text = condition, style = MaterialTheme.typography.labelLarge)
            }
        }
    }
}
