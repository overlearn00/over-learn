package fr.overlearn.app.ui.admin

import android.content.ActivityNotFoundException
import android.net.Uri
import androidx.activity.compose.BackHandler
import androidx.activity.compose.ManagedActivityResultLauncher
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.PickVisualMediaRequest
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import fr.overlearn.app.donnees.TypesDeFichier
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.ImageAEnvoyer
import fr.overlearn.core.admin.ImageDEquipe
import fr.overlearn.core.admin.RedactionDImage
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.designtokens.OverLearnSpace

/** Ce que l'écran des images demande. Les tests en notent les appels. */
internal class GestesDesMedias(
    val assurer: () -> Unit,
    val actualiser: () -> Unit,
    val choisir: (adresse: Uri, depuisLaPhototheque: Boolean) -> Unit,
    val decrire: (FormulaireDEquipe) -> Unit,
    val envoyer: () -> Unit,
    val ouvrir: (String) -> Unit,
    val retour: () -> Unit,
    val saisir: (FormulaireDEquipe) -> Unit,
    val annulerLaSaisie: () -> Unit,
    val enregistrer: () -> Unit,
    val changerLeStatut: (id: String, vers: StatutDeContenu) -> Unit,
    val supprimer: (String) -> Unit,
) {
    constructor(modele: MediasViewModel) : this(
        assurer = modele::assurer,
        actualiser = modele::actualiser,
        choisir = modele::choisir,
        decrire = modele::decrire,
        envoyer = modele::envoyer,
        ouvrir = modele::ouvrir,
        retour = modele::retour,
        saisir = modele::saisir,
        annulerLaSaisie = modele::annulerLaSaisie,
        enregistrer = modele::enregistrer,
        changerLeStatut = modele::changerLeStatut,
        supprimer = modele::supprimer,
    )
}

/** LES IMAGES (lot A4) — port de `app/admin/medias`. */
@Composable
internal fun MediasEcran(
    etat: EtatDesMedias,
    role: RoleDEquipe,
    langue: String,
    gestes: GestesDesMedias,
) {
    // Voir `ContenusEcran` : après un retour du système, le modèle repart de rien.
    LaunchedEffect(Unit) { gestes.assurer() }
    if (etat.entree == null) return

    BackHandler(enabled = etat.ouvert != null) { gestes.retour() }

    key(etat.ouvert) {
        if (etat.ouvert == null) {
            ListeDesImages(etat, role, langue, gestes)
        } else {
            FicheDImage(etat, role, langue, gestes)
        }
    }
}

@Composable
private fun ListeDesImages(
    etat: EtatDesMedias,
    role: RoleDEquipe,
    langue: String,
    gestes: GestesDesMedias,
) {
    val images = etat.images
    // Ici, et non dans la carte : sortie de l'écran, elle ne recevrait pas le choix.
    val phototheque = rememberLauncherForActivityResult(
        ActivityResultContracts.PickVisualMedia(),
    ) { adresse -> adresse?.let { gestes.choisir(it, true) } }
    val fichiers = rememberLauncherForActivityResult(
        ActivityResultContracts.OpenDocument(),
    ) { adresse -> adresse?.let { gestes.choisir(it, false) } }

    CadreDeListe(
        titre = texte("admin.media.title"),
        etiquette = EtiquettesAdmin.IMAGES,
        messages = {
            MessagesDeContenu(
                etat.suivi.cleDeSucces, etat.envoi.cleDuMessage ?: etat.suivi.cleDErreur,
            )
        },
    ) {
        item(key = "intro") {
            Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
                TexteDAppoint(texte("admin.media.intro"))
                Avis(texte("admin.media.exif"))
            }
        }
        item(key = "envoi") {
            Envoi(
                etat = etat,
                gestes = gestes,
                onPhototheque = {
                    phototheque.ouvrir(
                        PickVisualMediaRequest(ActivityResultContracts.PickVisualMedia.ImageOnly),
                    )
                },
                onFichier = { fichiers.ouvrir(TypesDeFichier.IMAGES) },
            )
        }
        when {
            images == null -> item(key = "attente") {
                if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
            }

            images.isEmpty() -> item(key = "vide") {
                EtatVide(VideNomme.ADMIN_IMAGES, EtiquettesAdmin.VIDE)
            }

            else -> {
                val chemins = images.map { it.path }
                items(images, key = { "image-${it.id}" }) { image ->
                    CarteDImage(image, chemins, etat, role, langue, gestes)
                }
            }
        }
        item(key = "pied") {
            Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs)) {
                if (images != null) PiedDeListe(images.size, ImageDEquipe.LISTE)
                Actualiser(etat.suivi.enCours, gestes.actualiser)
            }
        }
    }
}

/**
 * CHOISIR, DÉCRIRE, ENVOYER. Deux sélecteurs du système : l'application ne reçoit que
 * l'image désignée, et ne demande donc aucune permission.
 */
@Composable
private fun Envoi(
    etat: EtatDesMedias,
    gestes: GestesDesMedias,
    onPhototheque: () -> Unit,
    onFichier: () -> Unit,
) {
    CarteDAdministration {
        TitreDeSection(texte("admin.media.new"))
        TexteDAppoint(texte("admin.media.file.hint.native"))
        LienSecondaire(
            libelle = texte("admin.media.library"),
            onClick = onPhototheque,
            etiquetteDeTest = EtiquettesAdmin.PHOTOTHEQUE,
            actif = !etat.suivi.enCours,
        )
        LienSecondaire(
            libelle = texte("admin.media.file"),
            onClick = onFichier,
            etiquetteDeTest = EtiquettesAdmin.FICHIER,
            actif = !etat.suivi.enCours,
        )
        etat.choisie?.let { ApercuDuChoix(it, etat.envoi[RedactionDImage.DESCRIPTION]) }
        ChampDeTexteLong(
            champ = RedactionDImage.DESCRIPTION,
            libelle = texte("admin.media.alt"),
            formulaire = etat.envoi,
            onChange = gestes.decrire,
            aide = texte("admin.media.alt.hint"),
        )
        BoutonPrincipal(
            modifier = AvantLeBouton,
            libelle = texte(if (etat.suivi.enEcriture) "common.loading" else "admin.media.upload"),
            onClick = gestes.envoyer,
            actif = !etat.suivi.enCours,
            etiquetteDeTest = EtiquettesAdmin.ENVOYER,
        )
    }
}

/** Un appareil sans sélecteur de fichiers existe : rien à ouvrir, et rien ne tombe. */
internal fun <I> ManagedActivityResultLauncher<I, *>.ouvrir(demande: I) {
    try {
        launch(demande)
    } catch (_: ActivityNotFoundException) {
        // Rien n'a été choisi : l'écran reste comme il était.
    }
}

/** Le fichier nettoyé, tel qu'il partira. */
@Composable
private fun ApercuDuChoix(image: ImageAEnvoyer, description: String) {
    val cote = coteDeVignette()
    val dessin = remember(image, cote) { reduire(image.octets, cote) }
    Box(modifier = Modifier.testTag(EtiquettesAdmin.IMAGE_CHOISIE)) {
        CadreDImage(dessin, description.ifBlank { texte("admin.table.image") })
    }
}

@Composable
private fun CarteDImage(
    image: ImageDEquipe,
    chemins: List<String>,
    etat: EtatDesMedias,
    role: RoleDEquipe,
    langue: String,
    gestes: GestesDesMedias,
) {
    val nom = nomDImage(image, langue)
    CarteDAdministration(Modifier.testTag(EtiquettesAdmin.ligne(image.id))) {
        Vignette(image.path, chemins, description = null)
        Text(
            text = nom,
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.semantics { heading() },
        )
        TexteDAppoint(image.path)
        image.statut?.let { EtiquetteDeStatut(it) }
        LienNomme(
            geste = texte("admin.action.edit"),
            sujet = nom,
            onClick = { gestes.ouvrir(image.id) },
            etiquetteDeTest = EtiquettesAdmin.modifier(image.id),
        )
        image.statut?.let { statut ->
            BoutonsDeStatut(
                statut = statut,
                role = role,
                reglages = etat.reglages,
                motif = etat.motifs[image.id],
                enCours = etat.suivi.enCours,
                onChanger = { gestes.changerLeStatut(image.id, it) },
            )
        }
    }
}

/** Corriger la description, et supprimer pour un administrateur. */
@Composable
private fun FicheDImage(
    etat: EtatDesMedias,
    role: RoleDEquipe,
    langue: String,
    gestes: GestesDesMedias,
) {
    val fiche = etat.fiche
    val formulaire = etat.formulaire
    CadreDEcran(
        titre = fiche?.let { nomDImage(it, langue) } ?: texte("admin.media.title"),
        etiquette = EtiquettesAdmin.FICHE,
        action = {
            PiedDeFormulaire(
                formulaire, etat.suivi, gestes.actualiser, gestes.annulerLaSaisie,
                gestes.enregistrer,
            )
        },
    ) {
        LienSecondaire(texte("common.back"), gestes.retour, EtiquettesAdmin.RETOUR)
        if (fiche == null || formulaire == null) {
            if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
        } else {
            Vignette(fiche.path, listOf(fiche.path), description = null)
            TexteDAppoint(fiche.path)
            if (fiche.id in etat.motifs) {
                val motif = etat.motifs[fiche.id]
                if (motif == null) {
                    TexteDAppoint(
                        texte("admin.publishable"), Modifier.testTag(EtiquettesAdmin.PUBLIABLE),
                    )
                } else {
                    TexteDAppoint(
                        texte("admin.blocked", mapOf("reason" to motif)),
                        Modifier.testTag(EtiquettesAdmin.MOTIF),
                    )
                }
            }
            ChampDeTexteLong(
                champ = RedactionDImage.DESCRIPTION,
                libelle = texte("admin.media.alt"),
                formulaire = formulaire,
                onChange = gestes.saisir,
                aide = texte("admin.media.alt.hint"),
            )
            // Seul un administrateur supprime : un éditeur n'a pas de bouton qui
            // refuserait.
            if (role == RoleDEquipe.ADMIN) {
                Suppression(actif = !etat.suivi.enCours) { gestes.supprimer(fiche.id) }
            }
        }
    }
}

@Composable
private fun Suppression(actif: Boolean, onSupprimer: () -> Unit) {
    var aConfirmer by rememberSaveable { mutableStateOf(false) }
    val geste = texte("admin.media.delete")
    BoutonDeRetrait(geste, { aConfirmer = true }, EtiquettesAdmin.SUPPRIMER, actif = actif)
    if (aConfirmer) {
        ConfirmationDeRetrait(
            geste = geste,
            message = null,
            onConfirmer = {
                aConfirmer = false
                onSupprimer()
            },
            onAnnuler = { aConfirmer = false },
        )
    }
}

/** Sans description, le nom du fichier : jamais une carte sans titre. */
private fun nomDImage(image: ImageDEquipe, langue: String): String =
    image.description(langue).ifBlank { image.path }
