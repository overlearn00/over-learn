package fr.overlearn.app.ui.admin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.admin.ContenuDuNiveau
import fr.overlearn.core.admin.FicheDeReferentiel
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.Referentiel
import fr.overlearn.core.admin.RegleDeBadge
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.parent.traduire
import fr.overlearn.designtokens.OverLearnSpace
import kotlinx.serialization.json.JsonObject

/**
 * LES SIX LISTES DE RÉFÉRENCE — port de `app/admin/matieres`, `niveaux`, `themes`,
 * `badges`, `avatar` et `faq`. Une ligne de tableau devient une carte.
 */
@Composable
internal fun ListeDeReferentielEcran(
    referentiel: Referentiel,
    etat: EtatDesReferentiels,
    role: RoleDEquipe,
    langue: String,
    gestes: GestesDeReferentiel,
) {
    val mots = MotsDeReferentiel.pour(referentiel)
    val fiches = etat.fiches
    CadreDeListe(
        titre = texte(mots.titre),
        etiquette = EtiquettesAdmin.REFERENTIEL,
        messages = { MessagesDeContenu(etat.suivi.cleDeSucces, etat.suivi.cleDErreur) },
    ) {
        item(key = "intro") { TexteDAppoint(texte(mots.intro)) }
        mots.nouveau?.let { cle ->
            item(key = "nouveau") {
                BoutonPrincipal(
                    libelle = texte(cle),
                    onClick = gestes.nouveau,
                    etiquetteDeTest = EtiquettesAdmin.NOUVEAU,
                )
            }
        }
        when {
            fiches == null -> item(key = "attente") {
                if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
            }

            fiches.isEmpty() -> mots.vide?.let { vide ->
                item(key = "vide") { EtatVide(vide, EtiquettesAdmin.VIDE) }
            }

            else -> items(fiches, key = { "ligne-${it.cle}" }) { fiche ->
                CarteDeReferentiel(referentiel, fiche, etat, role, langue, gestes)
            }
        }
        item(key = "pied") {
            Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
                if (fiches != null) PiedDeListe(fiches.size, referentiel.liste)
                Actualiser(etat.suivi.enCours, gestes.actualiser)
            }
        }
    }
}

@Composable
private fun CarteDeReferentiel(
    referentiel: Referentiel,
    fiche: FicheDeReferentiel,
    etat: EtatDesReferentiels,
    role: RoleDEquipe,
    langue: String,
    gestes: GestesDeReferentiel,
) {
    val titre = fiche.titre(langue)
    CarteDAdministration(Modifier.testTag(EtiquettesAdmin.ligne(fiche.cle))) {
        Text(
            text = titre,
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.semantics { heading() },
        )
        if (referentiel == Referentiel.QUESTION) {
            TexteDAppoint(traduire(fiche.answer, langue, ""))
        } else {
            TexteDAppoint(fiche.cle)
        }
        Colonnes(referentiel, fiche, etat, langue)
        Etats(referentiel, fiche, etat)

        if (referentiel.seModifie) {
            LienNomme(
                geste = texte("admin.action.edit"),
                sujet = titre,
                onClick = { gestes.ouvrir(fiche.cle) },
                etiquetteDeTest = EtiquettesAdmin.modifier(fiche.cle),
            )
        }
        if (referentiel == Referentiel.QUESTION) {
            // Les deux restent offerts aux bouts de la liste, comme sur le site :
            // la base laisse alors l'ordre tel qu'il est.
            LienNomme(
                geste = texte("admin.faq.up"),
                sujet = titre,
                onClick = { gestes.deplacer(fiche.cle, true) },
                etiquetteDeTest = EtiquettesAdmin.monter(fiche.cle),
                actif = !etat.suivi.enCours,
            )
            LienNomme(
                geste = texte("admin.faq.down"),
                sujet = titre,
                onClick = { gestes.deplacer(fiche.cle, false) },
                etiquetteDeTest = EtiquettesAdmin.descendre(fiche.cle),
                actif = !etat.suivi.enCours,
            )
        }
        fiche.statut?.let { statut ->
            BoutonsDeStatut(
                statut = statut,
                role = role,
                reglages = etat.reglages,
                motif = if (referentiel.ditPourquoiPublier) etat.motifs[fiche.cle] else null,
                enCours = etat.suivi.enCours,
                onChanger = { gestes.changerLeStatut(fiche.cle, it) },
            )
        }
        if (referentiel == Referentiel.QUESTION) SuppressionDeQuestion(fiche, etat, gestes)
    }
}

/** Les colonnes de chaque tableau du site. */
@Composable
private fun Colonnes(
    referentiel: Referentiel,
    fiche: FicheDeReferentiel,
    etat: EtatDesReferentiels,
    langue: String,
) {
    when (referentiel) {
        Referentiel.MATIERE -> {
            val court = traduire(fiche.libelleCourt, langue, "")
            if (court.isNotEmpty()) Colonne(texte("admin.subject.shortLabel"), court)
            Colonne(texte("admin.table.order"), nombre(fiche.rang))
        }

        Referentiel.NIVEAU -> {
            Colonne(texte("admin.level.cycle"), texte("admin.cycle.${fiche.cycle}"))
            Colonne(
                texte("admin.level.coverage"), contenuEnMots(etat.comptes.contenu(fiche.cle)),
            )
            Colonne(
                texte("admin.level.children"), enfantsEnMots(etat.comptes.enfants(fiche.cle)),
            )
        }

        Referentiel.THEME -> {
            val description = traduire(fiche.description, langue, "")
            if (description.isNotEmpty()) {
                Colonne(texte("admin.table.description"), description)
            }
            Colonne(texte("admin.table.order"), nombre(fiche.rang))
        }

        Referentiel.BADGE -> {
            regleEnMots(fiche.rule, etat.citees, langue)?.let {
                Colonne(texte("admin.table.rule"), it)
            }
            // La phrase ne dit pas qu'un compte se limite à une matière.
            RegleDeBadge.matiereNonDite(fiche.rule)?.let {
                Colonne(texte("admin.badge.rule.subject"), nomDe(it, etat.citees, langue))
            }
            Colonne(texte("admin.table.order"), nombre(fiche.rang))
        }

        Referentiel.AVATAR -> {
            Colonne(
                texte("admin.table.category"),
                texte("admin.avatar.category.${fiche.category}"),
            )
            Colonne(texte("admin.table.code"), fiche.forme.orEmpty())
            Colonne(
                texte("admin.table.unlock"),
                fiche.badgeQuiDebloque?.let { nomDe(it, etat.citees, langue) }
                    ?: texte("admin.avatar.unlock.none"),
            )
        }

        Referentiel.QUESTION -> {
            val langues = LangueDEdition.entries
                .filter { it.lire(fiche.question).isNotEmpty() }
                .map { texte(it.cle) }
            Colonne(texte("admin.table.languages"), langues.joinToString(" · "))
            Colonne(texte("admin.table.order"), nombre(fiche.rang))
        }
    }
}

/** Le statut, et « Proposé » ou « Fermé » pour ce qui se ferme. */
@Composable
private fun Etats(
    referentiel: Referentiel,
    fiche: FicheDeReferentiel,
    etat: EtatDesReferentiels,
) {
    val palette = LocalPalette.current
    fiche.statut?.let { EtiquetteDeStatut(it) }
    val propose = when (referentiel) {
        Referentiel.MATIERE -> "admin.subject.active"
        Referentiel.NIVEAU -> "admin.level.open"
        else -> null
    }
    if (!fiche.estPropose) {
        PastilleDAdministration(
            texte("admin.table.inactive"), palette.textSecondary, palette.surfaceSunken,
        )
    } else if (propose != null) {
        PastilleDAdministration(
            texte(propose), palette.feedbackSuccessFg, palette.feedbackSuccessBg,
        )
    }
    if (referentiel == Referentiel.NIVEAU && etat.comptes.publiePourPersonne(fiche)) {
        TexteDAppoint(
            texte("admin.level.closed.warning"),
            Modifier.testTag(EtiquettesAdmin.publiePourPersonne(fiche.cle)),
        )
    }
}

/** Supprimer une question, après son avertissement, ou ce qui l'empêche. */
@Composable
internal fun SuppressionDeQuestion(
    fiche: FicheDeReferentiel,
    etat: EtatDesReferentiels,
    gestes: GestesDeReferentiel,
) {
    var aConfirmer by rememberSaveable { mutableStateOf(false) }
    val motif = etat.motifs[fiche.cle]
    BoutonDeRetrait(
        libelle = texte("admin.faq.delete"),
        onClick = { aConfirmer = true },
        etiquetteDeTest = EtiquettesAdmin.supprimer(fiche.cle),
        actif = motif == null && !etat.suivi.enCours,
    )
    if (motif != null) {
        TexteDAppoint(
            texte("admin.delete.blocked", mapOf("reason" to motif)),
            Modifier.testTag(EtiquettesAdmin.MOTIF_DE_SUPPRESSION),
        )
    }
    if (aConfirmer) {
        ConfirmationDeRetrait(
            geste = texte("admin.faq.delete"),
            message = texte("admin.faq.delete.warning"),
            onConfirmer = {
                aConfirmer = false
                gestes.supprimer(fiche.cle)
            },
            onAnnuler = { aConfirmer = false },
        )
    }
}

// --------------------------------------------------------------------- mots

/** Le nom d'une matière ou d'un badge cité par son code, ou ce code. */
private fun nomDe(code: String, citees: List<FicheDeReferentiel>, langue: String): String =
    citees.firstOrNull { it.cle == code }?.titre(langue) ?: code

@Composable
internal fun regleEnMots(
    regle: JsonObject?,
    matieres: List<FicheDeReferentiel>,
    langue: String,
): String? = RegleDeBadge.phrase(regle) { nomDe(it, matieres, langue) }
    ?.let { texte(it.cle, it.variables) }

@Composable
internal fun enfantsEnMots(nombre: Int?): String = if (nombre == null) {
    texte("admin.home.kpi.unavailable")
} else {
    texte("admin.level.children.count", mapOf("count" to nombre))
}

@Composable
private fun contenuEnMots(contenu: ContenuDuNiveau?): String = if (contenu == null) {
    texte("admin.home.kpi.unavailable")
} else {
    couvertureEnMots(contenu.exercices, contenu.ressources, contenu.enAttente)
}
