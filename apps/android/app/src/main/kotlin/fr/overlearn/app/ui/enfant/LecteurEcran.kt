package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.RoundedCornerShape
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
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.enfant.CLE_VOIX_ABSENTE
import fr.overlearn.core.enfant.CLE_VOIX_LIRE_UN_MOT
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.CranDeConfort
import fr.overlearn.core.enfant.EtatDeLaVoix
import fr.overlearn.core.enfant.MotDeLecture
import fr.overlearn.core.enfant.PoliceDeLecture
import fr.overlearn.core.enfant.motsDeLecture
import fr.overlearn.designtokens.OverLearnComponent
import fr.overlearn.designtokens.OverLearnShape
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LE LECTEUR : une page à la fois, et la base décide laquelle.
 *
 * UN TEXTE ET UNE LEÇON SE LISENT ICI, dans le même écran (décision produit) :
 * un enfant n'a pas à apprendre deux façons de lire. Une leçon porte en plus
 * l'étiquette de sa section (`lesson.kind.*`), rendue par la base.
 *
 * LE DÉCOUPAGE N'EST PAS FAIT ICI. `resource_pages` rend les pages, et
 * « Page 2 sur 3 » désigne le même passage que sur le web et sur iOS.
 *
 * LE TEXTE EST RENDU MOT À MOT, pour qu'un mot puisse être touché et lu à voix
 * haute — depuis A8, la voix du téléphone le prononce vraiment, et le mot
 * prononcé est surligné (`VoixDuTelephone`). C'est ce rendu qui recolle les
 * paragraphes si on n'y prend pas garde :
 * `MotDeLecture.estUneCoupure` ferme la ligne sur un `\n`, faute de quoi
 * « longtemps. » et « Au rayon » se touchent (relevé en recette iOS le
 * 2026-12-09).
 */
@Composable
public fun LecteurEcran(
    etat: EtatDeLecture,
    voix: EtatDeLaVoix,
    onPagePrecedente: () -> Unit,
    onPageSuivante: () -> Unit,
    onMot: (MotDeLecture) -> Unit,
    onEcouter: () -> Unit,
    onArreterLaVoix: () -> Unit,
    onReglages: () -> Unit,
    onFermer: () -> Unit,
    /**
     * ON VIENT D'UNE SÉRIE (lot A9), et la sortie RAMÈNE À LA QUESTION.
     *
     * `false` est le lecteur de l'onglet « Cours » : la sortie est un lien
     * « Retour » vers la bibliothèque, et l'accent appartient à « Page
     * suivante ».
     *
     * `true` est la relecture pendant une série : l'accent passe à « Revenir
     * aux questions », et « Page suivante » devient un lien. L'enfant doit
     * savoir OÙ IL REVIENT — « Retour » ne le dit pas, et c'est le défaut D1 de
     * `docs/ios/audit-i4.md` qu'on ne refait pas ici. Le retour est offert à
     * CHAQUE PAGE, pas seulement à la dernière : faire tourner les pages
     * jusqu'au bout avant de pouvoir répondre serait punir l'enfant d'avoir
     * relu.
     *
     * Et il n'y a qu'UN SEUL ACCENT dans les deux cas : le mode ne l'ajoute
     * pas, il le déplace.
     */
    retourAuxQuestions: Boolean = false,
) {
    val cleDeLaSortie = if (retourAuxQuestions) {
        "reading.back.to.questions"
    } else {
        "common.back"
    }
    val etiquetteDeLaSortie = if (retourAuxQuestions) {
        EtiquettesEnfant.LECTURE_RETOUR_AUX_QUESTIONS
    } else {
        EtiquettesEnfant.LECTURE_FERMER
    }
    val ouverte = etat.ouverte
    if (ouverte == null) {
        /*
          L'écran ne doit pas exister sans ressource ouverte ; s'il arrive là,
          il le dit et ramène, plutôt que d'afficher une page blanche.

          C'EST AUSSI LE CHEMIN DU TEXTE DÉPUBLIÉ PENDANT UNE SÉRIE (lot A9).
          Aïda peut dépublier un texte alors qu'un enfant répond à une question
          qui en parle : la ressource sort de `child_library`, donc rien ne
          s'ouvre, et `cleDErreur` porte `error.notFound`. La question, elle,
          reste posée — la série vit dans son modèle, pas ici — et la sortie
          ramène aux questions.
        */
        CadreDEcran(
            titre = texte("courses.title"),
            etiquette = EtiquettesEnfant.LECTURE,
            action = {
                LienSecondaire(
                    libelle = texte(cleDeLaSortie),
                    onClick = onFermer,
                    etiquetteDeTest = etiquetteDeLaSortie,
                )
            },
        ) {
            Encart(
                texte(etat.cleDErreur ?: "error.notFound"),
                etiquetteDeTest = EtiquettesEnfant.ERREUR,
            )
        }
        return
    }

    CadreDEcran(
        titre = ouverte.entree.titre,
        etiquette = EtiquettesEnfant.LECTURE,
        action = {
            /*
              UN SEUL ACCENT, ET IL VA À CE QU'ON ATTEND DE L'ENFANT.

              Dans l'onglet « Cours », c'est « Page suivante » : l'enfant est
              venu lire. Venu d'une série, c'est « Revenir aux questions » : il
              est venu relire un passage, et ce qu'on attend de lui est de
              retourner répondre. Le second accent n'est pas ajouté, il est
              DÉPLACÉ — le reste devient des liens.
            */
            if (retourAuxQuestions) {
                BoutonPrincipal(
                    libelle = texte(cleDeLaSortie),
                    onClick = onFermer,
                    etiquetteDeTest = etiquetteDeLaSortie,
                )
            } else {
                BoutonPrincipal(
                    libelle = texte("reading.page.next"),
                    onClick = onPageSuivante,
                    actif = !ouverte.derniere,
                    etiquetteDeTest = EtiquettesEnfant.LECTURE_SUIVANTE,
                )
            }
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineMd),
            ) {
                if (retourAuxQuestions) {
                    LienSecondaire(
                        libelle = texte("reading.page.next"),
                        onClick = onPageSuivante,
                        etiquetteDeTest = EtiquettesEnfant.LECTURE_SUIVANTE,
                        actif = !ouverte.derniere,
                    )
                }
                if (!ouverte.premiere) {
                    LienSecondaire(
                        libelle = texte("reading.page.previous"),
                        onClick = onPagePrecedente,
                        etiquetteDeTest = EtiquettesEnfant.LECTURE_PRECEDENTE,
                    )
                }
                LienSecondaire(
                    libelle = texte("reading.settings"),
                    onClick = onReglages,
                    etiquetteDeTest = EtiquettesEnfant.LECTURE_REGLAGES,
                )
                // La sortie est déjà l'accent quand on vient d'une série : la
                // répéter en lien donnerait deux chemins pour le même geste.
                if (!retourAuxQuestions) {
                    LienSecondaire(
                        libelle = texte(cleDeLaSortie),
                        onClick = onFermer,
                        etiquetteDeTest = etiquetteDeLaSortie,
                    )
                }
            }
        },
    ) {
        etat.cleDErreur?.let {
            Encart(texte(it), etiquetteDeTest = EtiquettesEnfant.ERREUR)
        }

        Text(
            text = texte(
                "reading.page.counter",
                mapOf("current" to ouverte.page, "total" to ouverte.total),
            ),
            style = MaterialTheme.typography.labelLarge,
            modifier = Modifier.testTag(EtiquettesEnfant.LECTURE_COMPTEUR),
        )

        val page = ouverte.courante
        if (page != null) {
            page.cleDuGenre?.let { cle ->
                Text(
                    text = texte(cle),
                    style = MaterialTheme.typography.labelLarge,
                    modifier = Modifier.testTag(EtiquettesEnfant.LECTURE_SECTION),
                )
            }
            page.titre?.let { titre ->
                Text(text = titre, style = MaterialTheme.typography.titleMedium)
            }
            /*
              « ÉCOUTER » EST UN LIEN, PAS LE CORAIL DE CET ÉCRAN.

              La charte ne tolère qu'un seul accent par écran, et il habille le
              bouton qui fait AVANCER : « Page suivante ». Écouter la page ne
              fait pas avancer la lecture, elle l'accompagne — et deux aplats
              corail sur le même écran, c'est exactement ce que la barrière
              `check-android-accent.mjs` a été écrite pour empêcher.

              LE LIBELLÉ DIT CE QUE LE GESTE FERA (`speech.listen` /
              `speech.stop`), et il ne change PAS quand l'enfant touche un
              mot : un bouton qui annonce arrêter ce qu'il n'a pas lancé
              trompe sur ce qu'il arrêterait (décision du web, reprise par
              `EtatDeLaVoix.cleDuBouton`).
            */
            if (voix.disponible) {
                LienSecondaire(
                    libelle = texte(voix.cleDuBouton),
                    onClick = if (voix.litLaPage) onArreterLaVoix else onEcouter,
                    etiquetteDeTest = EtiquettesEnfant.LECTURE_VOIX,
                )
            } else {
                /*
                  AUCUNE VOIX INSTALLÉE : ON LE DIT, ET LE RESTE CONTINUE.

                  Tous les téléphones n'ont pas de moteur dans la langue
                  d'affichage. Un bouton muet est pire qu'un bouton absent :
                  l'enfant appuie, n'entend rien, et conclut que l'application
                  est cassée. La phrase existe en base (`speech.unavailable`)
                  et sert déjà au web et à iOS. Tout le reste de la lecture —
                  les pages, le confort, la police dys — ne dépend pas de la
                  voix et reste entier.
                */
                Text(
                    text = texte(CLE_VOIX_ABSENTE),
                    style = MaterialTheme.typography.bodyMedium,
                    modifier = Modifier.testTag(EtiquettesEnfant.LECTURE_VOIX_ABSENTE),
                )
            }

            /*
              LE RENDU EST CELUI DE `TexteDeLecture.kt`, PARTAGÉ AVEC LA PHRASE
              D'EXEMPLE de l'écran de réglages de l'enfant (lot A10). Un rendu
              propre à cet écran aurait fait de l'aperçu une approximation, et
              l'enfant aurait réglé sur une chose pour lire une autre.
            */
            TexteDeLecture(
                corps = page.corps,
                confort = etat.confort,
                motPrononce = voix.motPrononce,
                onMot = onMot,
                etiquetteDeTest = EtiquettesEnfant.LECTURE_TEXTE,
            )
        }

        if (ouverte.derniere) {
            Text(
                text = texte("reading.finished"),
                style = MaterialTheme.typography.bodyLarge,
                modifier = Modifier.testTag(EtiquettesEnfant.LECTURE_FIN),
            )
        }

        if (etat.reglagesOuverts) {
            Text(
                text = texte("reading.word.hint"),
                style = MaterialTheme.typography.bodyMedium,
            )
        }
    }
}

/**
 * LE CONFORT DE LECTURE : des boutons, et non des curseurs.
 *
 * Un curseur se manque au doigt, et la charte dys demande des cibles de 44 dp.
 * Quatre valeurs atteignables valent mieux qu'un rail de deux millimètres —
 * c'est le choix d'iOS, repris tel quel.
 *
 * AUCUNE BORNE N'EST APPLIQUÉE ICI. Un geste envoie la valeur demandée ;
 * `set_reading_preferences` ramène ce qu'elle retient, et c'est CELLE-LÀ que
 * l'écran affiche ensuite. Un enfant qui pousse l'interligne au-delà du maximum
 * voit donc la valeur s'arrêter, sans qu'une borne soit écrite trois fois.
 */
@Composable
public fun ReglagesDeLectureEcran(
    confort: ConfortDeLecture,
    voixDisponible: Boolean,
    onPlusGrand: () -> Unit,
    onPlusPetit: () -> Unit,
    onInterligne: (Double) -> Unit,
    onLettres: (Double) -> Unit,
    onVitesse: (Double) -> Unit,
    onPoliceDys: () -> Unit,
    onFermer: () -> Unit,
) {
    CadreDEcran(
        titre = texte("reading.settings"),
        etiquette = EtiquettesEnfant.REGLAGES,
        action = {
            LienSecondaire(
                libelle = texte("common.back"),
                onClick = onFermer,
                etiquetteDeTest = EtiquettesEnfant.REGLAGES_FERMER,
            )
        },
    ) {
        /*
          LES CRANS VIENNENT DE `CranDeConfort` (dans `:core`) ET LES RANGÉES DE
          `PanneauDeConfort.kt` (lot A10) : le même panneau sert à l'écran de
          réglages de l'enfant. Deux listes écrites à la main auraient fini par
          ne plus proposer les mêmes crans, et c'est l'enfant qui l'aurait
          découvert en ne retrouvant pas d'un écran à l'autre ce qu'il venait
          de régler.

          LA VITESSE N'EST OFFERTE QUE S'IL Y A UNE VOIX, et la condition vit
          désormais dans `CranDeConfort.offerts` : régler la vitesse d'une voix
          muette fait croire à une application cassée, et le cas existe
          toujours, appareil par appareil.

          AUCUNE BORNE ICI : `set_reading_preferences` ramène la valeur et
          l'écran affiche celle qu'elle retient (ADR 0059).
        */
        ColumnCransDeConfort(voixDisponible = voixDisponible) { cran, pas ->
            when (cran) {
                CranDeConfort.TAILLE -> if (pas < 0) onPlusPetit() else onPlusGrand()
                CranDeConfort.INTERLIGNE -> onInterligne(pas)
                CranDeConfort.LETTRES -> onLettres(pas)
                CranDeConfort.VITESSE -> onVitesse(pas)
            }
        }

        // Un titre de section annoncé COMME un titre : c'est ce qui permet à
        // TalkBack de sauter de réglage en réglage au lieu de les parcourir
        // bouton par bouton (`PanneauDeConfort.kt`).
        TitreDeSection("reading.font")
        Text(
            text = texte(confort.police.cleDuNom),
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.testTag(EtiquettesEnfant.REGLAGE_POLICE),
        )
        /*
          LE BOUTON DIT CE QU'IL PROPOSE, pas ce qui est en place : un bouton
          qui n'annonce pas son effet se touche une fois, puis plus jamais.
        */
        LienSecondaire(
            libelle = texte(
                if (confort.police == PoliceDeLecture.DYS) {
                    "reading.font.dys.off"
                } else {
                    "reading.font.dys"
                },
            ),
            onClick = onPoliceDys,
            etiquetteDeTest = EtiquettesEnfant.REGLAGE_POLICE_DYS,
        )
    }
}
