package fr.overlearn.app.ui.legal

import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.donnees.PasserelleVisiteur
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.api.ErrorKeys
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.visiteur.TexteLegal
import fr.overlearn.core.visiteur.TypeDeTexteLegal

public object EtiquettesLegales {
    public const val TEXTE: String = "legal.texte"
    public const val FERMER: String = "legal.fermer"
    public const val CHARGEMENT: String = "legal.chargement"
    public const val ERREUR: String = "legal.erreur"
}

/**
 * LES CONDITIONS ET LA CONFIDENTIALITÉ, LISIBLES DANS L'APPLICATION — avant le
 * compte comme au moment du consentement. On ne peut pas demander un accord sur
 * un texte qu'on ne montre pas. Le corps vient de `legal_documents`, comme sur
 * le site, et le brouillon d'Aïda n'y paraît jamais (RLS).
 */
@Composable
public fun TexteLegalEcran(
    type: TypeDeTexteLegal,
    passerelle: PasserelleVisiteur?,
    onRetour: () -> Unit,
) {
    val locale = LocalTextes.current.locale
    var document by remember(type) { mutableStateOf<TexteLegal?>(null) }
    var cleDErreur by remember(type) { mutableStateOf<String?>(null) }

    LaunchedEffect(type, passerelle) {
        try {
            document = passerelle?.texteLegal(type)
            if (document == null) cleDErreur = ErrorKeys.GENERIC
        } catch (refus: RefusDuServeur) {
            cleDErreur = refus.cle
        }
    }

    CadreDEcran(
        titre = document?.titre(locale.code)?.takeIf { it.isNotEmpty() } ?: texte(type.cleDuLien),
        etiquette = EtiquettesLegales.TEXTE,
        action = {
            LienSecondaire(
                libelle = texte("common.back"),
                onClick = onRetour,
                etiquetteDeTest = EtiquettesLegales.FERMER,
            )
        },
    ) {
        cleDErreur?.let { Encart(texte(it), etiquetteDeTest = EtiquettesLegales.ERREUR) }
        val lu = document
        if (lu == null) {
            if (cleDErreur == null) {
                CircularProgressIndicator(
                    modifier = Modifier.testTag(EtiquettesLegales.CHARGEMENT),
                )
            }
            return@CadreDEcran
        }
        val date = Dates.jourLong(lu.publieLe, locale, null)
        Text(
            text = if (date.isEmpty()) {
                texte("consent.version", mapOf("version" to lu.version))
            } else {
                texte("legal.publishedOn", mapOf("version" to lu.version, "date" to date))
            },
            style = MaterialTheme.typography.bodyMedium,
        )
        lu.blocs(locale.code).forEach { bloc ->
            if (bloc.titre) {
                Text(
                    text = bloc.texte,
                    style = MaterialTheme.typography.titleMedium,
                    modifier = Modifier.semantics { heading() },
                )
            } else {
                Text(text = bloc.texte, style = MaterialTheme.typography.bodyLarge)
            }
        }
    }
}
