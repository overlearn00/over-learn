package fr.overlearn.app.ui.parent

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.ui.enfant.AvatarDessine
import fr.overlearn.app.ui.enfant.TailleDAvatar
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.designtokens.OverLearnShape

/**
 * L'AVATAR D'UN ENFANT SUR UNE CARTE — celui qu'il a composé, ou le rond.
 *
 * LE DÉFAUT QUE CE FICHIER CORRIGE. Les deux écrans qui présentent un enfant —
 * l'espace parent et « Qui joue ? » — n'affichaient que son prénom et son
 * niveau. L'enfant compose son avatar dans l'éditeur, le retrouve sur son
 * accueil, et ne le retrouvait nulle part là où son parent le regarde.
 *
 * LA RAISON ÉTAIT EN BASE, ET ELLE A CHANGÉ. `children_for_device()` ne rendait
 * pas `children.avatar` : une carte qui aurait voulu dessiner l'avatar devait
 * faire un SECOND appel, et relire `avatar_items` elle-même. Le lot J
 * (`20261209190000_children_for_device_avatar.sql`) a ajouté les DEUX champs que
 * les trois clients dessinent — le choix de l'enfant et la table des formes de
 * ses pièces publiées — dans la MÊME réponse. La carte n'a donc rien de plus à
 * demander, et ce fichier ne lit aucune table.
 *
 * ON NE DESSINE PAS UNE DEUXIÈME FOIS. [AvatarDessine] existe depuis le lot A5
 * et sert l'éditeur de l'enfant ; il prend exactement le couple que la base rend
 * maintenant (`choix` + `formes`). Redessiner les pièces ici en ferait un
 * QUATRIÈME jeu de géométries, que la barrière `avatar-vocabulaire` ne compare
 * pas — elle compare le web, iOS et Android, pas deux écrans d'Android entre
 * eux. Une coiffure retouchée d'un seul côté se verrait alors sur l'accueil et
 * pas sur la carte, sans que rien n'échoue.
 *
 * LE ROND N'EST PAS UN PLACEHOLDER, C'EST UN ÉTAT. Un enfant qui n'a rien
 * composé a `avatar` à `null`, et c'est le cas de tout le monde au premier
 * lancement : `null` n'est pas une erreur, et la carte ne doit pas montrer un
 * trou. Ses deux couleurs sont celles de l'avatar lui-même (`avatar.bg`,
 * `avatar.outline`) : il se lit comme un avatar vide, pas comme une pièce
 * manquante. Même décision et mêmes tokens que `ChildAvatarPlaceholder` sur iOS.
 *
 * AUCUN DÉFAUT N'EST INVENTÉ. On ne dessine jamais un avatar à partir de pièces
 * supposées : ce serait un portrait qui n'est pas le sien. Le choix entre les
 * deux branches est une LECTURE de ce que la base dit, pas une règle.
 *
 * `formesDeLAvatar` À `null` ALORS QUE `avatar` EXISTE EST UN CAS RÉEL, et il
 * est distinct : Aïda peut repasser en brouillon une pièce que des enfants
 * portent déjà. Le choix reste en base, plus rien n'est publié, et le
 * dessinateur reçoit une table vide : il retombe sur ses défauts (teint 1, pas
 * de coiffure), comme sur le web et sur iOS. C'est un portrait appauvri, pas un
 * rond — parce que l'enfant A composé quelque chose, et que la carte n'a pas à
 * effacer ce fait.
 *
 * LA TAILLE VIENT DES TOKENS, et par le même chemin que l'avatar de l'enfant :
 * [TailleDAvatar.PETIT] vaut `OverLearnSize.avatarSmall`. Le rond prend
 * exactement la place qu'aurait prise le portrait — une carte ne change pas de
 * hauteur selon qu'un enfant a composé son avatar ou non. Aucun nombre en `dp`
 * n'est écrit ici.
 *
 * L'AVATAR NE S'ANNONCE PAS À TALKBACK, et les deux branches sont muettes.
 * C'est déjà la règle du produit, écrite dans `AvatarDessin.kt` et tenue par un
 * test : le prénom de l'enfant est écrit juste à côté et il est lu. Une image
 * qui se décrirait « avatar de Lina, cheveux longs, casquette » ferait entendre
 * trois choix de style avant chaque prénom, sur un écran dont tout le travail
 * est de faire choisir un prénom. L'enveloppe porte donc
 * [hideFromAccessibility] : le sous-arbre entier est sauté, quelle que soit la
 * branche prise.
 *
 * L'ÉTIQUETTE DE TEST, ELLE, RESTE. Elle n'est annoncée par rien — un nœud sans
 * texte ni rôle n'est pas lu — et elle est le seul moyen pour un test
 * d'EXIGER le dessin : un `Canvas` n'a pas de texte à chercher. Les tests
 * instrumentés capturent ce rectangle-là et comptent ses couleurs. Sans elle,
 * un écran vide passerait pour une preuve, ce qui est arrivé sur ce dépôt.
 *
 * UN SEUL ACCENT PAR ÉCRAN, et cette pièce n'en porte aucun. Le corail reste au
 * bouton qui fait avancer. L'avatar porte les couleurs que l'ENFANT a choisies,
 * qui viennent des tokens `avatar.*`, `skin.*`, `hair.*` et `outfit.*`.
 */
@Composable
public fun AvatarDeLaCarte(
    enfant: ProfilEnfant,
    taille: TailleDAvatar = TailleDAvatar.PETIT,
    modifier: Modifier = Modifier,
) {
    Box(
        modifier = modifier
            .size(taille.cote)
            .testTag(EtiquettesParent.avatarDeLEnfant(enfant.id))
            .semantics { hideFromAccessibility() },
    ) {
        val choix = enfant.avatar
        if (choix != null) {
            AvatarDessine(choix = choix, formes = enfant.formesADessiner, taille = taille)
        } else {
            RondDAvatar(taille = taille)
        }
    }
}

/**
 * LE ROND D'UN ENFANT QUI N'A PAS ENCORE COMPOSÉ SON AVATAR.
 *
 * Un disque plein et son contour, aux deux couleurs de l'avatar. Il est dessiné
 * au `Canvas` et non posé en `Modifier.background(CircleShape)` pour une raison
 * de parité : le cadre de [AvatarDessine] est un cercle du même diamètre, tracé
 * de la même façon, et les deux branches doivent occuper le même disque au pixel
 * près — sinon la carte bougerait selon l'enfant.
 */
@Composable
private fun RondDAvatar(taille: TailleDAvatar) {
    val palette = LocalPalette.current
    Canvas(modifier = Modifier.size(taille.cote)) {
        val rayon = size.minDimension / 2f
        val centre = androidx.compose.ui.geometry.Offset(rayon, rayon)
        drawCircle(color = palette.avatarBg, radius = rayon, center = centre)
        // Le contour est posé EN DEDANS, d'un demi-trait : un trait centré sur
        // le bord sortirait du disque et serait rogné par la carte.
        val trait = OverLearnShape.borderHairline.toPx()
        drawCircle(
            color = palette.avatarOutline,
            radius = (rayon - trait / 2f).coerceAtLeast(trait),
            center = centre,
            style = Stroke(width = trait),
        )
    }
}
