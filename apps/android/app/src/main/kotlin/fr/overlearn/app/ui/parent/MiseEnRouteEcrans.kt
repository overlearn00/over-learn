package fr.overlearn.app.ui.parent

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.CaseACocher
import fr.overlearn.app.ui.composants.ChampDeTexte
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.parent.DocumentLegal
import fr.overlearn.core.visiteur.TypeDeTexteLegal
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LES TROIS PORTES DE LA MISE EN ROUTE : consentement, code parental, premier
 * enfant.
 *
 * Elles ne sont PAS dans une pile de navigation, et c'est la décision de
 * l'ADR 0072 : ce sont des portes, pas des destinations. Un parent qui vient
 * d'accepter les textes ne doit pas pouvoir revenir en arrière vers un écran
 * qui lui redemanderait d'accepter ; c'est `account_state()` qui dit, après
 * chaque écriture, quelle porte reste ouverte.
 *
 * TOUS LES REFUS S'AFFICHENT DANS L'ÉCRAN, à l'endroit du geste. Leçon D5
 * d'iOS : un refus montré seulement dans une boîte système est tombé dans le
 * vide pendant toute une recette, et personne n'a compris pourquoi « rien ne
 * se passait ».
 */
@Composable
private fun Cadre(
    etiquette: String,
    titre: String,
    intro: String?,
    formulaire: EtatDuFormulaire,
    libelleDuBouton: String,
    onEnvoyer: () -> Unit,
    etiquetteDuBouton: String,
    contenu: @Composable () -> Unit,
) {
    CadreDEcran(
        titre = titre,
        intro = intro,
        etiquette = etiquette,
        action = {
            BoutonPrincipal(
                libelle = libelleDuBouton,
                onClick = onEnvoyer,
                actif = !formulaire.enCours,
                etiquetteDeTest = etiquetteDuBouton,
            )
            formulaire.cleDErreur?.let {
                Encart(texte(it), etiquetteDeTest = EtiquettesParent.ERREUR)
            }
            formulaire.cleDeSucces?.let {
                Encart(texte(it), erreur = false, etiquetteDeTest = EtiquettesParent.SUCCES)
            }
        },
    ) {
        contenu()
    }
}

/**
 * LE CONSENTEMENT PARENTAL — horodaté par la base, avec la version acceptée.
 *
 * Les deux cases sont obligatoires, et c'est la base qui enregistre QUELLE
 * version a été acceptée : si un nouveau texte est publié pendant que cet écran
 * est ouvert, `record_consent` refuse (OL005) plutôt que de tracer un accord
 * sur un texte que personne n'a lu.
 */
@Composable
public fun ConsentementEcran(
    documents: List<DocumentLegal>,
    langue: String,
    formulaire: EtatDuFormulaire,
    onAccepter: (Boolean, Boolean) -> Unit,
    /** Un accord existe déjà, sur d'anciennes versions : on le dit. */
    renouvellement: Boolean = false,
    /** Le lecteur du texte complet. `null` : le titre s'affiche sans s'ouvrir. */
    lecteur: (@Composable (type: TypeDeTexteLegal, onRetour: () -> Unit) -> Unit)? = null,
) {
    var cgu by remember { mutableStateOf(false) }
    var confidentialite by remember { mutableStateOf(false) }

    // Le lecteur s'ouvre ICI, sous les deux cases : revenir de la lecture ne
    // doit pas décocher ce que le parent avait coché.
    var aLire by rememberSaveable { mutableStateOf<String?>(null) }
    val typeALire = TypeDeTexteLegal.depuis(aLire)
    if (typeALire != null && lecteur != null) {
        BackHandler { aLire = null }
        lecteur(typeALire) { aLire = null }
        return
    }

    Cadre(
        etiquette = EtiquettesParent.CONSENTEMENT,
        titre = texte("consent.title"),
        intro = texte("consent.intro"),
        formulaire = formulaire,
        libelleDuBouton = texte("consent.submit"),
        onEnvoyer = { onAccepter(cgu, confidentialite) },
        etiquetteDuBouton = EtiquettesParent.CONSENTEMENT_ENVOYER,
    ) {
        if (renouvellement) {
            Encart(
                texte("consent.updated.notice"),
                erreur = false,
                etiquetteDeTest = EtiquettesParent.CONSENTEMENT_RENOUVELE,
            )
        }
        CaseACocher(
            cochee = cgu,
            onChange = { cgu = it },
            libelle = texte("consent.accept.terms"),
            etiquette = EtiquettesParent.CONSENTEMENT_CGU,
        )
        CaseACocher(
            cochee = confidentialite,
            onChange = { confidentialite = it },
            libelle = texte("consent.accept.privacy"),
            etiquette = EtiquettesParent.CONSENTEMENT_CONFIDENTIALITE,
        )
        documents.forEach { document ->
            // Le titre et le corps viennent de la base, par langue.
            val libelle = texte("consent.read", mapOf("title" to document.titre(langue)))
            if (lecteur == null) {
                Text(text = libelle, style = MaterialTheme.typography.bodyMedium)
            } else {
                LienSecondaire(
                    libelle = libelle,
                    onClick = { aLire = document.type },
                    etiquetteDeTest = EtiquettesParent.consentementLire(document.type),
                )
            }
            Text(
                text = texte("consent.version", mapOf("version" to document.version)),
                style = MaterialTheme.typography.bodyMedium,
            )
        }
    }
}

/**
 * CHOISIR LE CODE PARENTAL — quatre à six chiffres.
 *
 * Le format est vérifié ici AVANT l'appel, et ce n'est pas une règle : la règle
 * est en base. C'est de la saisie — envoyer un code à trois chiffres ferait
 * compter un essai pour rien, et cinq hésitations verrouilleraient le compte un
 * quart d'heure.
 *
 * `actuelDemande` sert au changement de code depuis les réglages : la base
 * demande alors le code courant, et répond `wrong_current_pin` — un STATUT, pas
 * une exception.
 */
@Composable
public fun CodeParentalEcran(
    formulaire: EtatDuFormulaire,
    actuelDemande: Boolean = false,
    onEnvoyer: (nouveau: String, confirmation: String, actuel: String?) -> Unit,
) {
    var actuel by remember { mutableStateOf("") }
    var nouveau by remember { mutableStateOf("") }
    var confirmation by remember { mutableStateOf("") }

    Cadre(
        etiquette = EtiquettesParent.CODE_CHOISIR,
        titre = texte(if (actuelDemande) "pin.change.title" else "onboarding.pin.title"),
        intro = texte("onboarding.pin.intro"),
        formulaire = formulaire,
        libelleDuBouton =
            texte(if (actuelDemande) "pin.change.submit" else "onboarding.pin.submit"),
        onEnvoyer = { onEnvoyer(nouveau, confirmation, actuel.takeIf { actuelDemande }) },
        etiquetteDuBouton = EtiquettesParent.CODE_ENVOYER,
    ) {
        if (actuelDemande) {
            ChampDeTexte(
                valeur = actuel,
                onValeurChangee = { actuel = it.filter(Char::isDigit) },
                libelle = texte("pin.change.current"),
                motDePasse = true,
                etiquetteDeTest = EtiquettesParent.CODE_ACTUEL,
            )
        }
        ChampDeTexte(
            valeur = nouveau,
            onValeurChangee = { nouveau = it.filter(Char::isDigit) },
            libelle = texte(if (actuelDemande) "pin.change.new" else "onboarding.pin.field"),
            motDePasse = true,
            etiquetteDeTest = EtiquettesParent.CODE_NOUVEAU,
        )
        ChampDeTexte(
            valeur = confirmation,
            onValeurChangee = { confirmation = it.filter(Char::isDigit) },
            libelle = texte("onboarding.pin.confirmField"),
            motDePasse = true,
            derniereAction = true,
            etiquetteDeTest = EtiquettesParent.CODE_CONFIRMATION,
        )
    }
}

/**
 * L'ÉCRAN D'ÉQUIPE SANS SECOND FACTEUR.
 *
 * L'administration reste web (ADR 0054) : l'application n'a rien à ouvrir à un
 * membre d'équipe sans second facteur. Elle le DIT et s'arrête là, plutôt que
 * de boucler sur un écran qui redemanderait un facteur qu'elle ne sait pas
 * inscrire.
 */
@Composable
public fun EquipeSansSecondFacteurEcran() {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(OverLearnSpace.panelPadding)
            .testTag(EtiquettesParent.EQUIPE_SANS_FACTEUR),
        verticalArrangement = Arrangement.Center,
    ) {
        Text(text = texte("error.OL032"), style = MaterialTheme.typography.bodyLarge)
    }
}
