package fr.overlearn.app.donnees

import android.content.ContentResolver
import android.database.Cursor
import android.net.Uri
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import fr.overlearn.core.api.ErrorKeys
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.io.InputStream
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/**
 * LIRE ET ÉCRIRE LE FICHIER QUE LA PERSONNE A DÉSIGNÉ (lot A4).
 *
 * Le système ne donne que CE fichier : il ne faut donc aucune permission. Rien
 * n'est recopié dans l'application, pas même le temps d'un export, qui passe de la
 * mémoire à l'emplacement choisi.
 */
public interface FichiersDeLAppareil {
    /**
     * `null` : le fichier dépasse [maximum], ou la mémoire de cet appareil. Lève s'il ne
     * se lit pas.
     */
    public suspend fun lire(adresse: Uri, maximum: Int): ByteArray?

    public suspend fun nom(adresse: Uri): String?

    /** Écrit tout, ou retire le fichier resté à moitié écrit. */
    public suspend fun ecrire(adresse: Uri, octets: ByteArray)

    /** Retire un document créé pour rien, s'il est bien VIDE. */
    public suspend fun retirerSiVide(adresse: Uri)
}

public class FichiersDuSysteme(
    private val resolveur: ContentResolver,
) : FichiersDeLAppareil {

    override suspend fun lire(adresse: Uri, maximum: Int): ByteArray? = proteger("lecture") {
        val annonce = colonne(adresse, OpenableColumns.SIZE) { getLong(it) }
        if (annonce != null && annonce > maximum) {
            null
        } else {
            val flux = resolveur.openInputStream(adresse) ?: throw IOException("aucun flux")
            try {
                flux.use { jusqua(it, maximum) }
            } catch (_: OutOfMemoryError) {
                // Sous le plafond, mais trop gros pour ce téléphone : même réponse. Le
                // tampon de lecture est déjà rendu quand cette ligne s'exécute.
                null
            }
        }
    }

    /** Une taille annoncée peut manquer ou mentir : on compte aussi en lisant. */
    private fun jusqua(flux: InputStream, maximum: Int): ByteArray? {
        val sortie = ByteArrayOutputStream()
        val tampon = ByteArray(DEFAULT_BUFFER_SIZE)
        while (true) {
            val lus = flux.read(tampon)
            if (lus < 0) return sortie.toByteArray()
            sortie.write(tampon, 0, lus)
            if (sortie.size() > maximum) return null
        }
    }

    override suspend fun nom(adresse: Uri): String? = proteger("nom") {
        colonne(adresse, OpenableColumns.DISPLAY_NAME) { getString(it) }
    }

    override suspend fun ecrire(adresse: Uri, octets: ByteArray) {
        var entame = false
        try {
            proteger("écriture") {
                val flux = resolveur.openOutputStream(adresse, "wt")
                    ?: throw IOException("aucun flux")
                entame = true
                flux.use { it.write(octets) }
            }
        } catch (refus: RefusDuServeur) {
            // À moitié écrit, il aurait l'air complet et serait réimporté comme tel.
            if (entame) retirer(adresse) else retirerSiVide(adresse)
            throw refus
        }
    }

    /**
     * LA PERSONNE A PU DÉSIGNER UN FICHIER QU'ELLE AVAIT DÉJÀ, pour le remplacer.
     * Tant que rien n'y est écrit, il est à elle : seul un document vide s'efface.
     */
    override suspend fun retirerSiVide(adresse: Uri) {
        val taille = try {
            proteger("taille") { colonne(adresse, OpenableColumns.SIZE) { getLong(it) } }
        } catch (_: RefusDuServeur) {
            null
        }
        if (taille == 0L) retirer(adresse)
    }

    private suspend fun retirer(adresse: Uri) {
        try {
            proteger("retrait") { DocumentsContract.deleteDocument(resolveur, adresse) }
        } catch (_: RefusDuServeur) {
            // Un fournisseur peut refuser : le document reste chez la personne.
        }
    }

    private fun <T> colonne(adresse: Uri, nom: String, lire: Cursor.(Int) -> T): T? =
        resolveur.query(adresse, arrayOf(nom), null, null, null)?.use { curseur ->
            if (curseur.moveToFirst() && !curseur.isNull(0)) curseur.lire(0) else null
        }

    /**
     * Le fichier appartient à une autre application, et elle échoue à sa façon :
     * fichier disparu, accès retiré, fournisseur arrêté. L'écran dit la même chose.
     */
    private suspend fun <T> proteger(nom: String, geste: () -> T): T =
        withContext(Dispatchers.IO) {
            try {
                geste()
            } catch (panne: IOException) {
                throw RefusDuServeur(ErrorKeys.GENERIC, "$nom → ${panne::class.simpleName}")
            } catch (panne: RuntimeException) {
                throw RefusDuServeur(ErrorKeys.GENERIC, "$nom → ${panne::class.simpleName}")
            }
        }
}

/**
 * Ce que les sélecteurs proposent. EN FIN DE FICHIER, et pas dans les écrans : une
 * barrière qui retire les commentaires prend ces étoiles pour le début de l'un d'eux,
 * et ne lit plus la suite.
 */
public object TypesDeFichier {
    /**
     * Un même CSV porte un type différent selon le tableur et l'appareil : filtrer le
     * griserait. C'est sa lecture qui juge.
     */
    public val TOUS: Array<String> get() = arrayOf("*/*")
    public val IMAGES: Array<String> get() = arrayOf("image/*")
}
