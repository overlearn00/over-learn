package fr.overlearn.app.ui.connexion

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.enfant.AvatarDessine
import fr.overlearn.app.ui.enfant.TailleDAvatar
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.visiteur.QuestionDeDemo
import fr.overlearn.designtokens.OverLearnComponent
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

public object EtiquettesDemo {
    public const val DEMO: String = "demo"
    public const val FERMEE: String = "demo.fermee"
    public const val QUITTER: String = "demo.quitter"
    public const val INSCRIPTION: String = "demo.inscription"
    public const val REPONDRE: String = "demo.repondre"
    public const val VERDICT: String = "demo.verdict"
    public const val RECOMMENCER: String = "demo.recommencer"
    public const val LECTURE: String = "demo.lecture"
    public fun choix(choix: String): String = "demo.choix.$choix"
}

/**
 * LA DÉMONSTRATION, SANS COMPTE — le pendant de `/demo`.
 *
 * AUCUNE ÉCRITURE : la question vit entièrement dans cet écran. AUCUN CONTENU DE
 * LA BIBLIOTHÈQUE : le texte et la question sont des figurants de `ui_strings`,
 * et la démonstration survit donc à une dépublication.
 */
@Composable
public fun DemoEcran(
    ouverte: Boolean,
    inscriptionOuverte: Boolean,
    matieres: List<Matiere>,
    onInscription: () -> Unit,
    onQuitter: () -> Unit,
) {
    CadreDEcran(
        titre = texte("demo.title"),
        etiquette = EtiquettesDemo.DEMO,
        action = {
            if (ouverte && inscriptionOuverte) {
                BoutonPrincipal(
                    libelle = texte("welcome.cta.signUp"),
                    onClick = onInscription,
                    etiquetteDeTest = EtiquettesDemo.INSCRIPTION,
                )
            }
            LienSecondaire(
                libelle = texte("demo.exit"),
                onClick = onQuitter,
                etiquetteDeTest = EtiquettesDemo.QUITTER,
            )
        },
    ) {
        if (!ouverte) {
            Encart(
                texte("demo.closed"),
                erreur = false,
                etiquetteDeTest = EtiquettesDemo.FERMEE,
            )
            return@CadreDEcran
        }
        val palette = LocalPalette.current
        Pastille(texte("demo.badge"), palette.chipBg, palette.chipFg)
        Text(text = texte("demo.intro"), style = MaterialTheme.typography.bodyLarge)
        Text(text = texte("demo.note"), style = MaterialTheme.typography.bodyMedium)

        TitreDePartie(texte("demo.home"))
        Text(text = texte("site.how.1.body"), style = MaterialTheme.typography.bodyLarge)
        AccueilFigurant(matieres)
        Text(text = texte("site.hero.preview"), style = MaterialTheme.typography.bodyMedium)

        TitreDePartie(texte("demo.exercise"))
        Text(text = texte("site.how.3.body"), style = MaterialTheme.typography.bodyLarge)
        QuestionJouable()

        TitreDePartie(texte("demo.reading"))
        Carte(EtiquettesDemo.LECTURE) {
            Text(
                text = texte("demo.reading.title"),
                style = MaterialTheme.typography.titleMedium,
                modifier = Modifier.semantics { heading() },
            )
            Text(text = texte("demo.reading.body"), style = MaterialTheme.typography.bodyLarge)
        }
    }
}

/** L'accueil de l'élève en figurant : rien n'y est touchable. */
@Composable
private fun AccueilFigurant(matieres: List<Matiere>) {
    val palette = LocalPalette.current
    val langue = LocalTextes.current.locale.code
    Carte {
        Text(
            text = texte("site.preview.greeting", mapOf("name" to texte("demo.child.name"))),
            style = MaterialTheme.typography.headlineMedium,
        )
        Pastille(
            texte("child.home.streak", mapOf("days" to JOURS_DU_FIGURANT)),
            palette.surfaceCelebrate,
            palette.textOnCelebrate,
        )
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
        ) {
            AvatarDessine(
                choix = AVATAR_DU_FIGURANT,
                formes = FORMES_DU_FIGURANT,
                taille = TailleDAvatar.PETIT,
            )
            Text(text = texte("site.preview.message"), style = MaterialTheme.typography.bodyLarge)
        }
        Text(text = texte("child.home.daily"), style = MaterialTheme.typography.labelLarge)
        Text(text = texte("demo.reading.title"), style = MaterialTheme.typography.titleMedium)
        Text(
            text = texte("child.home.level", mapOf("level" to texte("demo.child.level"))),
            style = MaterialTheme.typography.bodyMedium,
        )
        if (matieres.isNotEmpty()) {
            Text(
                text = texte("child.home.subjects"),
                style = MaterialTheme.typography.labelLarge,
            )
            Row(
                modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
            ) {
                matieres.forEach { Pastille(it.nomCourt(langue), palette.chipBg, palette.chipFg) }
            }
        }
    }
}

/** L'explication arrive dans les DEUX cas : c'est tout le propos du produit. */
@Composable
private fun QuestionJouable() {
    var choisi by rememberSaveable { mutableStateOf<String?>(null) }
    var repondu by rememberSaveable { mutableStateOf(false) }

    Carte {
        Text(text = texte("site.sample.prompt"), style = MaterialTheme.typography.titleMedium)
        if (repondu) {
            val juste = QuestionDeDemo.estJuste(choisi)
            Encart(
                texte(if (juste) "practice.correct" else "practice.wrong"),
                erreur = !juste,
                modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
                etiquetteDeTest = EtiquettesDemo.VERDICT,
            )
            Text(
                text = texte("practice.explanation"),
                style = MaterialTheme.typography.titleMedium,
            )
            Text(
                text = texte("site.sample.explanation"),
                style = MaterialTheme.typography.bodyLarge,
            )
            LienSecondaire(
                libelle = texte("site.sample.again"),
                onClick = {
                    choisi = null
                    repondu = false
                },
                etiquetteDeTest = EtiquettesDemo.RECOMMENCER,
            )
        } else {
            Text(
                text = texte("practice.choose.answer"),
                style = MaterialTheme.typography.bodyMedium,
            )
            QuestionDeDemo.CHOIX.forEach { choix ->
                Row(
                    modifier = Modifier
                        .fillMaxWidth()
                        .heightIn(min = OverLearnSize.touchTarget)
                        .selectable(
                            selected = choisi == choix,
                            onClick = { choisi = choix },
                            role = Role.RadioButton,
                        )
                        .testTag(EtiquettesDemo.choix(choix)),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
                ) {
                    RadioButton(selected = choisi == choix, onClick = null)
                    Text(
                        text = texte(QuestionDeDemo.cleDuChoix(choix)),
                        style = MaterialTheme.typography.bodyLarge,
                    )
                }
            }
            // Pas de corail : sur cet écran il revient à « Créer un compte ».
            LienSecondaire(
                libelle = texte("practice.answer"),
                onClick = { repondu = true },
                etiquetteDeTest = EtiquettesDemo.REPONDRE,
                actif = choisi != null,
            )
        }
    }
}

@Composable
private fun TitreDePartie(libelle: String) {
    Text(
        text = libelle,
        style = MaterialTheme.typography.headlineMedium,
        modifier = Modifier.semantics { heading() },
    )
}

@Composable
private fun Carte(etiquette: String? = null, contenu: @Composable ColumnScope.() -> Unit) {
    val base = Modifier.fillMaxWidth()
    Card(modifier = if (etiquette == null) base else base.testTag(etiquette)) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
            content = contenu,
        )
    }
}

@Composable
private fun Pastille(libelle: String, fond: Color, encre: Color) {
    Surface(
        color = fond,
        contentColor = encre,
        shape = RoundedCornerShape(OverLearnComponent.chipRadius),
    ) {
        Text(
            text = libelle,
            style = MaterialTheme.typography.labelLarge,
            modifier = Modifier.padding(
                horizontal = OverLearnComponent.chipPaddingInline,
                vertical = OverLearnComponent.chipPaddingBlock,
            ),
        )
    }
}

/** Le personnage de la démonstration, posé ici comme sur le site (`DemoHome`). */
private const val JOURS_DU_FIGURANT: Int = 7
private val AVATAR_DU_FIGURANT: ChoixDAvatar =
    ChoixDAvatar(skin = "teint", hair = "cheveux", outfit = "tenue")
private val FORMES_DU_FIGURANT: Map<String, String> = mapOf(
    "teint" to "skin-3",
    "cheveux" to "hair-tresses",
    "tenue" to "outfit-boheme",
)
