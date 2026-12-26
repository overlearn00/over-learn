package fr.overlearn.app.ui.parent

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.ChampDeTexte
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.parent.ApercuDEnfant
import fr.overlearn.core.parent.EtatDuCompte
import fr.overlearn.core.parent.NiveauScolaire
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.core.parent.niveauFerme
import fr.overlearn.core.parent.niveauxProposes
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LES PROFILS ENFANTS — prénom et niveau, rien d'autre.
 *
 * C'est tout ce que le produit collecte sur un enfant (CLAUDE.md), et c'est
 * donc tout ce que ces écrans savent demander. Pas de date de naissance, pas
 * d'adresse, pas de photo : un champ qui n'existe pas ne se remplit pas « juste
 * pour voir ».
 *
 * L'AVATAR EST SUR LES DEUX CARTES, ET IL ARRIVE AVEC ELLES (lot M). Il a
 * longtemps manqué, et la raison était en base : `children_for_device()` ne
 * rendait pas `children.avatar`, donc une carte qui l'aurait dessiné aurait eu
 * un second appel à faire. Le lot J rend maintenant le CHOIX de l'enfant et la
 * table des formes de ses pièces publiées dans la MÊME réponse. Le dessin est
 * confié à [AvatarDeLaCarte], qui réemploie le dessinateur de l'éditeur
 * d'avatar — voir `CarteDEnfant.kt` pour le repli et la décision
 * d'accessibilité.
 *
 * LA LIMITE DE PROFILS NE SE CALCULE PAS ICI. `peutAjouterUnEnfant` est un
 * champ rendu par `account_state()`, qu'un trigger tient (OL002). L'écran
 * cache le bouton quand le serveur dit non — et si un chemin l'atteignait
 * quand même, la base refuserait avec le même message. Deux clients qui
 * recalculeraient la limite finiraient par être deux limites.
 */
@Composable
public fun FormulaireEnfant(
    titre: String,
    intro: String?,
    niveaux: List<NiveauScolaire>,
    langue: String,
    formulaire: EtatDuFormulaire,
    prenomInitial: String = "",
    niveauInitial: String = "",
    onEnvoyer: (prenom: String, niveau: String) -> Unit,
) {
    var prenom by remember(prenomInitial) { mutableStateOf(prenomInitial) }
    var niveau by remember(niveauInitial) { mutableStateOf(niveauInitial) }

    CadreDEcran(
        titre = titre,
        intro = intro,
        etiquette = EtiquettesParent.ENFANT_FORMULAIRE,
        action = {
            // LE BOUTON NE DÉFILE PAS AVEC LA LISTE DES NIVEAUX : de CP à
            // Terminale, elle passe sous le bas de l'écran, clavier ouvert.
            BoutonPrincipal(
                libelle = texte("common.save"),
                onClick = { onEnvoyer(prenom, niveau) },
                actif = !formulaire.enCours,
                etiquetteDeTest = EtiquettesParent.ENFANT_ENVOYER,
            )
            formulaire.cleDErreur?.let {
                Encart(texte(it), etiquetteDeTest = EtiquettesParent.ERREUR)
            }
            formulaire.cleDeSucces?.let {
                Encart(texte(it), erreur = false, etiquetteDeTest = EtiquettesParent.SUCCES)
            }
        },
    ) {
        ChampDeTexte(
            valeur = prenom,
            onValeurChangee = { prenom = it },
            libelle = texte("common.firstName"),
            etiquetteDeTest = EtiquettesParent.ENFANT_PRENOM,
        )
        Text(text = texte("common.level"), style = MaterialTheme.typography.titleMedium)
        // Les niveaux viennent de `school_levels`, avec leur étiquette par
        // langue : aucune liste de niveaux n'est écrite dans le client, sans
        // quoi un niveau ajouté en base n'apparaîtrait jamais ici.
        //
        // UN NIVEAU FERMÉ RESTE COCHÉ POUR L'ENFANT QUI LE PORTE : changer un
        // prénom ne doit jamais changer un niveau (`niveauxProposes`).
        if (niveauFerme(niveaux, niveauInitial)) {
            Text(
                text = texte("children.level.closed.hint"),
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.testTag(EtiquettesParent.NIVEAU_FERME),
            )
        }
        niveauxProposes(niveaux, niveauInitial).forEach { option ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = OverLearnSize.touchTarget)
                    .selectable(
                        selected = niveau == option.code,
                        onClick = { niveau = option.code },
                        role = Role.RadioButton,
                    )
                    .testTag(EtiquettesParent.niveau(option.code)),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
            ) {
                RadioButton(selected = niveau == option.code, onClick = null)
                Text(text = option.nom(langue), style = MaterialTheme.typography.bodyLarge)
            }
        }
    }
}

/**
 * « QUI JOUE ? » — la porte d'entrée quotidienne.
 *
 * C'est l'écran qu'un enfant voit en premier, et il ne contient donc AUCUNE
 * action d'adulte : l'espace parent est derrière un bouton qui mène au verrou.
 * Un enfant qui touche partout ne doit pas pouvoir changer un niveau ni
 * supprimer un profil.
 */
@Composable
public fun QuiJoueEcran(
    enfants: List<ProfilEnfant>,
    langue: String,
    onEnfantChoisi: (ProfilEnfant) -> Unit,
    onEspaceParent: () -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(OverLearnSpace.panelPadding)
            .testTag(EtiquettesParent.QUI_JOUE),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
    ) {
        Text(text = texte("children.picker.title"), style = MaterialTheme.typography.displayLarge)
        Text(text = texte("children.picker.intro"), style = MaterialTheme.typography.bodyLarge)
        enfants.forEach { enfant ->
            Card(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = OverLearnSize.controlTall)
                    .clickable { onEnfantChoisi(enfant) }
                    .testTag(EtiquettesParent.enfant(enfant.id)),
            ) {
                // L'AVATAR D'ABORD, LE PRÉNOM ENSUITE : c'est l'ordre du web et
                // d'iOS, et c'est aussi l'ordre de lecture d'un enfant qui ne
                // lit pas encore. Il reconnaît son portrait avant son prénom.
                Row(
                    modifier = Modifier.padding(
                        horizontal = OverLearnSpace.cardPaddingInline,
                        vertical = OverLearnSpace.cardPaddingBlock,
                    ),
                    verticalAlignment = Alignment.CenterVertically,
                    horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
                ) {
                    AvatarDeLaCarte(enfant = enfant)
                    Column {
                        Text(text = enfant.prenom, style = MaterialTheme.typography.titleMedium)
                        Text(
                            text = texte(
                                "child.home.level",
                                mapOf("level" to enfant.niveau(langue)),
                            ),
                            style = MaterialTheme.typography.bodyMedium,
                        )
                    }
                }
            }
        }
        /*
          AUCUN PROFIL — ET POURTANT CET ÉCRAN EST ATTEIGNABLE (lot A11).

          `RouteParent.depuis` envoie un compte sans enfant vers « Ajouter un
          premier enfant », donc ce vide n'est pas celui du premier jour. Il
          arrive quand les DEUX LECTURES SE CONTREDISENT : `account_state` dit
          `children_count > 0` et `children_for_device` ne rend aucune ligne
          — un profil supprimé depuis un autre appareil, le temps d'un
          rechargement. L'écran disait alors « Aucun profil pour l'instant. »
          sans titre, et le web comme iOS posent les DEUX : un titre qui nomme
          la situation, une phrase qui la raconte.

          LA PHRASE N'EST PAS CELLE DE L'ESPACE PARENT, et c'est le couple
          d'iOS (`ChildrenViews`) : ici l'adulte n'ajoute pas de profil, il
          passe par l'espace parent. Constater, donc, au lieu de demander.
        */
        if (enfants.isEmpty()) {
            EtatVide(
                vide = VideNomme.QUI_JOUE_SANS_ENFANT,
                etiquetteDeTest = EtiquettesParent.QUI_JOUE_SANS_ENFANT,
            )
        }
        BoutonPrincipal(
            libelle = texte("nav.parentArea"),
            onClick = onEspaceParent,
            etiquetteDeTest = EtiquettesParent.ESPACE_OUVRIR,
        )
    }
}

/**
 * L'ESPACE PARENT — la liste des profils, et ce qu'on peut en faire.
 *
 * Le compteur « n profils sur m possibles » et la présence du bouton
 * « Ajouter » viennent tous deux du serveur (`children_count`, `max_children`,
 * `can_add_child`). L'écran n'additionne rien.
 */
@Composable
public fun EspaceParentEcran(
    compte: EtatDuCompte,
    enfants: List<ProfilEnfant>,
    langue: String,
    onAjouter: () -> Unit,
    onModifier: (ProfilEnfant) -> Unit,
    onSupprimer: (ProfilEnfant) -> Unit,
    onReglages: () -> Unit,
    onAbonnement: () -> Unit,
    apercus: Map<String, ApercuDEnfant> = emptyMap(),
    matieres: List<Matiere> = emptyList(),
    onProgres: (ProfilEnfant) -> Unit = {},
    onMessages: () -> Unit = {},
    onModeEnfant: () -> Unit = {},
    /** `null` pour un parent : le lien n'existe que pour l'équipe. */
    onAdministration: (() -> Unit)? = null,
) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(OverLearnSpace.panelPadding)
            .testTag(EtiquettesParent.ESPACE_PARENT),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
    ) {
        Text(text = texte("parent.area.title"), style = MaterialTheme.typography.displayMedium)
        Text(text = texte("parent.area.intro"), style = MaterialTheme.typography.bodyLarge)
        // Rendre le téléphone à l'enfant : le verrou se referme derrière.
        if (enfants.isNotEmpty()) {
            LienSecondaire(
                libelle = texte("nav.childMode"),
                onClick = onModeEnfant,
                etiquetteDeTest = EtiquettesParent.MODE_ENFANT,
            )
        }
        Text(
            text = texte(
                "children.count",
                mapOf(
                    "count" to compte.nombreDEnfants.toString(),
                    "max" to compte.enfantsAuMaximum.toString(),
                ),
            ),
            style = MaterialTheme.typography.bodyLarge,
        )
        /*
          AUCUN PROFIL : UN TITRE ET UNE PHRASE, PAS UNE PAGE BLANCHE (lot A11).

          Cet écran ne disait RIEN quand la liste était vide : le parent lisait
          « 0 profil sur 3 possibles », puis un blanc, puis « Ajouter un profil
          enfant ». Le compteur et la liste viennent de deux lectures
          différentes (`account_state` et `children_for_device`), donc ils
          peuvent se contredire — et le blanc ressemblait alors à un
          chargement sans fin.

          LA SORTIE EST LE BOUTON CORAIL JUSTE EN DESSOUS, pas un second accent
          posé dans le vide : c'est exactement ce que fait le web
          (`EmptyState` avec `action`), et c'est pourquoi `EtatVide` n'a pas
          de bouton à lui.
        */
        if (enfants.isEmpty()) {
            EtatVide(
                vide = VideNomme.ESPACE_PARENT_SANS_ENFANT,
                etiquetteDeTest = EtiquettesParent.ESPACE_SANS_ENFANT,
            )
        }
        enfants.forEach { enfant ->
            Card(
                modifier = Modifier
                    .fillMaxWidth()
                    .testTag(EtiquettesParent.carteDeLEnfant(enfant.id)),
            ) {
                Column(
                    modifier = Modifier.padding(
                        horizontal = OverLearnSpace.cardPaddingInline,
                        vertical = OverLearnSpace.cardPaddingBlock,
                    ),
                    verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
                ) {
                    Row(
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
                    ) {
                        AvatarDeLaCarte(enfant = enfant)
                        Column {
                            Text(
                                text = enfant.prenom,
                                style = MaterialTheme.typography.titleMedium,
                                modifier = Modifier.semantics { heading() },
                            )
                            Text(
                                text = texte(
                                    "child.home.level",
                                    mapOf("level" to enfant.niveau(langue)),
                                ),
                                style = MaterialTheme.typography.bodyMedium,
                            )
                        }
                    }
                    // LA CARTE PARAÎT AVANT SES CHIFFRES : prénom et niveau
                    // viennent de la liste déjà lue, le suivi se pose ensuite.
                    apercus[enfant.id]?.let { apercu ->
                        SuiviDeLaCarte(
                            idDeLEnfant = enfant.id,
                            apercu = apercu,
                            matieres = matieres,
                            langue = langue,
                            fuseau = compte.timezone,
                        )
                    }
                    LienSecondaire(
                        libelle = texte("progress.see"),
                        onClick = { onProgres(enfant) },
                        etiquetteDeTest = EtiquettesParent.progresDeLEnfant(enfant.id),
                    )
                    Row(horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm)) {
                        LienSecondaire(
                            libelle = texte("common.edit"),
                            onClick = { onModifier(enfant) },
                            etiquetteDeTest = EtiquettesParent.modifierLEnfant(enfant.id),
                        )
                        LienSecondaire(
                            libelle = texte("common.delete"),
                            onClick = { onSupprimer(enfant) },
                            etiquetteDeTest = EtiquettesParent.supprimerLEnfant(enfant.id),
                        )
                    }
                }
            }
        }
        // LE BOUTON DISPARAÎT QUAND LE SERVEUR DIT NON (`can_add_child`), et la
        // phrase du refus OL002 prend sa place : la même que la base dirait.
        if (compte.peutAjouterUnEnfant) {
            BoutonPrincipal(
                libelle = texte("children.add"),
                onClick = onAjouter,
                etiquetteDeTest = EtiquettesParent.ENFANTS_AJOUTER,
            )
        } else {
            Text(
                text = texte("error.OL002"),
                style = MaterialTheme.typography.bodyMedium,
                modifier = Modifier.testTag(EtiquettesParent.LIMITE_DE_PROFILS),
            )
        }
        LienSecondaire(
            libelle = texte("notifications.title"),
            onClick = onMessages,
            etiquetteDeTest = EtiquettesParent.MESSAGES_OUVRIR,
        )
        LienSecondaire(
            libelle = texte("nav.settings"),
            onClick = onReglages,
            etiquetteDeTest = EtiquettesParent.REGLAGES_OUVRIR,
        )
        LienSecondaire(
            libelle = texte("billing.menu"),
            onClick = onAbonnement,
            etiquetteDeTest = EtiquettesParent.ABONNEMENT,
        )
        if (onAdministration != null) LienDAdministration(onAdministration)
    }
}

/** Le retour d'un membre d'équipe vers l'administration (ADR 0092). */
@Composable
internal fun LienDAdministration(onClick: () -> Unit) {
    LienSecondaire(
        libelle = texte("admin.title"),
        onClick = onClick,
        etiquetteDeTest = EtiquettesParent.ADMINISTRATION,
    )
}
