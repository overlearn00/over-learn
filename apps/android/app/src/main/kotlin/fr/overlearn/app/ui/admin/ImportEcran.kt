package fr.overlearn.app.ui.admin

import android.content.ActivityNotFoundException
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.donnees.TypesDeFichier
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CaseACocher
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.admin.EtatDImport
import fr.overlearn.core.admin.FormatDExport
import fr.overlearn.core.admin.GenreDeFichier
import fr.overlearn.core.admin.RapportDImport
import fr.overlearn.core.admin.ResultatDImport
import fr.overlearn.designtokens.OverLearnSpace

/** Ce que l'écran demande. Les tests en notent les appels. */
internal class GestesDImport(
    val choisir: (GenreDeFichier, Uri) -> Unit,
    val changerLOption: (GenreDeFichier, Boolean) -> Unit,
    val confirmer: (GenreDeFichier) -> Unit,
    val demanderUnModele: (GenreDeFichier) -> Unit,
    val exporter: (
        GenreDeFichier,
        FormatDExport,
        (cle: String, variables: Map<String, Any>) -> String,
    ) -> Unit,
    val exporterSansEux: () -> Unit,
    val abandonner: () -> Unit,
    val placementOuvert: () -> Unit,
    val placer: (Uri?) -> Unit,
    val emplacementImpossible: () -> Unit,
) {
    constructor(modele: ImportViewModel) : this(
        choisir = modele::choisir,
        changerLOption = modele::changerLOption,
        confirmer = modele::confirmer,
        demanderUnModele = modele::demanderUnModele,
        exporter = modele::exporter,
        exporterSansEux = modele::exporterSansEux,
        abandonner = modele::abandonner,
        placementOuvert = modele::placementOuvert,
        placer = modele::placer,
        emplacementImpossible = modele::emplacementImpossible,
    )
}

/**
 * IMPORT ET EXPORT (lot A4) — port de `app/admin/import`.
 *
 * L'application ne lit que le fichier désigné, et n'écrit qu'à l'endroit choisi : les
 * deux sélecteurs sont ceux du système, sans permission.
 */
@Composable
internal fun ImportEcran(etat: EtatDesImports, gestes: GestesDImport) {
    // Le genre attend son fichier, même si l'écran tourne pendant le choix.
    var attendu by rememberSaveable { mutableStateOf<GenreDeFichier?>(null) }
    val ouverture = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument(),
    ) { adresse ->
        val genre = attendu
        attendu = null
        if (adresse != null && genre != null) gestes.choisir(genre, adresse)
    }
    Placement(etat.remise, gestes)

    CadreDeListe(
        titre = texte("admin.import.title"),
        etiquette = EtiquettesAdmin.IMPORT,
        messages = { MessagesDeContenu(etat.remise.cleDeSucces, etat.remise.cleDErreur) },
    ) {
        item(key = "intro") {
            Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
                TexteDAppoint(texte("admin.import.intro"))
                Avis(texte("admin.import.draftOnly"))
            }
        }
        item(key = "modeles") { Modeles(etat.remise, gestes) }

        // UN SEUL ACCENT : trois rapports peuvent attendre à la fois, le premier porte
        // le bouton corail.
        val premier = GenreDeFichier.entries.firstOrNull {
            (etat.pour(it).rapport?.valid ?: 0) > 0
        }
        GenreDeFichier.entries.forEach { genre ->
            sectionDImport(
                etat = etat.pour(genre),
                principal = genre == premier,
                gestes = gestes,
                onFichier = {
                    attendu = genre
                    ouverture.ouvrir(TypesDeFichier.TOUS)
                },
            )
        }
        item(key = "export") { ExportEnMasse(etat.remise, gestes) }
    }
}

/** Ouvre « Enregistrer sous » dès qu'un fichier est prêt, et une seule fois. */
@Composable
private fun Placement(remise: EtatDeRemise, gestes: GestesDImport) {
    val lanceurs = FormatDExport.entries.associateWith { format ->
        rememberLauncherForActivityResult(
            remember(format) { ActivityResultContracts.CreateDocument(format.typeMime) },
        ) { adresse -> gestes.placer(adresse) }
    }
    LaunchedEffect(remise.pret, remise.aPlacer) {
        val fichier = remise.pret
        if (fichier == null || !remise.aPlacer) return@LaunchedEffect
        gestes.placementOuvert()
        try {
            lanceurs.getValue(fichier.format).launch(fichier.nom)
        } catch (_: ActivityNotFoundException) {
            gestes.emplacementImpossible()
        }
    }
}

@Composable
private fun Modeles(remise: EtatDeRemise, gestes: GestesDImport) {
    CarteDAdministration {
        TitreDeSection(texte("admin.import.templates"))
        TexteDAppoint(texte("admin.import.templates.intro"))
        GenreDeFichier.entries.forEach { genre ->
            LienSecondaire(
                libelle = texte(genre.cleDuModele),
                onClick = { gestes.demanderUnModele(genre) },
                etiquetteDeTest = EtiquettesAdmin.modele(genre.code),
                actif = !remise.enCours,
            )
        }
    }
}

/** Un genre : sa carte, ses lignes refusées, puis le bouton qui écrit. */
private fun LazyListScope.sectionDImport(
    etat: EtatDImport,
    principal: Boolean,
    gestes: GestesDImport,
    onFichier: () -> Unit,
) {
    val code = etat.genre.code
    item(key = "import-$code") { CarteDImport(etat, gestes, onFichier) }

    // Hors de la carte : deux mille lignes refusées ne se dessinent pas d'un coup.
    itemsIndexed(
        etat.rapport?.refusees.orEmpty(),
        key = { rang, _ -> "refus-$code-$rang" },
    ) { rang, ligne ->
        TexteDAppoint(
            texte(
                "admin.import.line",
                mapOf("line" to ligne.line, "errors" to ligne.errors.joinToString(" · ")),
            ),
            Modifier.testTag(EtiquettesAdmin.ligneRefusee(code, rang)),
        )
    }

    val valides = etat.rapport?.valid ?: 0
    if (valides > 0) {
        item(key = "importer-$code") {
            val libelle = texte("admin.import.confirm", mapOf("count" to valides))
            val etiquette = EtiquettesAdmin.importer(code)
            val confirmer = { gestes.confirmer(etat.genre) }
            if (principal) {
                BoutonPrincipal(
                    libelle = libelle,
                    onClick = confirmer,
                    actif = etat.peutConfirmer,
                    etiquetteDeTest = etiquette,
                )
            } else {
                LienSecondaire(libelle, confirmer, etiquette, actif = etat.peutConfirmer)
            }
        }
    }
}

@Composable
private fun CarteDImport(etat: EtatDImport, gestes: GestesDImport, onFichier: () -> Unit) {
    val genre = etat.genre
    CarteDAdministration {
        TitreDeSection(texte(genre.cleDuTitre))
        // Dit ici, et pas seulement dans le modèle : c'est ce qui surprend.
        if (genre == GenreDeFichier.LECON) TexteDAppoint(texte("admin.import.lesson.hint"))
        LienNomme(
            geste = texte(if (etat.enCours) "common.loading" else "admin.import.file"),
            sujet = texte(genre.cleDuTitre),
            onClick = onFichier,
            etiquetteDeTest = EtiquettesAdmin.fichier(genre.code),
            actif = !etat.enCours,
        )
        TexteDAppoint(texte("admin.import.file.hint"))
        CaseACocher(
            cochee = etat.mettreAJour,
            onChange = { gestes.changerLOption(genre, it) },
            libelle = texte("admin.import.update"),
            etiquette = EtiquettesAdmin.mettreAJour(genre.code),
        )
        TexteDAppoint(texte("admin.import.update.hint"))
        Column(modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite }) {
            etat.cleDErreur?.let {
                Encart(texte(it), etiquetteDeTest = EtiquettesAdmin.erreurDImport(genre.code))
            }
            etat.rapport?.let { Rapport(it, genre.code) }
            etat.resultat?.let { Resultat(it, genre.code) }
        }
    }
}

@Composable
private fun Rapport(rapport: RapportDImport, code: String) {
    Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
        Avis(
            texte(
                "admin.import.report",
                mapOf(
                    "total" to rapport.total,
                    "valid" to rapport.valid,
                    "rejected" to rapport.rejected,
                ),
            ),
            Modifier.testTag(EtiquettesAdmin.rapport(code)),
        )
        // La seule information qui peut faire changer d'avis : avant le bouton.
        if (rapport.enLigne > 0) {
            Avis(
                texte("admin.import.publishedWarning", mapOf("count" to rapport.enLigne)),
                Modifier.testTag(EtiquettesAdmin.enLigne(code)),
            )
        }
    }
}

@Composable
private fun Resultat(resultat: ResultatDImport, code: String) {
    Encart(
        texte(
            "admin.import.done",
            mapOf(
                "imported" to resultat.imported,
                "created" to resultat.created,
                "updated" to resultat.updated,
                "rejected" to resultat.rejected.size,
            ),
        ),
        erreur = false,
        etiquetteDeTest = EtiquettesAdmin.resultat(code),
    )
    // Sur un import ordinaire, « dont 0 mis à jour » serait du bruit.
    if (resultat.updated > 0) {
        TexteDAppoint(texte("admin.import.updated", mapOf("updated" to resultat.updated)))
    }
}

/** Deux formats, et ce que chacun permet, dit avant de choisir. */
@Composable
private fun ExportEnMasse(remise: EtatDeRemise, gestes: GestesDImport) {
    val textes = LocalTextes.current
    CarteDAdministration {
        TitreDeSection(texte("admin.export.title"))
        TexteDAppoint(texte("admin.export.intro"))
        TexteDAppoint(texte("admin.export.answerColumn"))
        TexteDAppoint(texte("admin.export.formats"))
        FormatDExport.entries.forEach { format ->
            GenreDeFichier.entries.forEach { genre ->
                LienSecondaire(
                    libelle = texte(format.cle(genre)),
                    onClick = {
                        gestes.exporter(genre, format) { cle, variables ->
                            textes.get(cle, variables)
                        }
                    },
                    etiquetteDeTest = EtiquettesAdmin.exporter(genre.code, format.extension),
                    actif = !remise.enCours,
                )
            }
        }
        Column(modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite }) {
            if (remise.enCours) TexteDAppoint(texte("common.loading"))
            if (remise.laisses > 0) LaissesDeCote(remise.laisses, gestes)
        }
    }
}

/** Des exercices ne tiennent pas dans le fichier : dit AVANT de le remettre. */
@Composable
private fun LaissesDeCote(nombre: Int, gestes: GestesDImport) {
    Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
        Avis(
            texte("admin.export.tooManyChoices", mapOf("count" to nombre)),
            Modifier.testTag(EtiquettesAdmin.EXPORT_LAISSES),
        )
        LienSecondaire(
            libelle = texte("admin.export.withoutThem"),
            onClick = gestes.exporterSansEux,
            etiquetteDeTest = EtiquettesAdmin.EXPORTER_SANS_EUX,
        )
        LienSecondaire(
            libelle = texte("common.cancel"),
            onClick = gestes.abandonner,
            etiquetteDeTest = EtiquettesAdmin.ANNULER,
        )
    }
}
