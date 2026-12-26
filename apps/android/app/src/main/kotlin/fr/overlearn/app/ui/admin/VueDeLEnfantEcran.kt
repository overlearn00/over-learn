package fr.overlearn.app.ui.admin

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.enfant.AvatarDessine
import fr.overlearn.core.admin.VueDeLEnfant
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.Numbers
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.vides.VideNomme

/**
 * CE QUE VOIT UN ENFANT DE TEST — port de `simulation/enfant/[id]`. Lecture seule : la
 * page est un instantané rendu par la base, et aucune action d'enfant n'y est possible.
 */
@Composable
internal fun VueDeLEnfantEcran(
    etat: EtatDesSimulations,
    langue: String,
    fuseau: String?,
    gestes: GestesDeSimulation,
) {
    val vue = etat.vue
    CadreDEcran(
        titre = vue?.let { texte("admin.simulation.child.title", mapOf("name" to it.prenom)) }
            ?: texte("admin.simulation.title"),
        etiquette = EtiquettesAdmin.FICHE,
        action = {
            MessagesDeContenu(etat.suivi.cleDeSucces, etat.suivi.cleDErreur)
            if (etat.suivi.cleDErreur != null) Actualiser(etat.suivi.enCours, gestes.actualiser)
        },
    ) {
        LienSecondaire(texte("common.back"), gestes.retour, EtiquettesAdmin.RETOUR)
        if (vue == null) {
            if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
        } else {
            Avis(texte("admin.simulation.child.readOnly"))
            Compteurs(vue, langue, fuseau)
            CarteDAdministration(Modifier.testTag(EtiquettesAdmin.AVATAR)) {
                TitreDeCarte(texte("admin.simulation.child.avatar"))
                // Le dessin de l'enfant, pas une copie : c'est ce qu'on vient vérifier.
                AvatarDessine(choix = vue.avatar ?: ChoixDAvatar(), formes = etat.formes)
            }
            Badges(vue, langue, fuseau)
        }
    }
}

@Composable
private fun Compteurs(vue: VueDeLEnfant, langue: String, fuseau: String?) {
    val locale = OverlearnLocale.resolve(langue)
    CarteDAdministration {
        Colonne(
            texte("admin.simulation.simulatedNow"),
            Dates.jourEtHeure(vue.dateSimulee, locale, fuseau),
        )
        Colonne(
            texte("admin.simulation.child.answered"),
            Numbers.format(vue.repondues.toLong(), locale),
        )
        Colonne(
            texte("admin.simulation.child.correct"), Numbers.format(vue.justes.toLong(), locale),
        )
        Colonne(texte("admin.simulation.child.days"), Numbers.format(vue.jours.toLong(), locale))
    }
}

@Composable
private fun Badges(vue: VueDeLEnfant, langue: String, fuseau: String?) {
    CarteDAdministration {
        TitreDeCarte(texte("admin.simulation.child.badges"))
        val badges = vue.badges.orEmpty()
        if (badges.isEmpty()) {
            EtatVide(VideNomme.ADMIN_BADGES_DE_L_ENFANT, EtiquettesAdmin.VIDE)
        }
        badges.forEach {
            Colonne(
                it.code, Dates.jourEtHeure(it.gagneLe, OverlearnLocale.resolve(langue), fuseau),
            )
        }
    }
}
