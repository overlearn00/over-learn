package fr.overlearn.app.ui.admin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.admin.ActionDuJournal
import fr.overlearn.core.admin.Couverture
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.LigneDeCouverture
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.admin.TableauDeBord
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.Numbers
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.parent.traduire
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LE TABLEAU DE BORD — port de `app/admin/page.tsx`. Le jumeau iOS est
 * `DashboardView`.
 *
 * Les mêmes nombres, par les mêmes appels. Deux choses changent de FORME sur un
 * téléphone : la grille de couverture devient une carte par matière, et le
 * journal une liste. Un tableau de douze colonnes ne s'y lit pas.
 */
@Composable
internal fun TableauDeBordEcran(
    role: RoleDEquipe,
    tableau: TableauDeBord,
    lu: Boolean,
    enCours: Boolean,
    cleDeSucces: String?,
    langue: String,
    fuseau: String?,
    onCharger: () -> Unit,
    onOuvrir: (EntreeDAdministration) -> Unit,
    /** Ouvrir une entrée sur une création, ou sur sa liste filtrée. */
    onDemander: (EntreeDAdministration, DemandeDeContenu) -> Unit,
) {
    // Relu à chaque arrivée : un collègue a pu publier entre-temps.
    LaunchedEffect(Unit) { onCharger() }

    CadreDEcran(
        titre = texte("admin.title"),
        intro = texte("admin.intro"),
        etiquette = EtiquettesAdmin.TABLEAU,
    ) {
        if (cleDeSucces != null) {
            Encart(texte(cleDeSucces), erreur = false, etiquetteDeTest = EtiquettesAdmin.SUCCES)
        }
        if (!lu) {
            TexteDAppoint(texte("common.loading"))
        } else {
            Tuiles(tableau)
            CouvertureDuContenu(tableau.couverture, langue)
            ComptesDuContenu(tableau, onOuvrir, onDemander)
            Raccourcis(onOuvrir, onDemander)
            if (role == RoleDEquipe.ADMIN) DernieresActions(tableau, langue, fuseau, onOuvrir)

            // Le site se recharge ; un écran natif offre le geste. Il sert surtout
            // quand une partie est « non disponible ».
            LienSecondaire(
                libelle = texte(if (enCours) "common.loading" else "site.sample.again"),
                onClick = onCharger,
                etiquetteDeTest = EtiquettesAdmin.ACTUALISER,
                actif = !enCours,
            )
        }
    }
}

// -------------------------------------------------------------------- tuiles

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Tuiles(tableau: TableauDeBord) {
    val totaux = tableau.totaux
    // Deux par rangée, et une seule quand le texte grossit, au lieu de le couper.
    FlowRow(
        maxItemsInEachRow = 2,
        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineMd),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
    ) {
        val largeur = Modifier.weight(1f).widthIn(min = OverLearnSize.avatarLarge)
        Tuile("admin.home.kpi.published", totaux[StatutDeContenu.PUBLIE], "publie", largeur)
        Tuile("admin.home.kpi.review", totaux[StatutDeContenu.RELECTURE], "relecture", largeur)
        Tuile("admin.home.kpi.draft", totaux[StatutDeContenu.BROUILLON], "brouillons", largeur)
        Tuile("admin.home.kpi.gaps", tableau.couverture?.trous, "casesVides", largeur)
    }
}

@Composable
private fun Tuile(cle: String, valeur: Int?, nom: String, modifier: Modifier) {
    CarteDAdministration(
        modifier
            .semantics(mergeDescendants = true) {}
            .testTag(EtiquettesAdmin.tuile(nom)),
    ) {
        TexteDAppoint(texte(cle))
        if (valeur == null) {
            TexteDAppoint(texte("admin.home.kpi.unavailable"))
        } else {
            Text(nombre(valeur), style = MaterialTheme.typography.displayMedium)
        }
    }
}

/** Un nombre seul, écrit dans la langue de l'écran. */
@Composable
internal fun nombre(valeur: Int): String =
    Numbers.format(valeur.toLong(), LocalTextes.current.locale)

// ---------------------------------------------------------------- couverture

@Composable
private fun CouvertureDuContenu(couverture: Couverture?, langue: String) {
    TitreDeSection(texte("admin.home.coverage.title"))
    TexteDAppoint(texte("admin.home.coverage.intro"))
    when {
        couverture == null -> TexteDAppoint(texte("admin.home.kpi.unavailable"))
        couverture.estVide -> TexteDAppoint(texte("admin.home.coverage.none"))
        else -> {
            Text(
                texte("admin.home.coverage.gaps", mapOf("count" to couverture.trous)),
                style = MaterialTheme.typography.bodyLarge,
            )
            couverture.matieres.forEach { matiere ->
                CarteDAdministration {
                    Text(
                        text = traduire(matiere.nom, langue, matiere.code),
                        style = MaterialTheme.typography.titleMedium,
                        modifier = Modifier.semantics { heading() },
                    )
                    couverture.niveaux.forEach { niveau ->
                        couverture.case(matiere.code, niveau.code)?.let { case ->
                            CaseDeCouverture(traduire(niveau.nom, langue, niveau.code), case)
                        }
                    }
                }
            }
        }
    }
}

/** Ce qui est publié, puis ce qui attend. Sert aussi à la liste des niveaux. */
@Composable
internal fun couvertureEnMots(exercices: Int, ressources: Int, enAttente: Int): String {
    val parties = buildList {
        if (exercices + ressources == 0) {
            add(texte("admin.home.coverage.none"))
        } else {
            add(texte("admin.home.coverage.exercises", mapOf("count" to exercices)))
            add(texte("admin.home.coverage.resources", mapOf("count" to ressources)))
        }
        if (enAttente > 0) {
            add(texte("admin.home.coverage.waiting", mapOf("count" to enAttente)))
        }
    }
    return parties.joinToString(", ")
}

@Composable
private fun CaseDeCouverture(niveau: String, case: LigneDeCouverture) {
    val palette = LocalPalette.current
    Column(modifier = Modifier.semantics(mergeDescendants = true) {}) {
        Text(niveau, style = MaterialTheme.typography.bodyLarge)
        Text(
            text = couvertureEnMots(
                case.exercicesPublies, case.ressourcesPubliees, case.enAttente,
            ),
            style = MaterialTheme.typography.bodyMedium,
            color = if (case.estUnTrou) palette.feedbackErrorFg else palette.textSecondary,
        )
    }
}

// --------------------------------------------------------- nombre par statut

@Composable
private fun ComptesDuContenu(
    tableau: TableauDeBord,
    onOuvrir: (EntreeDAdministration) -> Unit,
    onDemander: (EntreeDAdministration, DemandeDeContenu) -> Unit,
) {
    listOf(
        Triple("admin.counts.exercises", EntiteDeContenu.EXERCICE, EntreeDAdministration.EXERCICES),
        Triple("admin.counts.texts", EntiteDeContenu.TEXTE, EntreeDAdministration.TEXTES),
        Triple("admin.lessons.title", EntiteDeContenu.LECON, EntreeDAdministration.LECONS),
    ).forEach { (titre, entite, entree) ->
        CarteDAdministration {
            TitreDeSection(texte(titre))
            StatutDeContenu.entries.forEach { statut ->
                val libelle = texte(statut.cle)
                val compte = tableau.comptes[entite]?.get(statut)
                // Chaque nombre ouvre les contenus qu'il compte, comme sur le site.
                LienSecondaire(
                    libelle = if (compte == null) {
                        texte("admin.counts.unavailable", mapOf("label" to libelle))
                    } else {
                        texte("admin.counts.value", mapOf("label" to libelle, "count" to compte))
                    },
                    onClick = { onDemander(entree, DemandeDeContenu(entite, statut = statut)) },
                    etiquetteDeTest = EtiquettesAdmin.compte(entite, statut),
                )
            }
            LienDEntree(texte(entree.cle), entree, EtiquettesAdmin.lien(entree), onOuvrir)
        }
    }
}

// ----------------------------------------------------------- actions rapides

@Composable
private fun Raccourcis(
    onOuvrir: (EntreeDAdministration) -> Unit,
    onDemander: (EntreeDAdministration, DemandeDeContenu) -> Unit,
) {
    TitreDeSection(texte("admin.home.quick.title"))
    listOf(
        "admin.exercises.new" to EntreeDAdministration.EXERCICES,
        "admin.texts.new" to EntreeDAdministration.TEXTES,
        "admin.lessons.new" to EntreeDAdministration.LECONS,
        "admin.nav.import" to EntreeDAdministration.IMPORT,
        "admin.nav.site" to EntreeDAdministration.SITE,
    ).forEach { (cle, entree) ->
        LienDEntree(
            libelle = texte(cle),
            entree = entree,
            etiquetteDeTest = EtiquettesAdmin.raccourci(entree),
            // « Nouvel exercice » ouvre la création, pas la liste.
            onOuvrir = { choisie ->
                val contenu = choisie.contenu
                if (contenu == null) {
                    onOuvrir(choisie)
                } else {
                    onDemander(choisie, DemandeDeContenu(contenu, creation = true))
                }
            },
            principal = entree == EntreeDAdministration.EXERCICES,
        )
    }
}

// ---------------------------------------------------------- dernières actions

@Composable
private fun DernieresActions(
    tableau: TableauDeBord,
    langue: String,
    fuseau: String?,
    onOuvrir: (EntreeDAdministration) -> Unit,
) {
    TitreDeSection(texte("admin.home.activity.title"))
    val journal = tableau.journal
    when {
        journal == null -> TexteDAppoint(texte("admin.home.kpi.unavailable"))
        journal.isEmpty() -> EtatVide(VideNomme.ADMIN_ACTIVITE, EtiquettesAdmin.JOURNAL_VIDE)
        else -> {
            TexteDAppoint(texte("admin.table.rows", mapOf("count" to journal.size)))
            journal.forEach { CarteDAction(it, tableau.auteurDe(it), langue, fuseau) }
        }
    }
    LienDEntree(
        libelle = texte("admin.home.activity.more"),
        entree = EntreeDAdministration.JOURNAL,
        etiquetteDeTest = EtiquettesAdmin.lien(EntreeDAdministration.JOURNAL),
        onOuvrir = onOuvrir,
    )
}

@Composable
private fun CarteDAction(
    action: ActionDuJournal,
    auteur: String?,
    langue: String,
    fuseau: String?,
) {
    CarteDAdministration(
        Modifier
            .semantics(mergeDescendants = true) {}
            .testTag(EtiquettesAdmin.action(action.id)),
    ) {
        Text(nomDeLAction(action), style = MaterialTheme.typography.bodyLarge)
        action.sujet?.let { TexteDAppoint(it) }
        TexteDAppoint(auteur ?: texte("admin.journal.system"))
        action.quand?.let {
            TexteDAppoint(Dates.jourEtHeure(it, OverlearnLocale.resolve(langue), fuseau))
        }
    }
}
