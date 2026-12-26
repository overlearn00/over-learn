package fr.overlearn.app.ui.admin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.lazy.items
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.semantics.collapse
import androidx.compose.ui.semantics.expand
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.admin.BandeauDuSite
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.GroupeDuSite
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.designtokens.OverLearnSpace

/**
 * TOUT CE QUE LIT UN VISITEUR, PAR PAGE — port de `app/admin/site`.
 *
 * Aucun bouton corail : l'écran mène ailleurs, il ne fait rien avancer lui-même.
 */
@Composable
internal fun SiteEcran(
    etat: EtatDuSite,
    role: RoleDEquipe,
    langue: String,
    /** Vide quand cette construction ne connaît pas le site. */
    urlDuSite: String,
    gestes: GestesDuSite,
    onEntree: (EntreeDAdministration) -> Unit,
) {
    LaunchedEffect(Unit) { gestes.assurer(EntreeDAdministration.SITE) }
    if (etat.entree != EntreeDAdministration.SITE) return

    val textes = etat.textes
    val groupes = textes?.let { tous -> GroupeDuSite.entries.map { it to it.textes(tous) } }
    CadreDeListe(
        titre = texte("admin.site.title"),
        etiquette = EtiquettesAdmin.SITE,
        messages = { MessagesDeContenu(etat.suivi.cleDeSucces, etat.suivi.cleDErreur) },
    ) {
        item(key = "intro") {
            Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
                TexteDAppoint(texte("admin.site.intro"))
                if (urlDuSite.isNotBlank()) VoirLeSite(urlDuSite)
            }
        }
        item(key = "langue") { ChoixDeLangueDEdition(etat.langue, false, gestes.changerDeLangue) }
        if (groupes == null) {
            item(key = "attente") {
                if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
            }
        } else {
            item(key = "bandeau") { Bandeau(etat, role, langue, gestes) }
            item(key = "questions") { Questions(etat.questionsPubliees, onEntree) }
            item(key = "tarifs") { Tarifs(role, onEntree) }
            groupes.forEach { (groupe, libelles) ->
                val deplie = groupe == etat.groupe
                item(key = "groupe-${groupe.code}") {
                    EnTeteDeGroupe(groupe, libelles.size, deplie) { gestes.deplier(groupe) }
                }
                if (deplie) {
                    items(libelles, key = { "texte-${it.key}" }) { libelle ->
                        CarteDeLibelle(libelle) {
                            // L'entrée d'abord : elle remet son écran à zéro.
                            onEntree(EntreeDAdministration.LIBELLES)
                            gestes.ouvrir(libelle.key, true)
                        }
                    }
                }
            }
        }
        item(key = "pied") { Actualiser(etat.suivi.enCours, gestes.actualiser) }
    }
}

@Composable
private fun VoirLeSite(url: String) {
    val navigateur = LocalUriHandler.current
    LienSecondaire(
        libelle = texte("admin.site.view"),
        onClick = {
            try {
                navigateur.openUri(url)
            } catch (_: IllegalArgumentException) {
                // Aucun navigateur sur cet appareil : rien à ouvrir.
            }
        },
        etiquetteDeTest = EtiquettesAdmin.VOIR_LE_SITE,
    )
}

/** L'image du bandeau : un choix pour un administrateur, une lecture pour un éditeur. */
@Composable
private fun Bandeau(etat: EtatDuSite, role: RoleDEquipe, langue: String, gestes: GestesDuSite) {
    val aucune = texte("admin.site.hero.none")
    val chemins = etat.images.associate { it.id to it.path }
    CarteDAdministration {
        TitreDeSection(texte("admin.site.hero.title"))
        TexteDAppoint(texte("admin.site.hero.intro"))
        TexteDAppoint(texte("admin.site.hero.needsPublished"))
        if (BandeauDuSite.peutChoisir(role)) {
            // L'image en place reste nommée, même dépubliée depuis.
            val proposees = etat.images.filter { it.estPubliee || it.id == etat.bandeau }
            ListeDeroulante(
                libelle = texte("admin.site.hero.title"),
                choisi = etat.choixDuBandeau ?: etat.bandeau,
                options = listOf("" to aucune) + proposees.map { it.id to it.nom(langue) },
                onChoisir = gestes.choisirLeBandeau,
                etiquetteDeTest = EtiquettesAdmin.BANDEAU,
                vignette = vignettesDesChoix(chemins),
            )
            LienSecondaire(
                libelle = texte("common.save"),
                onClick = gestes.enregistrerLeBandeau,
                etiquetteDeTest = EtiquettesAdmin.ENREGISTRER_LE_BANDEAU,
                actif = !etat.suivi.enCours && etat.choixDuBandeau != null,
            )
        } else {
            val image = etat.images.firstOrNull { it.id == etat.bandeau }
            Colonne(
                texte("admin.site.hero.title"),
                image?.nom(langue) ?: etat.bandeau.ifEmpty { aucune },
            )
            image?.let { Vignette(it.path, chemins.values.toList(), description = null) }
        }
    }
}

@Composable
private fun Questions(publiees: Int, onEntree: (EntreeDAdministration) -> Unit) {
    CarteDAdministration {
        TitreDeSection(texte("admin.site.faq.title"))
        TexteDAppoint(texte("admin.site.faq.count", mapOf("count" to publiees)))
        LienDEntree(
            libelle = texte("admin.site.open"),
            entree = EntreeDAdministration.QUESTIONS,
            etiquetteDeTest = EtiquettesAdmin.lien(EntreeDAdministration.QUESTIONS),
            onOuvrir = onEntree,
        )
    }
}

@Composable
private fun Tarifs(role: RoleDEquipe, onEntree: (EntreeDAdministration) -> Unit) {
    CarteDAdministration {
        TitreDeSection(texte("admin.site.plans.title"))
        TexteDAppoint(texte("admin.site.plans.intro"))
        if (EntreeDAdministration.FORMULES.estVisiblePour(role)) {
            LienDEntree(
                libelle = texte("admin.site.open"),
                entree = EntreeDAdministration.FORMULES,
                etiquetteDeTest = EtiquettesAdmin.lien(EntreeDAdministration.FORMULES),
                onOuvrir = onEntree,
            )
        }
    }
}

/** Le nom d'une page et son nombre de textes. TalkBack dit si elle est dépliée. */
@Composable
private fun EnTeteDeGroupe(
    groupe: GroupeDuSite,
    nombre: Int,
    deplie: Boolean,
    onBasculer: () -> Unit,
) {
    val compte = texte("admin.site.strings", mapOf("count" to nombre))
    LienSecondaire(
        libelle = "${texte(groupe.cle)} · $compte",
        onClick = onBasculer,
        etiquetteDeTest = EtiquettesAdmin.groupe(groupe.code),
        modifier = Modifier.semantics {
            val basculer = {
                onBasculer()
                true
            }
            if (deplie) collapse(action = basculer) else expand(action = basculer)
        },
    )
}
