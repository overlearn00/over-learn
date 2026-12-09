package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.familleDe
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.MotDeLecture
import fr.overlearn.core.enfant.PoliceDeLecture
import fr.overlearn.core.enfant.motsDeLecture
import fr.overlearn.designtokens.OverLearnComponent
import fr.overlearn.designtokens.OverLearnFontFamily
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
 * haute. C'est ce rendu qui recolle les paragraphes si on n'y prend pas garde :
 * `MotDeLecture.estUneCoupure` ferme la ligne sur un `\n`, faute de quoi
 * « longtemps. » et « Au rayon » se touchent (relevé en recette iOS le
 * 2026-12-09).
 */
@Composable
public fun LecteurEcran(
    etat: EtatDeLecture,
    onPagePrecedente: () -> Unit,
    onPageSuivante: () -> Unit,
    onMot: (MotDeLecture) -> Unit,
    onReglages: () -> Unit,
    onFermer: () -> Unit,
) {
    val ouverte = etat.ouverte
    if (ouverte == null) {
        // L'écran ne doit pas exister sans ressource ouverte ; s'il arrive là,
        // il le dit et ramène, plutôt que d'afficher une page blanche.
        CadreDEcran(
            titre = texte("courses.title"),
            etiquette = EtiquettesEnfant.LECTURE,
            action = {
                LienSecondaire(
                    libelle = texte("common.back"),
                    onClick = onFermer,
                    etiquetteDeTest = EtiquettesEnfant.LECTURE_FERMER,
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
              UN SEUL ACCENT : « Page suivante » est le seul bouton corail de
              cet écran — c'est lui qui fait avancer. Le retour, les réglages et
              la page précédente sont des liens.
            */
            BoutonPrincipal(
                libelle = texte("reading.page.next"),
                onClick = onPageSuivante,
                actif = !ouverte.derniere,
                etiquetteDeTest = EtiquettesEnfant.LECTURE_SUIVANTE,
            )
            Row(
                modifier = Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineMd),
            ) {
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
                LienSecondaire(
                    libelle = texte("common.back"),
                    onClick = onFermer,
                    etiquetteDeTest = EtiquettesEnfant.LECTURE_FERMER,
                )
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
            PageDeTexte(corps = page.corps, confort = etat.confort, onMot = onMot)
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
 * LE CORPS D'UNE PAGE, MOT À MOT.
 *
 * `FlowRow` passe à la ligne toute seule, et c'est exactement pourquoi la
 * coupure de paragraphe doit être un ÉLÉMENT et non un blanc : une rangée qui
 * passe à la ligne ne sait pas lire un `\n`. Un morceau marqué
 * `estUneCoupure` remplit donc la largeur restante, ce qui ferme la ligne et
 * ouvre un paragraphe.
 *
 * LA MESURE EST BORNÉE (`readingMeasure`, un token) : une ligne de texte trop
 * longue se perd à la lecture, et la charte dys le dit avant nous.
 *
 * TAILLE, INTERLIGNE, ESPACEMENT ET POLICE VIENNENT DU CONFORT, qui vient de la
 * base. Rien n'est écrit en dur : la taille est un FACTEUR appliqué au style du
 * thème, l'interligne un multiple, l'espacement un `em`.
 */
@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun PageDeTexte(
    corps: String,
    confort: ConfortDeLecture,
    onMot: (MotDeLecture) -> Unit,
) {
    val base = MaterialTheme.typography.bodyLarge
    val style = base.copy(
        fontSize = base.fontSize * confort.taille.toFloat(),
        lineHeight = base.fontSize * confort.taille.toFloat() * confort.interligne.toFloat(),
        letterSpacing = confort.lettres.em,
        fontFamily = familleDeLecture(confort.police),
        // La charte dys interdit le texte justifié : le drapeau à gauche garde
        // des espaces réguliers, et une rivière blanche en moins.
        textAlign = TextAlign.Start,
    )

    Card(
        modifier = Modifier
            .fillMaxWidth()
            .widthIn(max = OverLearnSize.readingMeasure)
            .testTag(EtiquettesEnfant.LECTURE_TEXTE),
    ) {
        FlowRow(
            modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
        ) {
            motsDeLecture(corps).forEach { mot ->
                when {
                    mot.estUneCoupure -> Text(
                        text = "",
                        style = style,
                        modifier = Modifier
                            .fillMaxWidth()
                            .testTag(EtiquettesEnfant.LECTURE_COUPURE),
                    )

                    mot.estUnMot -> Text(
                        text = mot.texte,
                        style = style,
                        modifier = Modifier
                            .heightIn(min = OverLearnSize.touchTarget)
                            .testTag(EtiquettesEnfant.mot(mot.rang)),
                    )

                    else -> Text(text = mot.texte, style = style)
                }
            }
        }
    }
}

/**
 * La famille Compose d'une police de lecture. Les trois sont EMBARQUÉES
 * (`res/font`), jamais appelées sur un réseau : c'est l'adresse d'un enfant qui
 * partirait sinon.
 */
@Composable
private fun familleDeLecture(police: PoliceDeLecture): FontFamily = familleDe(
    when (police) {
        PoliceDeLecture.LEXEND -> OverLearnFontFamily.LEXEND
        PoliceDeLecture.ATKINSON -> OverLearnFontFamily.ATKINSON
        PoliceDeLecture.OPENDYSLEXIC -> OverLearnFontFamily.OPENDYSLEXIC
    },
)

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
    onPlusGrand: () -> Unit,
    onPlusPetit: () -> Unit,
    onInterligne: (Double) -> Unit,
    onLettres: (Double) -> Unit,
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
        Reglage(
            titre = texte("reading.text.size"),
            moins = texte("reading.size.smaller"),
            plus = texte("reading.size.bigger"),
            etiquetteMoins = EtiquettesEnfant.REGLAGE_TAILLE_MOINS,
            etiquettePlus = EtiquettesEnfant.REGLAGE_TAILLE_PLUS,
            onMoins = onPlusPetit,
            onPlus = onPlusGrand,
        )
        Reglage(
            titre = texte("reading.line.height"),
            moins = texte("reading.size.smaller"),
            plus = texte("reading.size.bigger"),
            etiquetteMoins = EtiquettesEnfant.REGLAGE_INTERLIGNE_MOINS,
            etiquettePlus = EtiquettesEnfant.REGLAGE_INTERLIGNE_PLUS,
            onMoins = { onInterligne(-1.0) },
            onPlus = { onInterligne(1.0) },
        )
        Reglage(
            titre = texte("reading.letter.spacing"),
            moins = texte("reading.size.smaller"),
            plus = texte("reading.size.bigger"),
            etiquetteMoins = EtiquettesEnfant.REGLAGE_LETTRES_MOINS,
            etiquettePlus = EtiquettesEnfant.REGLAGE_LETTRES_PLUS,
            onMoins = { onLettres(-1.0) },
            onPlus = { onLettres(1.0) },
        )
        /*
          PAS DE RÉGLAGE DE VITESSE TANT QU'IL N'Y A PAS DE VOIX.

          Le web et iOS lisent un mot à voix haute quand on le touche ; Android
          ne le fait pas encore (aucun `TextToSpeech` dans ce module, et
          `onMot` ne mène nulle part). Afficher « vitesse de lecture » ici
          réglait donc une voix qui ne parle pas : l'enfant touche un mot,
          n'entend rien, et conclut que l'application est cassée.

          Le réglage reste EN BASE et continue de servir au web : le masquer
          ici n'efface rien. Il revient le jour où Android aura sa voix — c'est
          un écart noté dans `docs/android/parite-avec-ios.md`, pas un oubli.
        */

        Text(text = texte("reading.font"), style = MaterialTheme.typography.titleMedium)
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

@Composable
private fun Reglage(
    titre: String,
    moins: String,
    plus: String,
    etiquetteMoins: String,
    etiquettePlus: String,
    onMoins: () -> Unit,
    onPlus: () -> Unit,
) {
    Text(text = titre, style = MaterialTheme.typography.titleMedium)
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineMd),
    ) {
        LienSecondaire(libelle = moins, onClick = onMoins, etiquetteDeTest = etiquetteMoins)
        LienSecondaire(libelle = plus, onClick = onPlus, etiquetteDeTest = etiquettePlus)
    }
}
