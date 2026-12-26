package fr.overlearn.app.donnees

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Matrix
import android.graphics.Paint
import android.media.ExifInterface
import fr.overlearn.core.admin.FormatDImage
import fr.overlearn.core.admin.ImageAEnvoyer
import fr.overlearn.core.admin.MetadonneesDImage
import fr.overlearn.core.admin.NettoyageDImage
import fr.overlearn.core.admin.Orientation
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.IOException

/**
 * NETTOYER UNE IMAGE SUR L'APPAREIL, AVANT L'ENVOI (lot A4).
 *
 * On décode les pixels et on écrit un NOUVEAU fichier. Rien de l'original n'est
 * recopié : position, date, modèle de l'appareil et vignette d'avant recadrage
 * n'ont donc aucun chemin pour partir. Les règles, qui se testent sans appareil,
 * sont dans `NettoyageDImage` et `Orientation`.
 */
public object NettoyeurDImage {

    private const val DECALAGE_DE_L_ALPHA = 24
    private const val OPAQUE = 0xFF

    /**
     * L'image prête, ou `null` si le système ne sait pas la décoder. À appeler hors
     * du fil principal. [nom] : `null` pour une photo de la photothèque.
     */
    public fun nettoyer(original: ByteArray, nom: String?): ImageAEnvoyer? = try {
        decoder(original)?.let { dessin ->
            val format = if (transparente(dessin)) FormatDImage.PNG else FormatDImage.JPEG
            val orientation = Orientation.de(orientation(original))
            val largeur = if (orientation.echangeLesCotes) dessin.height else dessin.width
            val hauteur = if (orientation.echangeLesCotes) dessin.width else dessin.height
            NettoyageDImage.reduire(largeur, hauteur) { l, h ->
                encoder(dessin, orientation, l, h, format)
            }
                ?.takeUnless { MetadonneesDImage.presentes(it.octets) }
                ?.let { ImageAEnvoyer(it.octets, format, it.largeur, it.hauteur, nom) }
        }
    } catch (_: OutOfMemoryError) {
        // Un appareil modeste n'a pas la place : l'écran le dit, l'application reste.
        null
    }

    /** Les dimensions d'abord, sans un pixel ; puis le décodage, réduit s'il le faut. */
    private fun decoder(original: ByteArray): Bitmap? {
        val bornes = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(original, 0, original.size, bornes)
        if (bornes.outWidth <= 0 || bornes.outHeight <= 0) return null
        val options = BitmapFactory.Options().apply {
            inSampleSize = NettoyageDImage.pas(bornes.outWidth, bornes.outHeight)
        }
        return BitmapFactory.decodeByteArray(original, 0, original.size, options)
    }

    /**
     * Un pixel au moins laisse voir le fond. `hasAlpha` ne dit que la possibilité : une
     * capture d'écran l'a, opaque de bord à bord, et pèserait trop lourd en PNG.
     */
    private fun transparente(dessin: Bitmap): Boolean {
        if (!dessin.hasAlpha()) return false
        val ligne = IntArray(dessin.width)
        return (0 until dessin.height).any { y ->
            dessin.getPixels(ligne, 0, dessin.width, 0, y, dessin.width, 1)
            ligne.any { it ushr DECALAGE_DE_L_ALPHA != OPAQUE }
        }
    }

    /** `BitmapFactory` ne redresse pas l'image : il faut lire l'orientation à part. */
    private fun orientation(original: ByteArray): Int = try {
        ExifInterface(ByteArrayInputStream(original)).getAttributeInt(
            ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL,
        )
    } catch (_: IOException) {
        ExifInterface.ORIENTATION_NORMAL
    } catch (_: RuntimeException) {
        // Un format que cette version du système ne sait pas lire. L'aperçu montre ce
        // qui partira : une image couchée se voit avant l'envoi.
        ExifInterface.ORIENTATION_NORMAL
    }

    /**
     * Toujours un NOUVEAU dessin, même à taille égale : il ne garde que des pixels
     * ordinaires, sans la couche HDR que certains téléphones joignent à l'image.
     */
    private fun encoder(
        dessin: Bitmap,
        orientation: Orientation,
        largeur: Int,
        hauteur: Int,
        format: FormatDImage,
    ): ByteArray? {
        val pose = Bitmap.createBitmap(largeur, hauteur, Bitmap.Config.ARGB_8888)
        val matrice = Matrix().apply {
            setValues(
                orientation.matrice(dessin.width to dessin.height, largeur, hauteur) +
                    floatArrayOf(0f, 0f, 1f),
            )
        }
        Canvas(pose).drawBitmap(dessin, matrice, Paint(Paint.FILTER_BITMAP_FLAG))
        val sortie = ByteArrayOutputStream()
        val type = when (format) {
            FormatDImage.JPEG -> Bitmap.CompressFormat.JPEG
            FormatDImage.PNG -> Bitmap.CompressFormat.PNG
        }
        val ecrit = pose.compress(type, NettoyageDImage.QUALITE, sortie)
        pose.recycle()
        return if (ecrit) sortie.toByteArray() else null
    }
}
