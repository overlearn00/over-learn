package fr.overlearn.app.ui.admin

import androidx.compose.foundation.layout.Column
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.ChampDeTexte
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.core.admin.DossierDeFamille
import fr.overlearn.core.admin.FicheDeReferentiel
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.vides.VideNomme

internal class GestesDesFamilles(
    val assurer: () -> Unit,
    val saisir: (String) -> Unit,
    val chercher: () -> Unit,
) {
    constructor(modele: FamillesViewModel) : this(
        assurer = modele::assurer,
        saisir = modele::saisir,
        chercher = modele::chercher,
    )
}

/**
 * ASSISTANCE AUX FAMILLES — port de `app/admin/familles/page.tsx`. L'écran montre ce que
 * la base rend, et rien d'autre : l'état d'un compte, jamais le travail d'un enfant.
 */
@Composable
internal fun FamillesEcran(
    etat: EtatDesFamilles,
    langue: String,
    fuseau: String?,
    gestes: GestesDesFamilles,
) {
    LaunchedEffect(Unit) { gestes.assurer() }
    CadreDEcran(
        titre = texte("admin.families.title"),
        etiquette = EtiquettesAdmin.FAMILLES,
        action = {
            MessagesDeContenu(etat.suivi.cleDeSucces, etat.suivi.cleDErreur)
            BoutonPrincipal(
                libelle = texte(
                    if (etat.suivi.enCours) "common.loading" else "admin.filter.submit",
                ),
                onClick = gestes.chercher,
                actif = !etat.suivi.enCours && etat.adresse.isNotBlank(),
                etiquetteDeTest = EtiquettesAdmin.CHERCHER,
            )
        },
    ) {
        Avis(texte("admin.families.intro"))
        ChampDeTexte(
            valeur = etat.adresse,
            onValeurChangee = gestes.saisir,
            libelle = texte("admin.families.search"),
            derniereAction = true,
            etiquetteDeTest = EtiquettesAdmin.RECHERCHE,
        )
        TexteDAppoint(texte("admin.families.search.hint"))

        Column(Modifier.semantics { liveRegion = LiveRegionMode.Polite }) {
            if (etat.introuvable) {
                Text(
                    text = texte("admin.families.notFound"),
                    style = MaterialTheme.typography.bodyLarge,
                    modifier = Modifier.testTag(EtiquettesAdmin.INTROUVABLE),
                )
            }
        }
        etat.dossier?.let { dossier ->
            Compte(dossier, etat.cherchee.orEmpty(), langue, fuseau)
            Enfants(dossier, etat.niveaux, langue)
        }
    }
}

@Composable
private fun Compte(
    dossier: DossierDeFamille,
    adresse: String,
    langue: String,
    fuseau: String?,
) {
    val date = Dates.jourLong(dossier.creeLe, OverlearnLocale.resolve(langue), fuseau)
    CarteDAdministration(Modifier.testTag(EtiquettesAdmin.DOSSIER)) {
        TitreDeCarte(dossier.nom ?: adresse)
        TexteDAppoint(texte("admin.families.createdAt", mapOf("date" to date)))
        TexteDAppoint(texte(dossier.cleDuConsentement))
        Colonne(texte("admin.families.subscription"), texte(dossier.cleDeLAbonnement))
        if (dossier.estUnCompteDeTest) Avis(texte("admin.families.testAccount"))
    }
}

@Composable
private fun Enfants(
    dossier: DossierDeFamille,
    niveaux: List<FicheDeReferentiel>,
    langue: String,
) {
    CarteDAdministration {
        TitreDeCarte(texte("admin.families.children"))
        TexteDAppoint(texte("admin.families.children.limits"))
        val enfants = dossier.enfants.orEmpty()
        if (enfants.isEmpty()) EtatVide(VideNomme.ADMIN_ENFANTS, EtiquettesAdmin.VIDE)
        enfants.forEach { Colonne(it.prenom, nomDuNiveau(it.niveau, niveaux, langue)) }
    }
}
