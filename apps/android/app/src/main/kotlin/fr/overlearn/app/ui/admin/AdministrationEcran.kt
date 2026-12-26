package fr.overlearn.app.ui.admin

import androidx.activity.compose.BackHandler
import androidx.annotation.DrawableRes
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.R
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.GroupeDuMenu
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.designtokens.OverLearnBreakpoint
import fr.overlearn.designtokens.OverLearnShape
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LA COQUILLE : le menu à côté de l'écran sur une tablette, derrière un bouton
 * sur un téléphone. On arrive sur l'écran, pas sur le menu.
 *
 * Elle ne reçoit que des valeurs et des gestes : les tests la montent sans
 * serveur ni session.
 */
@Composable
internal fun AdministrationEcran(
    role: RoleDEquipe,
    adresse: String,
    etat: EtatEquipe,
    langue: String,
    fuseau: String?,
    onChargerLeTableau: () -> Unit,
    onChangementDEcran: () -> Unit,
    gestesDuSecondFacteur: (retourALAccueil: () -> Unit) -> GestesDuSecondFacteur,
    onFamille: () -> Unit,
    onSeDeconnecter: () -> Unit,
    /** Ce que les exercices, textes et leçons doivent montrer (lot A2). */
    onDemande: (DemandeDeContenu) -> Unit,
    /** Leurs écrans, et le geste qui ouvre une autre entrée du menu. */
    contenus: @Composable (EntiteDeContenu, (EntreeDAdministration) -> Unit) -> Unit,
    /** Une entrée des lots A3 et A4 s'ouvre : elle montre son écran depuis le début. */
    onReference: (EntreeDAdministration) -> Unit,
    /** Listes de référence, textes d'interface et site (A3), images et import (A4). */
    references: @Composable (EntreeDAdministration, (EntreeDAdministration) -> Unit) -> Unit,
) {
    val arrivee = EntreeDAdministration.arrivee(role)
    var choisie by rememberSaveable { mutableStateOf(arrivee) }
    var menuOuvert by rememberSaveable { mutableStateOf(false) }
    // Un rôle peut changer entre deux relectures : un écran qui n'est plus à lui
    // se referme.
    val entree = choisie.takeIf { it.estDisponible && it.estVisiblePour(role) } ?: arrivee

    fun ouvrir(suivante: EntreeDAdministration, demande: DemandeDeContenu? = null) {
        if (!suivante.estDisponible || !suivante.estVisiblePour(role)) return
        if (suivante != entree) onChangementDEcran()
        // Le menu mène à la liste, même depuis une fiche ouverte ; le tableau de
        // bord peut demander une création ou un statut.
        suivante.contenu?.let { onDemande(demande ?: DemandeDeContenu(it)) }
        if (suivante.repartDuDebut) onReference(suivante)
        choisie = suivante
        menuOuvert = false
    }

    // Le retour du système ferme le menu, puis ramène à l'accueil, puis quitte.
    BackHandler(enabled = menuOuvert || entree != arrivee) {
        if (menuOuvert) menuOuvert = false else ouvrir(arrivee)
    }

    val menu: @Composable (Modifier) -> Unit = { modifier ->
        MenuDAdministration(
            role = role,
            adresse = adresse,
            entree = entree,
            onOuvrir = { ouvrir(it) },
            onFamille = onFamille,
            onSeDeconnecter = onSeDeconnecter,
            modifier = modifier,
        )
    }

    // CE QU'UN LOT SUIVANT AJOUTE : un cas ici, et son entrée dans
    // `EntreeDAdministration.DISPONIBLES`.
    val ecran: @Composable () -> Unit = {
        when (entree) {
            EntreeDAdministration.ACCUEIL -> TableauDeBordEcran(
                role = role,
                tableau = etat.tableau,
                lu = etat.tableauLu,
                enCours = etat.tableauEnCours,
                cleDeSucces = etat.cleDeSucces,
                langue = langue,
                fuseau = fuseau,
                onCharger = onChargerLeTableau,
                onOuvrir = { ouvrir(it) },
                onDemander = { suivante, demande -> ouvrir(suivante, demande) },
            )

            EntreeDAdministration.SECURITE -> {
                val gestes = gestesDuSecondFacteur { ouvrir(arrivee) }
                LaunchedEffect(Unit) { gestes.charger() }
                SecondFacteurEcran(
                    etat = etat.secondFacteur,
                    role = role,
                    cleDeSucces = etat.cleDeSucces,
                    gestes = gestes,
                )
            }

            else -> {
                val contenu = entree.contenu
                when {
                    contenu != null -> contenus(contenu) { ouvrir(it) }
                    entree.repartDuDebut -> references(entree) { ouvrir(it) }
                    else -> CadreDEcran(
                        titre = texte(entree.cle),
                        etiquette = EtiquettesAdmin.entree(entree),
                        intro = texte("admin.nav.notYet"),
                    ) {}
                }
            }
        }
    }

    BoxWithConstraints(modifier = Modifier.fillMaxSize()) {
        when {
            maxWidth >= OverLearnBreakpoint.md -> Row {
                menu(Modifier.width(OverLearnSize.sidebarMeasure))
                Box(modifier = Modifier.weight(1f)) { ecran() }
            }

            menuOuvert -> Column {
                LienSecondaire(
                    libelle = texte("common.back"),
                    onClick = { menuOuvert = false },
                    etiquetteDeTest = EtiquettesAdmin.OUVRIR_LE_MENU,
                )
                menu(Modifier.fillMaxWidth())
            }

            else -> Column {
                LienSecondaire(
                    libelle = texte("admin.menu"),
                    onClick = { menuOuvert = true },
                    etiquetteDeTest = EtiquettesAdmin.OUVRIR_LE_MENU,
                )
                ecran()
            }
        }
    }
}

/** Le menu : qui l'on est, les groupes, et les deux sorties. */
@Composable
private fun MenuDAdministration(
    role: RoleDEquipe,
    adresse: String,
    entree: EntreeDAdministration,
    onOuvrir: (EntreeDAdministration) -> Unit,
    onFamille: () -> Unit,
    onSeDeconnecter: () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier
            .fillMaxHeight()
            .verticalScroll(rememberScrollState())
            .padding(OverLearnSpace.panelPadding)
            .testTag(EtiquettesAdmin.MENU),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackMd),
    ) {
        Identite(role, adresse)
        GroupeDuMenu.pour(role).forEach { groupe ->
            Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
                Text(
                    text = texte(groupe.cle),
                    style = MaterialTheme.typography.bodyMedium,
                    color = LocalPalette.current.textSecondary,
                    modifier = Modifier.semantics { heading() },
                )
                groupe.entrees.forEach { LigneDuMenu(it, choisie = it == entree, onOuvrir) }
            }
        }
        SortiesDeLEquipe(onFamille, onSeDeconnecter)
    }
}

@Composable
private fun Identite(role: RoleDEquipe, adresse: String) {
    val palette = LocalPalette.current
    CarteDAdministration {
        if (adresse.isNotEmpty()) TexteDAppoint(adresse)
        TexteDAppoint(texte("admin.role.label"))
        PastilleDAdministration(
            texte = texte(role.cle),
            couleur = palette.chipFg,
            fond = palette.chipBg,
            modifier = Modifier.testTag(EtiquettesAdmin.ROLE),
        )
        // Ce menu ne s'ouvre qu'en `aal2` : la pastille dit sur quoi repose
        // l'accès, elle n'alerte pas.
        PastilleDAdministration(
            texte = texte("admin.mfa.active.title"),
            couleur = palette.feedbackSuccessFg,
            fond = palette.feedbackSuccessBg,
            modifier = Modifier.testTag(EtiquettesAdmin.FACTEUR_ACTIF),
        )
    }
}

@Composable
private fun LigneDuMenu(
    entree: EntreeDAdministration,
    choisie: Boolean,
    onOuvrir: (EntreeDAdministration) -> Unit,
) {
    val palette = LocalPalette.current
    val encre = if (entree.estDisponible) palette.textPrimary else palette.textMuted
    Row(
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = OverLearnSize.control)
            .clip(RoundedCornerShape(OverLearnShape.radiusControl))
            .background(if (choisie) palette.surfaceSunken else Color.Transparent)
            .then(
                // Pas encore là : du texte, rien à toucher (voir `LienDEntree`).
                if (entree.estDisponible) {
                    Modifier.selectable(
                        selected = choisie,
                        role = Role.Tab,
                        onClick = { onOuvrir(entree) },
                    )
                } else {
                    Modifier.semantics(mergeDescendants = true) {}
                },
            )
            .testTag(EtiquettesAdmin.entree(entree))
            .padding(horizontal = OverLearnSpace.inlineSm),
    ) {
        Icon(
            painter = painterResource(dessinDe(entree)),
            contentDescription = null,
            tint = encre,
            modifier = Modifier.size(OverLearnSize.icon),
        )
        Column {
            Text(texte(entree.cle), style = MaterialTheme.typography.bodyLarge, color = encre)
            if (!entree.estDisponible) PasEncore()
        }
    }
}

/** Les dessins du registre web, convertis par `scripts/icones-android.mjs`. */
@DrawableRes
private fun dessinDe(entree: EntreeDAdministration): Int = when (entree) {
    EntreeDAdministration.ACCUEIL -> R.drawable.ic_admin_layout_dashboard
    EntreeDAdministration.EXERCICES -> R.drawable.ic_nav_list_checks
    EntreeDAdministration.TEXTES -> R.drawable.ic_admin_file_text
    EntreeDAdministration.LECONS -> R.drawable.ic_nav_book_open
    EntreeDAdministration.MEDIAS -> R.drawable.ic_admin_image
    EntreeDAdministration.IMPORT -> R.drawable.ic_admin_upload
    EntreeDAdministration.SITE -> R.drawable.ic_admin_layout_template
    EntreeDAdministration.QUESTIONS -> R.drawable.ic_admin_circle_question_mark
    EntreeDAdministration.MATIERES -> R.drawable.ic_admin_shapes
    EntreeDAdministration.NIVEAUX -> R.drawable.ic_admin_graduation_cap
    EntreeDAdministration.THEMES -> R.drawable.ic_admin_tags
    EntreeDAdministration.LIBELLES -> R.drawable.ic_admin_languages
    EntreeDAdministration.BADGES -> R.drawable.ic_badge_award
    EntreeDAdministration.AVATAR -> R.drawable.ic_admin_face_slightly_smiling
    EntreeDAdministration.FAMILLES -> R.drawable.ic_nav_house
    EntreeDAdministration.JOURNAL -> R.drawable.ic_admin_scroll_text
    EntreeDAdministration.SIMULATION -> R.drawable.ic_admin_flask_conical
    EntreeDAdministration.REGLAGES -> R.drawable.ic_admin_settings
    EntreeDAdministration.FORMULES -> R.drawable.ic_admin_credit_card
    EntreeDAdministration.TEXTES_LEGAUX -> R.drawable.ic_admin_scale
    EntreeDAdministration.EQUIPE -> R.drawable.ic_admin_users
    EntreeDAdministration.SECURITE -> R.drawable.ic_admin_shield_check
}
