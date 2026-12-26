package fr.overlearn.app

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.media.ExifInterface
import androidx.test.ext.junit.runners.AndroidJUnit4
import fr.overlearn.app.donnees.NettoyeurDImage
import fr.overlearn.core.admin.FormatDImage
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * LE VRAI CHEMIN D'UNE PHOTO, SUR UN VRAI APPAREIL (lot A4) : décodée, redressée,
 * réécrite. Les mêmes règles se testent sans appareil dans `ImageDEquipeTest`.
 */
@RunWith(AndroidJUnit4::class)
class NettoyeurDImageTest {

    /** Couchée, comme un téléphone tenu debout l'enregistre : le haut est à gauche. */
    private fun photo(): ByteArray {
        val dessin = Bitmap.createBitmap(LARGEUR, HAUTEUR, Bitmap.Config.ARGB_8888)
        dessin.eraseColor(Color.WHITE)
        Canvas(dessin).drawRect(
            0f, 0f, LARGEUR / 4f, HAUTEUR.toFloat(), Paint().apply { color = Color.BLACK },
        )
        val jpeg = encoder(dessin, Bitmap.CompressFormat.JPEG)
        val exif = exif(ExifInterface.ORIENTATION_ROTATE_90)
        val longueur = exif.size + 2
        val segment = byteArrayOf(-1, 0xE1.toByte(), (longueur shr 8).toByte(), longueur.toByte())
        return jpeg.copyOfRange(0, 2) + segment + exif + jpeg.copyOfRange(2, jpeg.size)
    }

    private fun encoder(dessin: Bitmap, format: Bitmap.CompressFormat): ByteArray =
        ByteArrayOutputStream().also { dessin.compress(format, 100, it) }.toByteArray()

    /** Un segment EXIF minimal : l'orientation, et le modèle de l'appareil. */
    private fun exif(orientation: Int): ByteArray {
        val modele = "Telephone\u0000".toByteArray()
        val sortie = ByteArrayOutputStream()
        fun deux(valeur: Int) {
            sortie.write(valeur shr 8)
            sortie.write(valeur and 0xFF)
        }
        fun quatre(valeur: Int) {
            deux(valeur shr 16)
            deux(valeur and 0xFFFF)
        }
        sortie.write("Exif\u0000\u0000MM".toByteArray())
        deux(42)
        quatre(8)
        deux(2)
        deux(0x0110)
        deux(2)
        quatre(modele.size)
        quatre(38)
        deux(0x0112)
        deux(3)
        quatre(1)
        deux(orientation)
        deux(0)
        quatre(0)
        sortie.write(modele)
        return sortie.toByteArray()
    }

    private fun lue(octets: ByteArray) = ExifInterface(ByteArrayInputStream(octets))

    @Test
    fun une_photo_couchee_part_droite_et_sans_metadonnees() {
        val original = photo()
        // L'épreuve n'en est une que si l'original porte bien ce qu'on retire.
        assertEquals("Telephone", lue(original).getAttribute(ExifInterface.TAG_MODEL))

        val envoyee = NettoyeurDImage.nettoyer(original, nom = null)!!

        assertEquals(FormatDImage.JPEG, envoyee.format)
        assertEquals(HAUTEUR to LARGEUR, envoyee.largeur to envoyee.hauteur)
        assertNull(lue(envoyee.octets).getAttribute(ExifInterface.TAG_MODEL))
        val droite = BitmapFactory.decodeByteArray(envoyee.octets, 0, envoyee.octets.size)
        assertEquals(HAUTEUR to LARGEUR, droite.width to droite.height)
        // Le bord gauche est passé en haut.
        assertTrue(Color.red(droite.getPixel(HAUTEUR / 2, 4)) < 64)
        assertTrue(Color.red(droite.getPixel(HAUTEUR / 2, LARGEUR - 4)) > 192)
    }

    @Test
    fun la_transparence_garde_le_png_et_une_image_opaque_devient_un_jpeg() {
        val dessin = Bitmap.createBitmap(LARGEUR, HAUTEUR, Bitmap.Config.ARGB_8888)
        val trouee = encoder(dessin, Bitmap.CompressFormat.PNG)
        assertEquals(FormatDImage.PNG, NettoyeurDImage.nettoyer(trouee, "a.png")!!.format)

        dessin.eraseColor(Color.WHITE)
        val opaque = encoder(dessin, Bitmap.CompressFormat.PNG)
        assertEquals(FormatDImage.JPEG, NettoyeurDImage.nettoyer(opaque, "a.png")!!.format)
    }

    @Test
    fun un_fichier_qui_n_est_pas_une_image_ne_part_pas() {
        assertNull(NettoyeurDImage.nettoyer("bonjour".toByteArray(), "a.jpg"))
    }

    private companion object {
        const val LARGEUR = 160
        const val HAUTEUR = 80
    }
}
