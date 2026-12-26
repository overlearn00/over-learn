package fr.overlearn.app.ui.admin

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.input.KeyboardType
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.ChampDeTexte
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.GroupeDuSite
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.LibelleDInterface
import fr.overlearn.core.admin.RequetesDeLibelles
import fr.overlearn.core.admin.VersionDeLibelle
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.designtokens.OverLearnSpace

/** Ce que les textes d'interface et le site demandent. Les tests en notent les appels. */
internal class GestesDuSite(
    val assurer: (EntreeDAdministration) -> Unit,
    val actualiser: () -> Unit,
    val chercher: (String) -> Unit,
    val changerDeLangue: (LangueDEdition) -> Unit,
    val ouvrir: (cle: String, depuisLeSite: Boolean) -> Unit,
    val retour: () -> Unit,
    val saisir: (FormulaireDEquipe) -> Unit,
    val annulerLaSaisie: () -> Unit,
    val enregistrer: () -> Unit,
    val deplier: (GroupeDuSite) -> Unit,
    val choisirLeBandeau: (String) -> Unit,
    val enregistrerLeBandeau: () -> Unit,
) {
    constructor(modele: SiteViewModel) : this(
        assurer = modele::assurer,
        actualiser = modele::actualiser,
        chercher = modele::chercher,
        changerDeLangue = modele::changerDeLangue,
        ouvrir = modele::ouvrir,
        retour = modele::retour,
        saisir = modele::saisir,
        annulerLaSaisie = modele::annulerLaSaisie,
        enregistrer = modele::enregistrer,
        deplier = modele::deplier,
        choisirLeBandeau = modele::choisirLeBandeau,
        enregistrerLeBandeau = modele::enregistrerLeBandeau,
    )
}

/** CHAQUE MOT DE L'APPLICATION — port de `app/admin/textes-interface`. */
@Composable
internal fun LibellesEcran(
    etat: EtatDuSite,
    langue: String,
    fuseau: String?,
    gestes: GestesDuSite,
    onEntree: (EntreeDAdministration) -> Unit,
) {
    LaunchedEffect(Unit) { gestes.assurer(EntreeDAdministration.LIBELLES) }
    if (etat.entree != EntreeDAdministration.LIBELLES) return

    val cle = etat.ouvert
    if (cle == null) {
        ListeDeLibelles(etat, gestes)
        return
    }
    // Un texte ouvert depuis le site y ramène, sa page encore dépliée.
    val retour = {
        if (etat.depuisLeSite) onEntree(EntreeDAdministration.SITE) else gestes.retour()
    }
    BackHandler { retour() }
    key(cle, etat.langue) { FicheDeLibelle(cle, etat, langue, fuseau, gestes, retour) }
}

// -------------------------------------------------------------------- liste

@Composable
private fun ListeDeLibelles(etat: EtatDuSite, gestes: GestesDuSite) {
    val libelles = etat.libelles
    CadreDeListe(
        titre = texte("admin.strings.title"),
        etiquette = EtiquettesAdmin.LIBELLES,
        messages = { MessagesDeContenu(etat.suivi.cleDeSucces, etat.suivi.cleDErreur) },
    ) {
        item(key = "intro") {
            Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
                TexteDAppoint(texte("admin.strings.intro"))
                TexteDAppoint(texte("admin.strings.placeholders"))
                TexteDAppoint(texte("admin.strings.icu"))
            }
        }
        item(key = "langue") { ChoixDeLangueDEdition(etat.langue, false, gestes.changerDeLangue) }
        item(key = "recherche") { Recherche(etat, gestes.chercher) }
        if (!etat.langue.exigee && libelles != null) {
            item(key = "manquants") { TraductionsManquantes(etat, gestes) }
        }
        when {
            libelles == null -> item(key = "attente") {
                if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
            }

            libelles.isEmpty() -> item(key = "vide") {
                EtatVide(VideNomme.ADMIN_LIBELLES, EtiquettesAdmin.VIDE)
            }

            else -> items(libelles, key = { "ligne-${it.key}" }) { libelle ->
                CarteDeLibelle(libelle) { gestes.ouvrir(libelle.key, false) }
            }
        }
        item(key = "pied") {
            Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
                if (libelles != null) {
                    PiedDeListe(
                        libelles.size, RequetesDeLibelles.recherche(etat.langue, etat.recherche),
                    )
                }
                Actualiser(etat.suivi.enCours, gestes.actualiser)
            }
        }
    }
}

/** Un bouton, et pas une requête par lettre tapée. */
@Composable
private fun Recherche(etat: EtatDuSite, onChercher: (String) -> Unit) {
    var saisie by rememberSaveable(etat.recherche) { mutableStateOf(etat.recherche) }
    Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
        ChampDeTexte(
            valeur = saisie,
            onValeurChangee = { saisie = it },
            libelle = texte("admin.strings.search"),
            derniereAction = true,
            etiquetteDeTest = EtiquettesAdmin.RECHERCHE,
            clavier = KeyboardType.Text,
        )
        TexteDAppoint(texte("admin.strings.search.hint"))
        LienSecondaire(
            libelle = texte("admin.filter.submit"),
            onClick = { onChercher(saisie) },
            etiquetteDeTest = EtiquettesAdmin.CHERCHER,
        )
    }
}

@Composable
private fun TraductionsManquantes(etat: EtatDuSite, gestes: GestesDuSite) {
    CarteDAdministration {
        TitreDeSection(texte("admin.strings.missing.title"))
        TexteDAppoint(texte("admin.strings.missing.intro"))
        if (etat.manquants.isEmpty()) {
            EtatVide(VideNomme.ADMIN_TRADUCTIONS, EtiquettesAdmin.RIEN_NE_MANQUE)
        }
        etat.manquants.take(RequetesDeLibelles.PLAFOND_MANQUANTS).forEach { manquant ->
            LienSecondaire(
                libelle = manquant.key,
                onClick = { gestes.ouvrir(manquant.key, false) },
                etiquetteDeTest = EtiquettesAdmin.manquant(manquant.key),
            )
        }
    }
}

/** Un texte, sa clé, et le geste qui le corrige. Sert aussi au site public. */
@Composable
internal fun CarteDeLibelle(libelle: LibelleDInterface, onOuvrir: () -> Unit) {
    CarteDAdministration(Modifier.testTag(EtiquettesAdmin.ligne(libelle.key))) {
        Text(text = libelle.value, style = MaterialTheme.typography.bodyLarge)
        libelle.context?.takeIf { it.isNotEmpty() }?.let { TexteDAppoint(it) }
        TexteDAppoint(libelle.key)
        LienNomme(
            geste = texte("admin.action.edit"),
            sujet = libelle.key,
            onClick = onOuvrir,
            etiquetteDeTest = EtiquettesAdmin.modifier(libelle.key),
        )
    }
}

// -------------------------------------------------------------------- fiche

@Composable
private fun FicheDeLibelle(
    cle: String,
    etat: EtatDuSite,
    langue: String,
    fuseau: String?,
    gestes: GestesDuSite,
    onRetour: () -> Unit,
) {
    val formulaire = etat.formulaire
    CadreDEcran(
        titre = texte("admin.strings.title"),
        etiquette = EtiquettesAdmin.FICHE,
        action = {
            PiedDeFormulaire(
                formulaire, etat.suivi, gestes.actualiser, gestes.annulerLaSaisie,
                gestes.enregistrer,
            )
        },
    ) {
        LienSecondaire(texte("common.back"), onRetour, EtiquettesAdmin.RETOUR)
        Colonne(texte("admin.strings.key"), cle)
        (etat.libelle?.context ?: etat.francais?.context)?.takeIf { it.isNotEmpty() }?.let {
            Colonne(texte("admin.strings.context"), it)
        }
        ChoixDeLangueDEdition(
            choisie = etat.langue,
            vide = formulaire != null && etat.libelle == null,
            onChoisir = gestes.changerDeLangue,
        )
        if (formulaire == null) {
            if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
        } else {
            etat.francais?.let { francais ->
                CarteDAdministration(Modifier.testTag(EtiquettesAdmin.REFERENCE_FRANCAISE)) {
                    TexteDAppoint(texte(LangueDEdition.FRANCAIS.cle))
                    Text(text = francais.value, style = MaterialTheme.typography.bodyLarge)
                }
            }
            TexteDAppoint(texte("admin.strings.placeholders"))
            ChampDeTexteLong(
                champ = SiteViewModel.CHAMP,
                libelle = texte("admin.strings.value"),
                formulaire = formulaire,
                onChange = gestes.saisir,
                lignes = 4,
            )
            Historique(etat.versions, langue, fuseau)
        }
    }
}

@Composable
private fun Historique(versions: List<VersionDeLibelle>, langue: String, fuseau: String?) {
    TitreDeSection(texte("admin.strings.history"))
    if (versions.isEmpty()) {
        EtatVide(VideNomme.ADMIN_VERSIONS, EtiquettesAdmin.AUCUNE_VERSION)
    }
    versions.forEach { version ->
        val quand = Dates.jourLong(version.quand, OverlearnLocale.resolve(langue), fuseau)
        CarteDAdministration {
            Text(
                text = texte(
                    "admin.strings.history.was", mapOf("value" to version.avant.orEmpty()),
                ),
                style = MaterialTheme.typography.bodyLarge,
            )
            if (quand.isNotEmpty()) TexteDAppoint(texte("admin.updatedAt", mapOf("date" to quand)))
        }
    }
}
