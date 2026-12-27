package fr.overlearn.app.ui.admin

import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.input.KeyboardType
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.admin.ChampsDInvitation
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.MembreDEquipe
import fr.overlearn.core.admin.RedactionDInvitation
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.vides.VideNomme

internal class GestesDesMembres(
    val assurer: () -> Unit,
    val actualiser: () -> Unit,
    val saisir: (FormulaireDEquipe) -> Unit,
    val inviter: () -> Unit,
    val retirer: (MembreDEquipe) -> Unit,
) {
    constructor(modele: MembresViewModel, partir: () -> Unit) : this(
        assurer = modele::assurer,
        actualiser = modele::actualiser,
        saisir = modele::saisir,
        inviter = modele::inviter,
        retirer = { modele.retirer(it, partir) },
    )
}

/** L'ÉQUIPE — port de `app/admin/equipe/page.tsx`. */
@Composable
internal fun MembresEcran(
    etat: EtatDesMembres,
    langue: String,
    fuseau: String?,
    avecSite: Boolean,
    gestes: GestesDesMembres,
) {
    LaunchedEffect(Unit) { gestes.assurer() }
    val membres = etat.membres
    CadreDEcran(
        titre = texte("admin.team.title"),
        etiquette = EtiquettesAdmin.EQUIPE,
        intro = texte("admin.team.intro"),
        action = {
            MessagesDeContenu(
                etat.suivi.cleDeSucces, etat.formulaire.cleDuMessage ?: etat.suivi.cleDErreur,
            )
        },
    ) {
        TexteDAppoint(texte("admin.team.roles.explained"))
        when {
            membres == null -> if (etat.suivi.enCours) TexteDAppoint(texte("common.loading"))
            membres.isEmpty() -> EtatVide(VideNomme.ADMIN_EQUIPE, EtiquettesAdmin.VIDE)
            else -> {
                if (RedactionDInvitation.dernierAdministrateur(membres)) {
                    Avis(
                        texte("admin.team.lastAdmin"),
                        Modifier.testTag(EtiquettesAdmin.DERNIER_ADMIN),
                    )
                }
                membres.forEach {
                    CarteDeMembre(it, langue, fuseau, !etat.suivi.enCours, gestes.retirer)
                }
                TexteDAppoint(texte("admin.table.rows", mapOf("count" to membres.size)))
            }
        }
        Invitation(etat, avecSite, gestes)
        Actualiser(etat.suivi.enCours, gestes.actualiser)
    }
}

@Composable
private fun CarteDeMembre(
    membre: MembreDEquipe,
    langue: String,
    fuseau: String?,
    libre: Boolean,
    onRetirer: (MembreDEquipe) -> Unit,
) {
    val palette = LocalPalette.current
    CarteDAdministration(Modifier.testTag(EtiquettesAdmin.ligne(membre.id))) {
        TitreDeCarte(membre.nom)
        PastilleDAdministration(texte(membre.cleDuRole), palette.chipFg, palette.chipBg)
        membre.depuis?.let {
            val date = Dates.jourLong(it, OverlearnLocale.resolve(langue), fuseau)
            TexteDAppoint(texte("admin.team.since", mapOf("date" to date)))
        }
        GesteAConfirmer(
            geste = texte("admin.team.revoke"),
            sujet = membre.nom,
            message = null,
            onConfirmer = { onRetirer(membre) },
            etiquetteDeTest = EtiquettesAdmin.supprimer(membre.id),
            actif = libre,
        )
    }
}

@Composable
private fun Invitation(etat: EtatDesMembres, avecSite: Boolean, gestes: GestesDesMembres) {
    CarteDAdministration {
        TitreDeSection(texte("admin.team.invite"))
        if (!avecSite) {
            AdresseDuSiteAbsente()
            return@CarteDAdministration
        }
        TexteDAppoint(texte("admin.team.invite.explained"))
        ChampDeTexteLong(
            champ = ChampsDInvitation.ADRESSE,
            libelle = texte("admin.team.email"),
            formulaire = etat.formulaire,
            onChange = gestes.saisir,
            aide = texte("admin.team.email.hint"),
            clavier = KeyboardType.Email,
        )
        ChampDeListe(
            champ = ChampsDInvitation.ROLE,
            libelle = texte("admin.team.role"),
            options = RedactionDInvitation.ROLES.map { it.code to texte(it.cle) },
            formulaire = etat.formulaire,
            onChange = gestes.saisir,
        )
        // Liste non lue : après une réponse perdue, l'invitation a pu partir.
        BoutonPrincipal(
            modifier = AvantLeBouton,
            libelle = texte(if (etat.suivi.enEcriture) "common.loading" else "admin.team.invite"),
            onClick = gestes.inviter,
            actif = !etat.suivi.enCours && etat.membres != null,
            etiquetteDeTest = EtiquettesAdmin.INVITER,
        )
    }
}
