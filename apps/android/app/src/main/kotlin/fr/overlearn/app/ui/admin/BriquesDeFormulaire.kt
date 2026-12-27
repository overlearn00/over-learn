package fr.overlearn.app.ui.admin

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.foundation.verticalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.DatePicker
import androidx.compose.material3.DatePickerDialog
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TimeInput
import androidx.compose.material3.rememberDatePickerState
import androidx.compose.material3.rememberTimePickerState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardType
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.ContenuDeBoite
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.composants.RondDeChoix
import fr.overlearn.app.ui.composants.couleursDeChamp
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.admin.DateDeMiseEnLigne
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.designtokens.OverLearnShape
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LES CHAMPS ET LES CADRES QUE LE LOT A2 AJOUTE AUX BRIQUES (A3 à A5 s'en
 * servent aussi) : texte long, liste déroulante, date, et cadre de longue liste.
 */

/**
 * CE QUI ENTOURE UN CHAMP : son aide, son reproche, et le premier champ refusé
 * ramené à l'écran. Un formulaire de leçon fait dix écrans de haut ; un reproche
 * resté en haut ne se verrait pas.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
internal fun AutourDuChamp(
    champ: String,
    formulaire: FormulaireDEquipe,
    aide: String? = null,
    contenu: @Composable ColumnScope.() -> Unit,
) {
    val demande = remember { BringIntoViewRequester() }
    LaunchedEffect(formulaire.revision) {
        if (formulaire.reproches.keys.firstOrNull() == champ) demande.bringIntoView()
    }
    Column(
        modifier = Modifier.fillMaxWidth().bringIntoViewRequester(demande),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
    ) {
        contenu()
        formulaire.reproches[champ]?.let { cle ->
            Text(
                text = texte(cle),
                style = MaterialTheme.typography.bodyMedium,
                color = LocalPalette.current.feedbackErrorFg,
                modifier = Modifier.testTag(EtiquettesAdmin.reproche(champ)),
            )
        }
        if (aide != null) TexteDAppoint(aide)
    }
}

/** Un texte qui peut faire plusieurs lignes : consigne, corps, résumé. */
@Composable
internal fun ChampDeTexteLong(
    champ: String,
    libelle: String,
    formulaire: FormulaireDEquipe,
    onChange: (FormulaireDEquipe) -> Unit,
    aide: String? = null,
    /** La hauteur de départ ; le champ grandit avec le texte. */
    lignes: Int = 1,
    clavier: KeyboardType = KeyboardType.Text,
) {
    AutourDuChamp(champ, formulaire, aide) {
        OutlinedTextField(
            value = formulaire[champ],
            onValueChange = { onChange(formulaire.avec(champ, it)) },
            label = { Text(libelle) },
            minLines = lignes,
            keyboardOptions = KeyboardOptions(keyboardType = clavier),
            isError = champ in formulaire.reproches,
            colors = couleursDeChamp(),
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = OverLearnSize.control)
                .testTag(EtiquettesAdmin.champ(champ)),
        )
    }
}

/**
 * UNE LISTE DÉROULANTE, en boîte de dialogue : un menu déroulant de deux cents
 * textes ne se parcourt pas au pouce.
 *
 * Une valeur absente des options (matière fermée depuis, texte au-delà du
 * plafond) reste choisie et visible. La remplacer par la première option la
 * changerait en silence au prochain enregistrement.
 */
@Composable
internal fun ListeDeroulante(
    libelle: String,
    choisi: String,
    options: List<Pair<String, String>>,
    onChoisir: (String) -> Unit,
    etiquetteDeTest: String,
    /** L'image d'une valeur, à côté de son nom (voir [vignettesDesChoix]). */
    vignette: (@Composable (valeur: String, dansLaListe: Boolean) -> Unit)? = null,
) {
    var ouverte by rememberSaveable { mutableStateOf(false) }
    val connues = remember(options, choisi) {
        if (choisi.isEmpty() || options.any { it.first == choisi }) {
            options
        } else {
            options + (choisi to choisi)
        }
    }
    val palette = LocalPalette.current
    val forme = RoundedCornerShape(OverLearnShape.radiusControl)

    Column(
        verticalArrangement = Arrangement.Center,
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = OverLearnSize.control)
            .clip(forme)
            .border(BorderStroke(OverLearnShape.borderControl, palette.borderStrong), forme)
            .clickable(role = Role.DropdownList) { ouverte = true }
            .testTag(etiquetteDeTest)
            .padding(horizontal = OverLearnSpace.inlineMd, vertical = OverLearnSpace.stackXs),
    ) {
        TexteDAppoint(libelle)
        Text(
            text = connues.firstOrNull { it.first == choisi }?.second.orEmpty(),
            style = MaterialTheme.typography.bodyLarge,
        )
        if (choisi.isNotEmpty()) vignette?.invoke(choisi, false)
    }

    if (ouverte) {
        SansAccent {
            AlertDialog(
                onDismissRequest = { ouverte = false },
                title = { Text(libelle) },
                text = {
                    ContenuDeBoite {
                        OptionsDeListe(connues, choisi, vignette) {
                            ouverte = false
                            if (it != choisi) onChoisir(it)
                        }
                    }
                },
                confirmButton = {
                    LienSecondaire(
                        texte("common.cancel"), { ouverte = false }, EtiquettesAdmin.ANNULER,
                    )
                },
            )
        }
    }
}

@Composable
private fun OptionsDeListe(
    options: List<Pair<String, String>>,
    choisi: String,
    vignette: (@Composable (valeur: String, dansLaListe: Boolean) -> Unit)?,
    onChoisir: (String) -> Unit,
) {
    val rang = options.indexOfFirst { it.first == choisi }.coerceAtLeast(0)
    LazyColumn(
        state = rememberLazyListState(initialFirstVisibleItemIndex = rang),
        modifier = Modifier.selectableGroup(),
    ) {
        items(options, key = { it.first }) { (valeur, nom) ->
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
                    )
                    .testTag(EtiquettesAdmin.option(valeur))
                    // Deux vignettes ne se touchent pas.
                    .padding(
                        vertical = if (vignette == null) {
                            OverLearnSpace.none
                        } else {
                            OverLearnSpace.stackXs
                        },
                    ),
            ) {
                RondDeChoix(valeur == choisi)
                if (valeur.isNotEmpty()) vignette?.invoke(valeur, true)
                Text(text = nom, style = MaterialTheme.typography.bodyLarge)
            }
        }
    }
}

/** La même, reliée à un champ de formulaire. */
@Composable
internal fun ChampDeListe(
    champ: String,
    libelle: String,
    options: List<Pair<String, String>>,
    formulaire: FormulaireDEquipe,
    onChange: (FormulaireDEquipe) -> Unit,
    aide: String? = null,
    vignette: (@Composable (valeur: String, dansLaListe: Boolean) -> Unit)? = null,
) {
    AutourDuChamp(champ, formulaire, aide) {
        ListeDeroulante(
            libelle = libelle,
            choisi = formulaire[champ],
            options = options,
            onChoisir = { onChange(formulaire.avec(champ, it)) },
            etiquetteDeTest = EtiquettesAdmin.champ(champ),
            vignette = vignette,
        )
    }
}

/**
 * UN JOUR ET UNE HEURE, DANS LE FUSEAU DU COMPTE — ou rien.
 *
 * Le calendrier puis l'heure : la date ne se tape pas, donc ne se tape pas de
 * travers. Rien ne change tant que l'heure n'est pas validée.
 */
@Composable
internal fun ChampDeDate(
    champ: String,
    libelle: String,
    formulaire: FormulaireDEquipe,
    onChange: (FormulaireDEquipe) -> Unit,
    aide: String,
    langue: String,
    fuseau: String?,
) {
    val valeur = formulaire[champ]
    var jourOuvert by rememberSaveable { mutableStateOf(false) }
    // Le jour choisi, en attente de son heure.
    var jour by rememberSaveable { mutableStateOf<Long?>(null) }

    AutourDuChamp(champ, formulaire, aide) {
        Text(text = libelle, style = MaterialTheme.typography.titleMedium)
        DateDeMiseEnLigne.versUnInstant(valeur, fuseau)?.let { instant ->
            Text(
                text = Dates.jourEtHeure(instant, OverlearnLocale.resolve(langue), fuseau),
                style = MaterialTheme.typography.bodyLarge,
                modifier = Modifier.testTag(EtiquettesAdmin.champ(champ)),
            )
        }
        Row(horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm)) {
            LienNomme(texte("common.edit"), libelle, { jourOuvert = true }, EtiquettesAdmin.DATE)
            if (valeur.isNotEmpty()) {
                LienNomme(
                    geste = texte("common.delete"),
                    sujet = libelle,
                    onClick = { onChange(formulaire.avec(champ, "")) },
                    etiquetteDeTest = EtiquettesAdmin.DATE_RETIRER,
                )
            }
        }
    }

    if (jourOuvert) {
        ChoixDuJour(
            initial = DateDeMiseEnLigne.versLeCalendrier(valeur),
            onChoisir = {
                jourOuvert = false
                jour = it
            },
            onAnnuler = { jourOuvert = false },
        )
    }
    jour?.let { choisi ->
        val moment = DateDeMiseEnLigne.moment(valeur)
        ChoixDeLHeure(
            titre = libelle,
            heure = moment?.hour ?: HEURE_PROPOSEE,
            minute = moment?.minute ?: 0,
            onChoisir = { heure, minute ->
                jour = null
                onChange(
                    formulaire.avec(
                        champ,
                        DateDeMiseEnLigne.depuisLeCalendrier(choisi, heure, minute),
                    ),
                )
            },
            onAnnuler = { jour = null },
        )
    }
}

/** Le début d'une journée d'école, quand aucune heure n'est encore choisie. */
private const val HEURE_PROPOSEE = 8

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ChoixDuJour(initial: Long?, onChoisir: (Long) -> Unit, onAnnuler: () -> Unit) {
    SansAccent {
        val calendrier = rememberDatePickerState(initialSelectedDateMillis = initial)
        DatePickerDialog(
            onDismissRequest = onAnnuler,
            confirmButton = {
                LienSecondaire(
                    libelle = texte("common.continue"),
                    onClick = { calendrier.selectedDateMillis?.let(onChoisir) },
                    etiquetteDeTest = EtiquettesAdmin.CONFIRMATION,
                    actif = calendrier.selectedDateMillis != null,
                )
            },
            dismissButton = {
                LienSecondaire(texte("common.cancel"), onAnnuler, EtiquettesAdmin.ANNULER)
            },
        ) { DatePicker(state = calendrier) }
    }
}

/** L'heure au clavier plutôt qu'au cadran : TalkBack et les grands textes y tiennent. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun ChoixDeLHeure(
    titre: String,
    heure: Int,
    minute: Int,
    onChoisir: (Int, Int) -> Unit,
    onAnnuler: () -> Unit,
) {
    SansAccent {
        val horloge = rememberTimePickerState(initialHour = heure, initialMinute = minute)
        AlertDialog(
            onDismissRequest = onAnnuler,
            title = { Text(titre) },
            text = {
                Column(modifier = Modifier.verticalScroll(rememberScrollState())) {
                    TimeInput(state = horloge)
                }
            },
            confirmButton = {
                LienSecondaire(
                    libelle = texte("common.continue"),
                    onClick = { onChoisir(horloge.hour, horloge.minute) },
                    etiquetteDeTest = EtiquettesAdmin.CONFIRMATION,
                )
            },
            dismissButton = {
                LienSecondaire(texte("common.cancel"), onAnnuler, EtiquettesAdmin.ANNULER)
            },
        )
    }
}

/**
 * UN SEUL ACCENT PAR ÉCRAN : Material peint un jour ou une option choisis en
 * `primary`, qui est le corail du bouton principal. Dans une boîte, l'indigo le
 * remplace.
 */
@Composable
internal fun SansAccent(contenu: @Composable () -> Unit) {
    val couleurs = MaterialTheme.colorScheme
    MaterialTheme(
        colorScheme = couleurs.copy(
            primary = couleurs.secondary,
            onPrimary = couleurs.onSecondary,
            primaryContainer = couleurs.secondaryContainer,
            onPrimaryContainer = couleurs.onSecondaryContainer,
        ),
        shapes = MaterialTheme.shapes,
        typography = MaterialTheme.typography,
        content = contenu,
    )
}

/**
 * Un lien dont le nom ne suffit pas hors de son contexte. Dans une liste de deux
 * cents « Modifier », TalkBack dit aussi lequel.
 */
@Composable
internal fun LienNomme(
    geste: String,
    sujet: String,
    onClick: () -> Unit,
    etiquetteDeTest: String,
    actif: Boolean = true,
) {
    LienSecondaire(
        libelle = geste,
        onClick = onClick,
        etiquetteDeTest = etiquetteDeTest,
        modifier = Modifier.semantics { contentDescription = "$geste, $sujet" },
        actif = actif,
    )
}

/** Le nom d'une colonne et sa valeur. À la ligne quand le texte grossit. */
@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun Colonne(libelle: String, valeur: String) {
    FlowRow(
        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
        modifier = Modifier.semantics(mergeDescendants = true) {},
    ) {
        TexteDAppoint(libelle)
        Text(text = valeur, style = MaterialTheme.typography.bodyMedium)
    }
}

/**
 * LE CADRE D'UNE LONGUE LISTE. `CadreDEcran` compose tout d'avance, ce qui va
 * pour un formulaire ; deux cents cartes demandent une liste paresseuse.
 *
 * [messages] reste sous la liste : le refus d'un geste fait sur la centième carte
 * ne se verrait pas en haut de l'écran.
 */
@Composable
internal fun CadreDeListe(
    titre: String,
    etiquette: String,
    messages: @Composable () -> Unit,
    contenu: LazyListScope.() -> Unit,
) {
    Column(modifier = Modifier.fillMaxSize()) {
        LazyColumn(
            modifier = Modifier.weight(1f).testTag(etiquette),
            contentPadding = PaddingValues(OverLearnSpace.panelPadding),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
        ) {
            item(key = "titre") {
                Text(text = titre, style = MaterialTheme.typography.displayMedium)
            }
            contenu()
        }
        Column(modifier = Modifier.padding(horizontal = OverLearnSpace.panelPadding)) {
            messages()
        }
    }
}
