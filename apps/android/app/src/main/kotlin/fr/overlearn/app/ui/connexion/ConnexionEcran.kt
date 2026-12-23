package fr.overlearn.app.ui.connexion

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.ChampDeTexte
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.visiteur.ReglagesDuSite
import fr.overlearn.designtokens.OverLearnSpace

/**
 * L'ÉCRAN DE CONNEXION D'UN PARENT.
 *
 * TOUT texte vient de `ui_strings` — titre, libellés, bouton, erreur. Aucune
 * phrase n'est écrite ici (CLAUDE.md, et la barrière `pnpm guards` le vérifie).
 *
 * `verticalScroll` n'est pas du zèle : en paysage, sur un téléphone, le clavier
 * mange la moitié de la hauteur et le bouton d'envoi passerait sous le pli.
 *
 * `etiquetteDeTest` plutôt qu'une recherche par texte dans les tests Compose :
 * un test qui cherche « Se connecter » se casse le jour où Aïda change la
 * phrase en base, ce qu'elle a parfaitement le droit de faire.
 */
public object EtiquettesConnexion {
    public const val ADRESSE: String = "connexion.adresse"
    public const val MOT_DE_PASSE: String = "connexion.motDePasse"
    public const val ENVOYER: String = "connexion.envoyer"
    public const val ERREUR: String = "connexion.erreur"
    public const val TITRE: String = "connexion.titre"
}

@Composable
public fun ConnexionEcran(
    etat: EtatConnexion,
    onAdresse: (String) -> Unit,
    onMotDePasse: (String) -> Unit,
    onEnvoyer: () -> Unit,
    modifier: Modifier = Modifier,
    /** `null` : pas encore lu. Aucun lien vers une porte qu'on sait fermée. */
    reglages: ReglagesDuSite? = null,
    onOublie: () -> Unit = {},
    onInscription: () -> Unit = {},
    onDemo: () -> Unit = {},
) {
    Column(
        modifier = modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(
                horizontal = OverLearnSpace.pageGutter,
                vertical = OverLearnSpace.pageTop,
            ),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
    ) {
        Text(
            text = texte("auth.signIn.title"),
            style = MaterialTheme.typography.displayMedium,
            modifier = Modifier.testTag(EtiquettesConnexion.TITRE),
        )

        ChampDeTexte(
            valeur = etat.adresse,
            onValeurChangee = onAdresse,
            libelle = texte("common.email"),
            etiquetteDeTest = EtiquettesConnexion.ADRESSE,
        )

        ChampDeTexte(
            valeur = etat.motDePasse,
            onValeurChangee = onMotDePasse,
            libelle = texte("common.password"),
            motDePasse = true,
            derniereAction = true,
            etiquetteDeTest = EtiquettesConnexion.MOT_DE_PASSE,
        )

        etat.cleDErreur?.let { cle ->
            Encart(texte = texte(cle), etiquetteDeTest = EtiquettesConnexion.ERREUR)
        }

        BoutonPrincipal(
            libelle = if (etat.enCours) texte("common.loading") else texte("auth.signIn.submit"),
            onClick = onEnvoyer,
            actif = etat.peutEnvoyer,
            etiquetteDeTest = EtiquettesConnexion.ENVOYER,

        )

        LienSecondaire(
            libelle = texte("auth.signIn.forgotPassword"),
            onClick = onOublie,
            etiquetteDeTest = EtiquettesAcces.OUBLIE_OUVRIR,
        )
        // Inscription ouverte : créer un compte. Fermée : la démonstration,
        // qui est la vraie destination du moment.
        when {
            reglages == null -> Unit

            reglages.inscriptionOuverte -> LienSecondaire(
                libelle = texte("auth.signIn.noAccount"),
                onClick = onInscription,
                etiquetteDeTest = EtiquettesAcces.INSCRIPTION_OUVRIR,
            )

            else -> LienSecondaire(
                libelle = texte("auth.signIn.tryDemo"),
                onClick = onDemo,
                etiquetteDeTest = EtiquettesAcces.DEMO_OUVRIR,
            )
        }
    }
}
