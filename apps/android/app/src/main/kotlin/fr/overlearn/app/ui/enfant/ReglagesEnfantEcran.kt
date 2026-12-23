package fr.overlearn.app.ui.enfant

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.enfant.CLE_VOIX_ABSENTE
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.CranDeConfort
import fr.overlearn.core.enfant.EtatDeLaVoix
import fr.overlearn.core.enfant.MotDeLecture
import fr.overlearn.core.enfant.PoliceDeLecture

/**
 * « MON CONFORT DE LECTURE » — L'ÉCRAN DE L'ENFANT (lot A10).
 *
 * POURQUOI CET ÉCRAN EXISTE. Sur Android, le confort de lecture ne vivait que
 * DANS un texte ouvert, et le thème que dans l'espace parent, derrière le code
 * parental. Un enfant ne pouvait donc pas régler sa lecture AVANT de lire : il
 * devait ouvrir un texte, se débattre avec, puis régler — et un enfant qui lit
 * mal en sombre devait appeler un adulte. Pour un enfant dys, c'est l'ordre
 * inverse de celui qu'il faudrait, et le web ne demande ni l'un ni l'autre
 * (`/enfant/reglages`). iOS l'a corrigé avec `ChildSettingsView` ; voici son
 * équivalent.
 *
 * CE QUI PART EN BASE, ET CE QUI RESTE SUR L'APPAREIL. Le confort part en base
 * (`set_reading_preferences`, ADR 0059), donc il suit l'enfant d'un appareil à
 * l'autre et jusqu'au site — c'est tout l'intérêt d'un backend partagé, et
 * c'est ce que `child.settings.intro` PROMET à l'enfant. Le thème, lui, est un
 * réglage de CET appareil (`Reglages`, ADR 0044) : le web le garde dans un
 * cookie et iOS dans son `ThemeStore`, pour la même raison — l'écran du salon
 * et le téléphone de la grande sœur n'ont pas la même lumière.
 *
 * AUCUN ACCENT CORAIL, ET CE N'EST PAS UN OUBLI. La charte réserve le corail au
 * bouton qui fait AVANCER. Cet écran n'en a pas : chaque geste est enregistré
 * au moment où il est fait, il n'y a rien à valider, et rien n'attend l'enfant
 * plus loin. Un bouton corail aurait donc désigné un geste principal
 * inexistant — et le seul candidat, « Retour », aurait mis l'accent sur la
 * SORTIE d'un écran. `scripts/check-android-accent.mjs` tient cette décision.
 *
 * `theme.hint` N'EST PAS AFFICHÉ ICI, bien qu'iOS le montre sur le même écran.
 * La phrase vouvoie — « suit le réglage de votre téléphone » — parce qu'elle a
 * été écrite pour les réglages du compte parent. Sur l'écran d'un enfant, elle
 * détonne. C'est un texte à écrire, donc une décision d'Aïda : il est demandé
 * dans la PR de ce lot, pas inventé ici.
 *
 * L'ÉCRAN DOIT TENIR À SON PROPRE RÉGLAGE MAXIMUM. Les titres, les boutons et
 * les choix prennent la typographie du THÈME, que le confort de lecture ne
 * touche pas : seule la phrase d'exemple grandit. Elle grandit dans la colonne
 * qui défile (`CadreDEcran`), et sa mesure reste bornée par `readingMeasure`.
 * Un écran de taille de texte qui déborde dès la plus grande taille est
 * l'erreur classique de cet écran-là ; ici, ce qui grandit est précisément ce
 * qu'on est venu voir grandir.
 */
@Composable
public fun ReglagesEnfantEcran(
    confort: ConfortDeLecture,
    theme: ModeDeTheme,
    voix: EtatDeLaVoix,
    cleDErreur: String?,
    onTheme: (ModeDeTheme) -> Unit,
    onCran: (CranDeConfort, Double) -> Unit,
    onPolice: (PoliceDeLecture) -> Unit,
    onMot: (MotDeLecture) -> Unit,
    onEcouter: () -> Unit,
    onArreterLaVoix: () -> Unit,
    onFermer: () -> Unit,
    onTaille: (Double) -> Unit = {},
) {
    CadreDEcran(
        titre = texte("child.settings.title"),
        // L'INTRO EST LA PROMESSE DE L'ÉCRAN : « ces réglages te suivent
        // partout ». Elle n'est tenable que parce que le confort part en base.
        intro = texte("child.settings.intro"),
        etiquette = EtiquettesEnfant.CONFORT,
        action = {
            LienSecondaire(
                libelle = texte("common.back"),
                onClick = onFermer,
                etiquetteDeTest = EtiquettesEnfant.CONFORT_FERMER,
            )
        },
    ) {
        cleDErreur?.let {
            Encart(texte(it), etiquetteDeTest = EtiquettesEnfant.ERREUR)
        }

        /*
          LES COULEURS DE L'ÉCRAN, EN PREMIER — comme le web et comme iOS.

          Le titre est `child.settings.theme` (« Couleurs de l'écran »), celui
          du web, et non `theme.title` (« Thème ») que porte l'espace parent.
          Un enfant de CE ne sait pas ce qu'est un thème ; il sait ce que sont
          des couleurs. (iOS affiche ici `theme.title`, parce qu'il réemploie
          le sélecteur du parent : c'est un écart relevé dans la PR de ce lot,
          pas une raison d'en faire un troisième.)
        */
        TitreDeSection("child.settings.theme", EtiquettesEnfant.CONFORT_THEME)
        ModeDeTheme.entries.forEach { mode ->
            ChoixEnListe(
                libelle = texte(mode.cleDuNom),
                choisi = mode == theme,
                onChoisir = { onTheme(mode) },
                etiquetteDeTest = EtiquettesEnfant.confortTheme(mode),
            )
        }

        /*
          LE CONFORT : les mêmes crans que le panneau du lecteur, parce que ce
          sont les mêmes rangées (`PanneauDeConfort.kt`) et la même liste
          (`CranDeConfort`, dans `:core`).
        */
        ColumnCransDeConfort(
            voixDisponible = voix.disponible,
            onCran = onCran,
            taille = confort.taille,
            onTaille = onTaille,
        )

        /*
          LES TROIS POLICES, ET NON LA SEULE BASCULE « DYS ».

          C'est le panneau non replié d'iOS (`ComfortPanel`) et c'est le web :
          aucune des trois n'est présentée comme un remède — il n'existe pas de
          police qui soigne la dyslexie, les études ne le montrent pas. Ce qui
          aide, c'est de pouvoir essayer (ADR 0034). Le lecteur, lui, garde la
          bascule : un geste unique au milieu d'une lecture.

          LE NOM DE CHAQUE POLICE EST ÉCRIT DANS CETTE POLICE. C'est le seul
          aperçu honnête d'un choix de police : « OpenDyslexic » composé en
          Lexend ne montre rien de ce qu'on choisit.
        */
        TitreDeSection("reading.font", EtiquettesEnfant.CONFORT_POLICES)
        PoliceDeLecture.entries.forEach { police ->
            ChoixEnListe(
                libelle = texte(police.cleDuNom),
                choisi = police == confort.police,
                onChoisir = { onPolice(police) },
                etiquetteDeTest = EtiquettesEnfant.confortPolice(police),
                famille = familleDeLecture(police),
            )
        }

        /*
          LA PHRASE D'EXEMPLE — CE QUI FAIT LA VALEUR DE CET ÉCRAN.

          Un cran nommé « espace entre les lignes » ne dit rien à un enfant de
          CM1 ; une phrase qui s'écarte sous ses yeux, si. Elle est rendue par
          `TexteDeLecture`, LE MÊME rendu que la page qu'il lira ensuite : même
          police, même taille, même interligne, même espacement, même
          surlignage du mot prononcé, même appui pour écouter un mot. Ce n'est
          pas un rendu qui ressemble, c'est le rendu. Un aperçu approchant
          aurait fait régler l'enfant sur une chose et lire une autre, et
          `scripts/check-android-apercu.mjs` refuse qu'on en fabrique un second.
        */
        TexteDeLecture(
            corps = texte("child.settings.sample"),
            confort = confort,
            motPrononce = voix.motPrononce,
            onMot = onMot,
            etiquetteDeTest = EtiquettesEnfant.CONFORT_APERCU,
        )

        /*
          ON PEUT ÉCOUTER L'EXEMPLE, et c'est ce qui rend la VITESSE réglable.

          Un cran de vitesse sans rien à entendre est le défaut que l'aperçu
          corrige pour l'interligne : l'enfant règle et ne sait pas ce qu'il a
          réglé. iOS n'offre pas ce bouton sur son écran de réglages ; Android
          l'ajoute parce que la voix du téléphone existe depuis le lot A8 et
          que le cran de vitesse est désormais proposé ici. L'écart est écrit
          dans la PR.

          C'EST UN LIEN, PAS LE CORAIL : écouter un exemple ne fait pas
          avancer, et cet écran n'a pas d'accent.
        */
        if (voix.disponible) {
            LienSecondaire(
                libelle = texte(voix.cleDuBouton),
                onClick = if (voix.litLaPage) onArreterLaVoix else onEcouter,
                etiquetteDeTest = EtiquettesEnfant.CONFORT_VOIX,
            )
        } else {
            /*
              AUCUNE VOIX INSTALLÉE : ON LE DIT, ET LE RESTE CONTINUE.

              Tous les téléphones n'ont pas de moteur dans la langue
              d'affichage. Le cran de vitesse a déjà disparu de la liste
              (`CranDeConfort.offerts`) ; il reste à dire pourquoi, sinon
              l'enfant cherche un réglage dont il a entendu parler. Tout le
              reste — le thème, la taille, l'interligne, les polices — ne
              dépend pas de la voix.
            */
            Text(
                text = texte(CLE_VOIX_ABSENTE),
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.testTag(EtiquettesEnfant.CONFORT_VOIX_ABSENTE),
            )
        }
    }
}
