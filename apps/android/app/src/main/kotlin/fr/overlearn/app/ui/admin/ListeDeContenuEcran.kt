package fr.overlearn.app.ui.admin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FicheDeContenu
import fr.overlearn.core.admin.FiltresDeContenu
import fr.overlearn.core.admin.ReferenceDeContenu
import fr.overlearn.core.admin.ReferencesDeContenu
import fr.overlearn.core.admin.RequetesDeContenu
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LES LISTES D'EXERCICES, DE TEXTES ET DE LEÇONS — port de `app/admin/exercices`,
 * `textes` et `lecons`.
 *
 * Mêmes filtres, mêmes colonnes, même ordre, même plafond. Une ligne de tableau
 * devient une carte ; un filtre s'applique au choix, sans bouton « Afficher ».
 */
@Composable
internal fun ListeDeContenuEcran(
    entite: EntiteDeContenu,
    etat: EtatDesContenus,
    role: RoleDEquipe,
    langue: String,
    fuseau: String?,
    gestes: GestesDeContenu,
    onEntree: (EntreeDAdministration) -> Unit,
) {
    val mots = MotsDeContenu.pour(entite)
    val lignes = etat.lignes
    CadreDeListe(
        titre = texte(mots.liste),
        etiquette = EtiquettesAdmin.CONTENUS,
        messages = { MessagesDeContenu(etat.cleDeSucces, etat.cleDErreur) },
    ) {
        item(key = "nouveau") {
            BoutonPrincipal(
                libelle = texte(mots.nouveau),
                onClick = gestes.nouveau,
                etiquetteDeTest = EtiquettesAdmin.NOUVEAU,
            )
        }
        item(key = "filtres") {
            Filtres(etat.filtres, etat.references, langue, gestes.filtrer)
        }
        when {
            lignes == null -> item(key = "attente") {
                if (etat.enLecture) TexteDAppoint(texte("common.loading"))
            }

            lignes.isEmpty() -> item(key = "vide") { EtatVide(mots.vide, EtiquettesAdmin.VIDE) }

            else -> items(lignes, key = { it.id }) { fiche ->
                CarteDeContenu(entite, fiche, etat, role, langue, fuseau, gestes)
            }
        }
        item(key = "pied") {
            Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
                if (lignes != null) {
                    PiedDeListe(lignes.size, RequetesDeContenu.liste(entite, etat.filtres))
                }
                Actualiser(etat.enCours, gestes.actualiser)
                LienDEntree(
                    libelle = texte(mots.export),
                    entree = EntreeDAdministration.IMPORT,
                    etiquetteDeTest = EtiquettesAdmin.EXPORT,
                    onOuvrir = onEntree,
                )
            }
        }
    }
}

/** Les mots et le vide propres à chaque contenu. */
internal class MotsDeContenu private constructor(
    val liste: String,
    val nouveau: String,
    val creation: String,
    val modification: String,
    val export: String,
    val vide: VideNomme,
) {
    companion object {
        fun pour(entite: EntiteDeContenu): MotsDeContenu = when (entite) {
            EntiteDeContenu.EXERCICE -> MotsDeContenu(
                liste = "admin.exercises.title",
                nouveau = "admin.exercises.new",
                creation = "admin.exercise.new.title",
                modification = "admin.exercise.edit.title",
                export = "admin.export.exercise",
                vide = VideNomme.ADMIN_EXERCICES,
            )

            EntiteDeContenu.TEXTE -> MotsDeContenu(
                liste = "admin.texts.title",
                nouveau = "admin.texts.new",
                creation = "admin.text.new.title",
                modification = "admin.text.edit.title",
                export = "admin.export.text",
                vide = VideNomme.ADMIN_TEXTES,
            )

            else -> MotsDeContenu(
                liste = "admin.lessons.title",
                nouveau = "admin.lessons.new",
                creation = "admin.lesson.new.title",
                modification = "admin.lesson.edit.title",
                export = "admin.export.lesson",
                vide = VideNomme.ADMIN_LECONS,
            )
        }
    }
}

/** Le résultat du dernier geste. Annoncé par TalkBack sans déplacer la lecture. */
@Composable
internal fun MessagesDeContenu(cleDeSucces: String?, cleDErreur: String?) {
    Column(modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite }) {
        cleDeSucces?.let {
            Encart(texte(it), erreur = false, etiquetteDeTest = EtiquettesAdmin.SUCCES)
        }
        cleDErreur?.let { Encart(texte(it), etiquetteDeTest = EtiquettesAdmin.ERREUR) }
    }
}

/** Relire l'écran : un collègue a pu passer, ou la lecture a échoué. */
@Composable
internal fun Actualiser(enCours: Boolean, onActualiser: () -> Unit) {
    LienSecondaire(
        libelle = texte(if (enCours) "common.loading" else "site.sample.again"),
        onClick = onActualiser,
        etiquetteDeTest = EtiquettesAdmin.ACTUALISER,
        actif = !enCours,
    )
}

@Composable
private fun Filtres(
    filtres: FiltresDeContenu,
    references: ReferencesDeContenu,
    langue: String,
    onChange: (FiltresDeContenu) -> Unit,
) {
    val tous = "" to texte("admin.filter.any")
    Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
        TitreDeSection(texte("admin.filter.legend"))
        ListeDeroulante(
            libelle = texte("admin.filter.status"),
            choisi = filtres.statut?.code.orEmpty(),
            options = listOf(tous) + StatutDeContenu.entries.map { it.code to texte(it.cle) },
            onChoisir = { code ->
                val statut = StatutDeContenu.entries.firstOrNull { it.code == code }
                onChange(filtres.copy(statut = statut))
            },
            etiquetteDeTest = EtiquettesAdmin.FILTRE_STATUT,
        )
        ListeDeroulante(
            libelle = texte("admin.subject"),
            choisi = filtres.matiere.orEmpty(),
            options = listOf(tous) + options(references.matieres, langue),
            onChoisir = { onChange(filtres.copy(matiere = it.ifEmpty { null })) },
            etiquetteDeTest = EtiquettesAdmin.FILTRE_MATIERE,
        )
        ListeDeroulante(
            libelle = texte("admin.level"),
            choisi = filtres.niveau.orEmpty(),
            options = listOf(tous) + options(references.niveaux, langue),
            onChoisir = { onChange(filtres.copy(niveau = it.ifEmpty { null })) },
            etiquetteDeTest = EtiquettesAdmin.FILTRE_NIVEAU,
        )
    }
}

/** Les valeurs d'une liste, un niveau fermé le disant. */
@Composable
internal fun options(
    references: List<ReferenceDeContenu>,
    langue: String,
): List<Pair<String, String>> = references.map { it.valeur to nom(it, langue) }

@Composable
private fun nom(reference: ReferenceDeContenu, langue: String): String {
    val libelle = reference.libelle(langue)
    return if (reference.estOuvert) {
        libelle
    } else {
        texte("admin.level.closedOption", mapOf("label" to libelle))
    }
}

/** Le libellé d'un code, ou le code lui-même quand sa référence est fermée. */
@Composable
private fun nomDe(code: String, references: List<ReferenceDeContenu>, langue: String): String =
    references.firstOrNull { it.valeur == code }?.let { nom(it, langue) } ?: code

@Composable
private fun CarteDeContenu(
    entite: EntiteDeContenu,
    fiche: FicheDeContenu,
    etat: EtatDesContenus,
    role: RoleDEquipe,
    langue: String,
    fuseau: String?,
    gestes: GestesDeContenu,
) {
    val titre = fiche.titre(langue)
    CarteDAdministration(Modifier.testTag(EtiquettesAdmin.ligne(fiche.id))) {
        Text(
            text = titre,
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.semantics { heading() },
        )
        when (entite) {
            EntiteDeContenu.EXERCICE ->
                Colonne(texte("admin.table.type"), texte("admin.type.${fiche.type}"))
            EntiteDeContenu.TEXTE -> Colonne(
                texte("admin.text.theme"),
                nomDe(fiche.theme.orEmpty(), etat.references.themes, langue),
            )
            else -> Unit
        }
        if (entite != EntiteDeContenu.TEXTE) {
            Colonne(
                texte("admin.subject"), nomDe(fiche.matiere, etat.references.matieres, langue),
            )
        }
        Colonne(texte("admin.level"), nomDe(fiche.niveau, etat.references.niveaux, langue))
        if (entite == EntiteDeContenu.LECON) {
            Colonne(texte("admin.table.sections"), nombre(fiche.sections))
        }
        Colonne(
            texte("admin.table.updated"),
            Dates.jourLong(fiche.modifieLe, OverlearnLocale.resolve(langue), fuseau),
        )
        fiche.statut?.let { EtiquetteDeStatut(it) }

        LienNomme(
            geste = texte("admin.action.edit"),
            sujet = titre,
            onClick = { gestes.ouvrir(fiche.id) },
            etiquetteDeTest = EtiquettesAdmin.modifier(fiche.id),
        )
        LienNomme(
            geste = texte("admin.action.history"),
            sujet = titre,
            onClick = { gestes.ouvrirLHistorique(fiche.id) },
            etiquetteDeTest = EtiquettesAdmin.historique(fiche.id),
        )
        // Sans motif, comme sur le site : le demander pour deux cents lignes
        // ferait deux cents appels. Un refus de publier s'affiche sous la liste.
        fiche.statut?.let { statut ->
            BoutonsDeStatut(
                statut = statut,
                role = role,
                reglages = etat.reglages,
                motif = null,
                enCours = etat.enCours,
                onChanger = { gestes.changerLeStatut(fiche.id, it) },
            )
        }
    }
}
