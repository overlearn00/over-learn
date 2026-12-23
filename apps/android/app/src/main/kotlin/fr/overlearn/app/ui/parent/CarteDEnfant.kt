package fr.overlearn.app.ui.parent

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.ui.enfant.AvatarDessine
import fr.overlearn.app.ui.enfant.TailleDAvatar
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.parent.ProfilEnfant

/**
 * L'AVATAR D'UN ENFANT SUR UNE CARTE — celui qu'il a composé, ou
 * le visage par défaut.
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
 * UN ENFANT QUI N'A RIEN COMPOSÉ A LE VISAGE PAR DÉFAUT, comme sur le site :
 * `avatar` est alors `null`, et le dessinateur reçoit un choix vide. Il pose sa
 * tête au teint 1, sans coiffure ni tenue — le visage que l'enfant voit déjà sur
 * son propre accueil. Même chose quand plus aucune pièce portée n'est publiée.
 *
 * LA TAILLE VIENT DES TOKENS, et par le même chemin que l'avatar de l'enfant :
 * [TailleDAvatar.PETIT] vaut `OverLearnSize.avatarSmall`. Aucun nombre en `dp`
 * n'est écrit ici.
 *
 * L'AVATAR NE S'ANNONCE PAS À TALKBACK.
 * C'est déjà la règle du produit, écrite dans `AvatarDessin.kt` et tenue par un
 * test : le prénom de l'enfant est écrit juste à côté et il est lu. Une image
 * qui se décrirait « avatar de Lina, cheveux longs, casquette » ferait entendre
 * trois choix de style avant chaque prénom, sur un écran dont tout le travail
 * est de faire choisir un prénom. L'enveloppe porte donc
 * [hideFromAccessibility] : le sous-arbre entier est sauté.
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
        AvatarDessine(
            choix = enfant.avatar ?: ChoixDAvatar(),
            formes = enfant.formesADessiner,
            taille = taille,
        )
    }
}
