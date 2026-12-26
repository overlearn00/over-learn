package fr.overlearn.app.ui.admin

import android.app.Activity
import android.view.WindowManager
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.KeyboardType
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.ChampDeTexte
import fr.overlearn.core.admin.ActionDuJournal
import fr.overlearn.core.admin.DetailDuJournal
import fr.overlearn.core.admin.FicheDeReferentiel
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.designtokens.OverLearnSpace

/** Les briques que le lot A5 ajoute : suivi, réglages, formules, équipe, simulation. */

/**
 * AUCUNE CAPTURE tant que cet élément est à l'écran : ni image, ni enregistrement, ni
 * vignette dans le sélecteur d'applications. Pour un secret, montré ou tapé.
 */
@Composable
internal fun EcranSansCapture() {
    val fenetre = (LocalView.current.context as? Activity)?.window
    DisposableEffect(fenetre) {
        fenetre?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        onDispose { fenetre?.clearFlags(WindowManager.LayoutParams.FLAG_SECURE) }
    }
}

/** Le titre d'une carte, annoncé comme tel. */
@Composable
internal fun TitreDeCarte(texte: String) {
    Text(
        text = texte,
        style = MaterialTheme.typography.titleMedium,
        modifier = Modifier.semantics { heading() },
    )
}

/**
 * UN GESTE QUI RETIRE QUELQUE CHOSE, ET SA CONFIRMATION. [sujet] nomme ce qui part, pour
 * TalkBack et pour la boîte : dans une liste, tous les boutons portent le même texte.
 */
@Composable
internal fun GesteAConfirmer(
    geste: String,
    sujet: String,
    message: String?,
    onConfirmer: () -> Unit,
    etiquetteDeTest: String,
    actif: Boolean = true,
) {
    var demande by remember { mutableStateOf(false) }
    BoutonDeRetrait(
        libelle = geste,
        onClick = { demande = true },
        etiquetteDeTest = etiquetteDeTest,
        modifier = Modifier.semantics { contentDescription = "$geste, $sujet" },
        actif = actif,
    )
    if (demande) {
        ConfirmationDeRetrait(
            geste = geste,
            message = listOfNotNull(sujet, message).joinToString("\n\n"),
            onConfirmer = {
                demande = false
                onConfirmer()
            },
            onAnnuler = { demande = false },
        )
    }
}

/** Un mot de passe ou un code : masqué, et tenu par l'écran, jamais par le formulaire. */
@Composable
internal fun ChampSecret(
    champ: String,
    libelle: String,
    valeur: String,
    formulaire: FormulaireDEquipe,
    onChange: (String) -> Unit,
    aide: String,
    clavier: KeyboardType,
) {
    AutourDuChamp(champ, formulaire, aide) {
        ChampDeTexte(
            valeur = valeur,
            onValeurChangee = onChange,
            libelle = libelle,
            motDePasse = true,
            etiquetteDeTest = EtiquettesAdmin.champ(champ),
            clavier = clavier,
        )
    }
}

/** Ce qui passe par le site n'est pas proposé, et l'écran dit pourquoi. */
@Composable
internal fun AdresseDuSiteAbsente() {
    Avis(texte("admin.siteAddress.missing"), Modifier.testTag(EtiquettesAdmin.SANS_SITE))
}

/** Le nom d'un niveau, « (fermé) » compris, ou son code s'il n'est pas lu. */
@Composable
internal fun nomDuNiveau(
    code: String,
    niveaux: List<FicheDeReferentiel>,
    langue: String,
): String {
    val niveau = niveaux.firstOrNull { it.cle == code } ?: return code
    val nom = niveau.titre(langue)
    return if (niveau.estPropose) nom else texte("admin.level.closedOption", mapOf("label" to nom))
}

/** Une action que cette version ne connaît pas garde un nom lisible, jamais sa clé. */
@Composable
internal fun nomDeLAction(action: ActionDuJournal): String =
    texte(action.cle).ifEmpty { texte(ActionDuJournal.CLE_INCONNUE) }

@Composable
internal fun detailEnMots(detail: DetailDuJournal): String = when (detail) {
    is DetailDuJournal.Phrase -> texte(detail.cle, detail.variables)
    is DetailDuJournal.Valeur -> detail.texte
}

/** Des lignes « nom, valeur » serrées. */
@Composable
internal fun Lignes(contenu: @Composable () -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) { contenu() }
}
