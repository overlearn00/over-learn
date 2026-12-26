package fr.overlearn.app.ui.admin

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardType
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.ChampDeTexte
import fr.overlearn.app.ui.composants.ContenuDeBoite
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.admin.ActionDeTransition
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FiltresDeContenu
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.ReglagesDePublication
import fr.overlearn.core.admin.RequeteDeListe
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.designtokens.OverLearnShape
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LES BRIQUES D'ÉCRAN DE L'ADMINISTRATION (ADR 0092). Le jumeau iOS est
 * `AdminComponents.swift`, et le mode d'emploi `docs/admin-natif-briques.md`.
 */

/** Un intertitre, annoncé comme tel par TalkBack. */
@Composable
internal fun TitreDeSection(texte: String) {
    Text(
        text = texte,
        style = MaterialTheme.typography.headlineMedium,
        modifier = Modifier.semantics { heading() },
    )
}

/** Un texte d'appoint, dans la couleur secondaire. */
@Composable
internal fun TexteDAppoint(texte: String, modifier: Modifier = Modifier) {
    Text(
        text = texte,
        style = MaterialTheme.typography.bodyMedium,
        color = LocalPalette.current.textSecondary,
        modifier = modifier,
    )
}

@Composable
internal fun CarteDAdministration(
    modifier: Modifier = Modifier,
    contenu: @Composable ColumnScope.() -> Unit,
) {
    Card(
        modifier = modifier.fillMaxWidth(),
        colors = CardDefaults.cardColors(containerColor = LocalPalette.current.surfaceCard),
    ) {
        Column(
            modifier = Modifier.padding(
                horizontal = OverLearnSpace.cardPaddingInline,
                vertical = OverLearnSpace.cardPaddingBlock,
            ),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
            content = contenu,
        )
    }
}

@Composable
internal fun PastilleDAdministration(
    texte: String,
    couleur: Color,
    fond: Color,
    modifier: Modifier = Modifier,
) {
    Text(
        text = texte,
        style = MaterialTheme.typography.bodyMedium,
        color = couleur,
        modifier = modifier
            .background(fond, RoundedCornerShape(OverLearnShape.radiusPill))
            .padding(
                horizontal = OverLearnSpace.chipPaddingInline,
                vertical = OverLearnSpace.chipPaddingBlock,
            ),
    )
}

/** Ce qu'il faut savoir avant d'agir : ni un refus, ni un succès. */
@Composable
internal fun Avis(texte: String, modifier: Modifier = Modifier) {
    val palette = LocalPalette.current
    Text(
        text = texte,
        style = MaterialTheme.typography.bodyLarge,
        color = palette.feedbackInfoFg,
        modifier = modifier
            .fillMaxWidth()
            .background(palette.feedbackInfoBg, RoundedCornerShape(OverLearnShape.radiusControl))
            .padding(horizontal = OverLearnSpace.inlineMd, vertical = OverLearnSpace.stackXs),
    )
}

/**
 * L'étiquette d'un statut. Mêmes tons que `StatusPill` : le texte porte le sens,
 * la couleur ne fait que l'accompagner.
 */
@Composable
public fun EtiquetteDeStatut(statut: StatutDeContenu, modifier: Modifier = Modifier) {
    val palette = LocalPalette.current
    val (couleur, fond) = when (statut) {
        StatutDeContenu.PUBLIE -> palette.feedbackSuccessFg to palette.feedbackSuccessBg
        StatutDeContenu.RELECTURE -> palette.feedbackWarningFg to palette.feedbackWarningBg
        StatutDeContenu.ARCHIVE -> palette.textSecondary to palette.surfaceSunken
        StatutDeContenu.BROUILLON -> palette.feedbackInfoFg to palette.feedbackInfoBg
    }
    PastilleDAdministration(texte(statut.cle), couleur, fond, modifier)
}

/** Un geste qui retire quelque chose : la couleur du danger, jamais le corail. */
@Composable
internal fun BoutonDeRetrait(
    libelle: String,
    onClick: () -> Unit,
    etiquetteDeTest: String,
    modifier: Modifier = Modifier,
    actif: Boolean = true,
) {
    TextButton(
        onClick = onClick,
        enabled = actif,
        colors = ButtonDefaults.textButtonColors(
            contentColor = LocalPalette.current.feedbackErrorFg,
        ),
        modifier = modifier.heightIn(min = OverLearnSize.control).testTag(etiquetteDeTest),
    ) { Text(text = libelle, style = MaterialTheme.typography.bodyLarge) }
}

/**
 * CONFIRMER UN GESTE QUI RETIRE QUELQUE CHOSE. Le bouton de la boîte reprend le
 * texte du geste : le membre de l'équipe relit ce qu'il déclenche.
 */
@Composable
public fun ConfirmationDeRetrait(
    geste: String,
    message: String?,
    onConfirmer: () -> Unit,
    onAnnuler: () -> Unit,
) {
    AlertDialog(
        onDismissRequest = onAnnuler,
        title = { Text(geste) },
        text = message?.let { { Text(it) } },
        confirmButton = {
            ContenuDeBoite {
                BoutonDeRetrait(geste, onConfirmer, EtiquettesAdmin.CONFIRMATION)
            }
        },
        dismissButton = {
            LienSecondaire(texte("common.cancel"), onAnnuler, EtiquettesAdmin.ANNULER)
        },
    )
}

/**
 * UN LIEN VERS UNE ENTRÉE DU MENU, OU L'AVEU QU'ELLE N'EST PAS LÀ.
 *
 * Tant que l'entrée n'est pas dans `DISPONIBLES`, ce n'est pas un bouton grisé
 * mais du texte : rien à toucher, et TalkBack lit la raison avec le nom.
 */
@Composable
internal fun LienDEntree(
    libelle: String,
    entree: EntreeDAdministration,
    etiquetteDeTest: String,
    onOuvrir: (EntreeDAdministration) -> Unit,
    /** Le geste qui fait avancer l'écran. Un seul par écran. */
    principal: Boolean = false,
) {
    when {
        !entree.estDisponible -> Column(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = OverLearnSize.control)
                .semantics(mergeDescendants = true) {}
                .testTag(etiquetteDeTest),
            verticalArrangement = Arrangement.Center,
        ) {
            Text(text = libelle, style = MaterialTheme.typography.bodyLarge)
            PasEncore()
        }

        principal -> BoutonPrincipal(
            libelle = libelle,
            onClick = { onOuvrir(entree) },
            etiquetteDeTest = etiquetteDeTest,
        )

        else -> LienSecondaire(
            libelle = libelle,
            onClick = { onOuvrir(entree) },
            etiquetteDeTest = etiquetteDeTest,
        )
    }
}

@Composable
internal fun PasEncore() {
    Text(
        text = texte("admin.nav.notYet"),
        style = MaterialTheme.typography.bodyMedium,
        color = LocalPalette.current.textMuted,
    )
}

/**
 * LES BOUTONS DE STATUT D'UN CONTENU (A2 à A5).
 *
 * Le motif de refus vient de la base, pas d'une copie de la règle : quand il
 * existe, « Publier » est inactif et la raison est écrite dessous.
 */
@Composable
public fun BoutonsDeStatut(
    statut: StatutDeContenu,
    role: RoleDEquipe,
    reglages: ReglagesDePublication,
    /** `content_publish_check` : le motif, ou `null` si rien n'empêche. */
    motif: String?,
    enCours: Boolean,
    onChanger: (StatutDeContenu) -> Unit,
) {
    var aConfirmer by remember { mutableStateOf<ActionDeTransition?>(null) }
    val actions = reglages.transitions(statut, role).map { ActionDeTransition(statut, it) }

    Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
        actions.forEach { action ->
            if (action.destructive) {
                BoutonDeRetrait(
                    libelle = texte(action.cle),
                    onClick = { aConfirmer = action },
                    etiquetteDeTest = EtiquettesAdmin.vers(action.vers),
                    actif = !enCours,
                )
            } else {
                LienSecondaire(
                    libelle = texte(action.cle),
                    onClick = { onChanger(action.vers) },
                    etiquetteDeTest = EtiquettesAdmin.vers(action.vers),
                    actif = !enCours && (motif == null || action.vers != StatutDeContenu.PUBLIE),
                )
            }
        }
        if (motif != null && actions.any { it.vers == StatutDeContenu.PUBLIE }) {
            TexteDAppoint(
                texte("admin.blocked", mapOf("reason" to motif)),
                Modifier.testTag(EtiquettesAdmin.MOTIF),
            )
        }
    }

    aConfirmer?.let { action ->
        ConfirmationDeRetrait(
            geste = texte(action.cle),
            message = null,
            onConfirmer = {
                aConfirmer = null
                onChanger(action.vers)
            },
            onAnnuler = { aConfirmer = null },
        )
    }
}

/** Un choix unique parmi quelques valeurs, chaque ligne étant la cible. */
@Composable
internal fun <T> ChoixUnique(
    titre: String,
    options: List<Pair<T, String>>,
    choisi: T,
    onChoisir: (T) -> Unit,
    aide: String? = null,
) {
    Column(modifier = Modifier.selectableGroup()) {
        Text(text = titre, style = MaterialTheme.typography.titleMedium)
        options.forEach { (valeur, libelle) ->
            Row(
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = OverLearnSize.control)
                    .selectable(
                        selected = valeur == choisi,
                        role = Role.RadioButton,
                        onClick = { onChoisir(valeur) },
                    ),
            ) {
                RadioButton(selected = valeur == choisi, onClick = null)
                Text(text = libelle, style = MaterialTheme.typography.bodyLarge)
            }
        }
        if (aide != null) TexteDAppoint(aide)
    }
}

/** Le choix de la langue d'édition, et ce qu'il faut savoir de celle-ci. */
@Composable
public fun ChoixDeLangueDEdition(
    choisie: LangueDEdition,
    /** La langue choisie est-elle vide pour ce contenu ? */
    vide: Boolean,
    onChoisir: (LangueDEdition) -> Unit,
) {
    ChoixUnique(
        titre = texte("admin.lang.legend"),
        options = LangueDEdition.entries.map { it to texte(it.cle) },
        choisi = choisie,
        onChoisir = onChoisir,
        aide = when {
            choisie.exigee -> texte("admin.lang.frRequired")
            vide -> texte("admin.lang.missing")
            else -> null
        },
    )
}

/** Un champ de formulaire et son reproche, juste dessous. */
@Composable
public fun ChampDEquipe(
    champ: String,
    libelle: String,
    formulaire: FormulaireDEquipe,
    onChange: (FormulaireDEquipe) -> Unit,
) {
    Column {
        ChampDeTexte(
            valeur = formulaire[champ],
            onValeurChangee = { onChange(formulaire.avec(champ, it)) },
            libelle = libelle,
            etiquetteDeTest = EtiquettesAdmin.champ(champ),
            clavier = KeyboardType.Text,
        )
        formulaire.reproches[champ]?.let { cle ->
            Text(
                text = texte(cle),
                style = MaterialTheme.typography.bodyMedium,
                color = LocalPalette.current.feedbackErrorFg,
                modifier = Modifier.testTag(EtiquettesAdmin.reproche(champ)),
            )
        }
    }
}

/** Le filtre de statut des listes, « Tous » compris. */
@Composable
public fun FiltreDeStatut(filtres: FiltresDeContenu, onChange: (FiltresDeContenu) -> Unit) {
    ChoixUnique(
        titre = texte("admin.filter.status"),
        options = listOf<Pair<StatutDeContenu?, String>>(null to texte("admin.filter.any")) +
            StatutDeContenu.entries.map { it to texte(it.cle) },
        choisi = filtres.statut,
        onChoisir = { onChange(filtres.copy(statut = it)) },
    )
}

/** Le pied d'une liste : combien de lignes, et si le plafond en cache d'autres. */
@Composable
public fun PiedDeListe(montrees: Int, requete: RequeteDeListe) {
    TexteDAppoint(
        if (requete.estTronquee(montrees)) {
            texte("admin.table.truncated", mapOf("shown" to montrees))
        } else {
            texte("admin.table.rows", mapOf("count" to montrees))
        },
        Modifier.testTag(EtiquettesAdmin.PIED_DE_LISTE),
    )
}
