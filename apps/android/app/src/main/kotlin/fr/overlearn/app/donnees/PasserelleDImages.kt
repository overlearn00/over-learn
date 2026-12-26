package fr.overlearn.app.donnees

import android.util.Log
import fr.overlearn.core.admin.EcritureDEquipe
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.FormatDImage
import fr.overlearn.core.admin.ImageDEquipe
import fr.overlearn.core.api.ErrorKeys
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.exceptions.SupabaseEncodingException
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.storage.BucketApi
import io.github.jan.supabase.storage.storage
import io.ktor.client.statement.readRawBytes
import io.ktor.http.ContentType
import io.ktor.http.HttpMethod
import io.ktor.http.isSuccess
import kotlin.time.Duration.Companion.hours

/**
 * LE STOCKAGE DES IMAGES, VU DE L'ÉQUIPE (lot A4).
 *
 * À part de [PasserelleEquipe], qui ne parle qu'à la base : ses doublures n'ont
 * pas à connaître les fichiers. Le seau est privé, et chaque appel part avec le
 * jeton du membre de l'équipe.
 */
public interface PasserelleDImages {
    /**
     * Une adresse d'une heure par fichier, en UN appel. Un chemin que le stockage
     * n'a pas, ou n'ouvre pas, est absent de la réponse.
     */
    public suspend fun signer(chemins: List<String>): Map<String, String>

    public suspend fun lire(adresse: String): ByteArray

    public suspend fun envoyer(chemin: String, octets: ByteArray, format: FormatDImage)

    /** Retire un fichier. Un échec ne remonte pas : il se note dans le journal. */
    public suspend fun retirer(chemin: String)

    /** Supprime la FICHE, et prouve qu'elle l'a été. Le fichier reste à retirer. */
    public suspend fun supprimerLaFiche(id: String)
}

public class PasserelleDImagesSupabase(
    private val client: SupabaseClient,
) : PasserelleDImages {

    private val seau: BucketApi get() = client.storage.from(SEAU)

    override suspend fun signer(chemins: List<String>): Map<String, String> =
        if (chemins.isEmpty()) {
            emptyMap()
        } else {
            executerOuRefuser("adresses media") { signerParLots(chemins) }
        }

    /**
     * UN SEUL FICHIER MANQUANT REND TOUTE LA RÉPONSE ILLISIBLE : le stockage met
     * `null` à la place de son adresse, et la bibliothèque attend un texte. On
     * coupe alors la liste en deux, jusqu'à isoler le fichier en cause. Sans cela,
     * une image disparue cacherait toutes les autres vignettes.
     */
    private suspend fun signerParLots(chemins: List<String>): Map<String, String> = try {
        seau.createSignedUrls(VIE_D_UNE_ADRESSE, chemins).associate { it.path to it.signedURL }
    } catch (illisible: SupabaseEncodingException) {
        if (chemins.size == 1) {
            emptyMap()
        } else {
            val milieu = chemins.size / 2
            signerParLots(chemins.take(milieu)) + signerParLots(chemins.drop(milieu))
        }
    }

    override suspend fun lire(adresse: String): ByteArray {
        val octets = executerOuRefuser("lecture media") {
            val reponse = client.httpClient.request(adresse) { method = HttpMethod.Get }
            if (reponse.status.isSuccess()) reponse.readRawBytes() else ByteArray(0)
        }
        if (octets.isEmpty()) throw RefusDuServeur(ErrorKeys.GENERIC, "lecture media → rien")
        return octets
    }

    override suspend fun envoyer(chemin: String, octets: ByteArray, format: FormatDImage) {
        try {
            executerOuRefuser("envoi media") {
                seau.upload(chemin, octets) {
                    upsert = false
                    contentType = ContentType.parse(format.typeMime)
                }
            }
        } catch (refus: RefusDuServeur) {
            throw RefusDuServeur("admin.media.uploadFailed", refus.diagnostic)
        }
    }

    override suspend fun retirer(chemin: String) {
        try {
            executerOuRefuser("retrait media") { seau.delete(chemin) }
        } catch (refus: RefusDuServeur) {
            // Sans le chemin : un nom de fichier peut porter un prénom.
            Log.w("Overlearn", "Une image sans fiche est restée au stockage. ${refus.diagnostic}")
        }
    }

    override suspend fun supprimerLaFiche(id: String) {
        val nom = "suppression ${EntiteDeContenu.MEDIA.table}"
        val rendues = executerOuRefuser(nom) {
            client.from(EntiteDeContenu.MEDIA.table).delete {
                filter { eq("id", id) }
                select(Columns.list("id"))
            }.data
        }
        EcritureDEquipe.identifiant(decoder(rendues), "id")
            ?: throw RefusDuServeur("error.forbidden", "$nom → aucune ligne")
    }

    private companion object {
        const val SEAU = "media"

        /** Assez pour parcourir une liste, trop court pour circuler. */
        val VIE_D_UNE_ADRESSE = 1.hours
    }
}

// ------------------------------------------------------------- lectures typées

public suspend fun PasserelleEquipe.images(): List<ImageDEquipe> =
    decoder(lignes(ImageDEquipe.LISTE))

/** Cette fiche existe-t-elle ? Le chemin porte un suffixe tiré au hasard. */
public suspend fun PasserelleEquipe.aUneImage(chemin: String): Boolean =
    decoder<List<ImageDEquipe>>(
        lignes(ImageDEquipe.LISTE.copy(filtres = mapOf("path" to chemin), plafond = 1)),
    ).isNotEmpty()

/** `null` : la fiche n'existe pas, ou plus. */
public suspend fun PasserelleEquipe.image(id: String): ImageDEquipe? =
    decoder<List<ImageDEquipe>>(lignes(ImageDEquipe.une(id))).firstOrNull()
