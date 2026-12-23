package fr.overlearn.app.ui.connexion

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.ChampDeTexte
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.visiteur.TypeDeTexteLegal

/** Les écrans d'accès au compte, autour de la connexion. */
public object EtiquettesAcces {
    public const val OUBLIE_OUVRIR: String = "connexion.oublie"
    public const val INSCRIPTION_OUVRIR: String = "connexion.inscription"
    public const val DEMO_OUVRIR: String = "connexion.demo"

    public const val OUBLIE: String = "acces.oublie"
    public const val OUBLIE_ADRESSE: String = "acces.oublie.adresse"
    public const val OUBLIE_ENVOYER: String = "acces.oublie.envoyer"

    public const val INSCRIPTION: String = "acces.inscription"
    public const val INSCRIPTION_ADRESSE: String = "acces.inscription.adresse"
    public const val INSCRIPTION_MOT_DE_PASSE: String = "acces.inscription.motDePasse"
    public const val INSCRIPTION_ENVOYER: String = "acces.inscription.envoyer"
    public const val INSCRIPTION_FERMEE: String = "acces.inscription.fermee"
    public fun texteLegal(type: TypeDeTexteLegal): String = "acces.legal.${type.code}"

    public const val COURRIEL: String = "acces.courriel"
    public const val VERS_LA_CONNEXION: String = "acces.connexion"
    public const val ERREUR: String = "acces.erreur"
    public const val SUCCES: String = "acces.succes"
}

/**
 * MOT DE PASSE OUBLIÉ. Le lien reçu par courriel ouvre LE SITE, où le nouveau
 * mot de passe se choisit ; l'application n'intercepte rien.
 */
@Composable
public fun MotDePasseOublieEcran(
    etat: EtatDuVisiteur,
    adresseInitiale: String,
    onEnvoyer: (String) -> Unit,
    onConnexion: () -> Unit,
) {
    var adresse by remember { mutableStateOf(adresseInitiale) }
    CadreDEcran(
        titre = texte("auth.reset.request.title"),
        intro = texte("auth.reset.request.body"),
        etiquette = EtiquettesAcces.OUBLIE,
        action = {
            BoutonPrincipal(
                libelle = texte("auth.reset.request.submit"),
                onClick = { onEnvoyer(adresse) },
                actif = !etat.enCours,
                etiquetteDeTest = EtiquettesAcces.OUBLIE_ENVOYER,
            )
            Retours(etat)
            VersLaConnexion("auth.signIn.title", onConnexion)
        },
    ) {
        ChampDeTexte(
            valeur = adresse,
            onValeurChangee = { adresse = it },
            libelle = texte("common.email"),
            derniereAction = true,
            etiquetteDeTest = EtiquettesAcces.OUBLIE_ADRESSE,
        )
    }
}

/**
 * CRÉER UN COMPTE PARENT, OU DIRE POURQUOI ON NE PEUT PAS ENCORE.
 *
 * La vraie fermeture est l'interrupteur du serveur d'authentification ; cet
 * écran décide seulement de ce qu'il raconte. Fermée, l'inscription ne laisse
 * pas une impasse : la démonstration est la destination du moment.
 */
@Composable
public fun InscriptionEcran(
    etat: EtatDuVisiteur,
    onEnvoyer: (adresse: String, motDePasse: String) -> Unit,
    onTexteLegal: (TypeDeTexteLegal) -> Unit,
    onDemo: () -> Unit,
    onConnexion: () -> Unit,
) {
    if (etat.reglages?.inscriptionOuverte != true) {
        CadreDEcran(
            titre = texte("signup.closed.title"),
            etiquette = EtiquettesAcces.INSCRIPTION_FERMEE,
            action = {
                if (etat.reglages?.demoOuverte != false) {
                    BoutonPrincipal(
                        libelle = texte("site.cta.demo"),
                        onClick = onDemo,
                        etiquetteDeTest = EtiquettesAcces.DEMO_OUVRIR,
                    )
                }
                VersLaConnexion("auth.signUp.haveAccount", onConnexion)
            },
        ) {
            Retours(etat)
            Text(
                text = texte("signup.closed.body"),
                style = MaterialTheme.typography.bodyLarge,
            )
        }
        return
    }

    var adresse by remember { mutableStateOf("") }
    var motDePasse by remember { mutableStateOf("") }
    CadreDEcran(
        titre = texte("auth.signUp.title"),
        intro = texte("auth.signUp.intro"),
        etiquette = EtiquettesAcces.INSCRIPTION,
        action = {
            BoutonPrincipal(
                libelle = texte("auth.signUp.submit"),
                onClick = { onEnvoyer(adresse, motDePasse) },
                actif = !etat.enCours,
                etiquetteDeTest = EtiquettesAcces.INSCRIPTION_ENVOYER,
            )
            Retours(etat)
            VersLaConnexion("auth.signUp.haveAccount", onConnexion)
        },
    ) {
        ChampDeTexte(
            valeur = adresse,
            onValeurChangee = { adresse = it },
            libelle = texte("common.email"),
            etiquetteDeTest = EtiquettesAcces.INSCRIPTION_ADRESSE,
        )
        ChampDeTexte(
            valeur = motDePasse,
            onValeurChangee = { motDePasse = it },
            libelle = texte("common.password"),
            motDePasse = true,
            derniereAction = true,
            etiquetteDeTest = EtiquettesAcces.INSCRIPTION_MOT_DE_PASSE,
        )
        Text(text = texte("common.passwordHint"), style = MaterialTheme.typography.bodyMedium)
        // Lisibles AVANT le compte : on n'accepte pas un texte qu'on n'a pas pu lire.
        TypeDeTexteLegal.entries.forEach { type ->
            LienSecondaire(
                libelle = texte(type.cleDuLien),
                onClick = { onTexteLegal(type) },
                etiquetteDeTest = EtiquettesAcces.texteLegal(type),
            )
        }
    }
}

/** « VÉRIFIEZ VOTRE BOÎTE » : le lien reçu active le compte. */
@Composable
public fun VerifierLeCourrielEcran(adresse: String, onConnexion: () -> Unit) {
    CadreDEcran(
        titre = texte("auth.confirm.title"),
        etiquette = EtiquettesAcces.COURRIEL,
        action = { VersLaConnexion("auth.signIn.title", onConnexion) },
    ) {
        Text(
            text = texte("auth.confirm.body", mapOf("email" to adresse)),
            style = MaterialTheme.typography.bodyLarge,
        )
    }
}

@Composable
private fun Retours(etat: EtatDuVisiteur) {
    etat.cleDErreur?.let {
        Encart(texte(it), etiquetteDeTest = EtiquettesAcces.ERREUR)
    }
    etat.cleDeSucces?.let {
        Encart(texte(it), erreur = false, etiquetteDeTest = EtiquettesAcces.SUCCES)
    }
}

@Composable
private fun VersLaConnexion(cle: String, onConnexion: () -> Unit) {
    LienSecondaire(
        libelle = texte(cle),
        onClick = onConnexion,
        etiquetteDeTest = EtiquettesAcces.VERS_LA_CONNEXION,
    )
}
