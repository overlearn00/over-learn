package fr.overlearn.core

import fr.overlearn.core.admin.FormatDImage
import fr.overlearn.core.admin.ImageAEnvoyer
import fr.overlearn.core.admin.ImageDEquipe
import fr.overlearn.core.admin.MetadonneesDImage
import fr.overlearn.core.admin.NettoyageDImage
import fr.overlearn.core.admin.Orientation
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDImage
import java.awt.Color
import java.awt.RenderingHints
import java.awt.geom.AffineTransform
import java.awt.image.BufferedImage
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import javax.imageio.ImageIO
import kotlinx.serialization.json.JsonPrimitive
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertFalse
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Assertions.assertTrue
import org.junit.jupiter.api.Test

/** LES IMAGES (lot A4) : chemin, réduction, orientation, et ce qui part vraiment. */
class ImageDEquipeTest {

    private fun image(nom: String?, format: FormatDImage = FormatDImage.JPEG) =
        ImageAEnvoyer(ByteArray(7), format, largeur = 40, hauteur = 30, nom = nom)

    // ----------------------------------------------------------------- chemin

    @Test
    fun `le chemin garde le nom d'un fichier, sans accent ni signe`() {
        fun chemin(nom: String?) = image(nom).chemin("abc123")
        assertEquals("un-ete-a-la-mer-abc123.jpg", chemin("Un été à la MER !.PNG"))
        assertEquals("archive-tar-abc123.jpg", chemin("archive.tar.gz"))
        assertEquals("image-abc123.jpg", chemin("???.jpg"))
        assertEquals("a".repeat(48) + "-abc123.jpg", chemin("a".repeat(90) + ".jpeg"))
        assertEquals("image-abc123.png", image(null, FormatDImage.PNG).chemin("abc123"))
    }

    @Test
    fun `une photo de la phototheque ne donne pas son nom, et deux envois different`() {
        val photo = image(null)
        assertTrue(photo.chemin().matches(Regex("image-[a-z0-9]{6}\\.jpg")))
        assertEquals(20, List(20) { photo.chemin() }.toSet().size)
    }

    @Test
    fun `la fiche dit les mesures du fichier envoye`() {
        val fiche = image("x.heic").fiche("x-abc123.jpg", "  Une abeille ")
        assertEquals(
            """{"path":"x-abc123.jpg","mime_type":"image/jpeg","byte_size":7,"width":40,""" +
                """"height":30,"alt":{"fr":"Une abeille"}}""",
            fiche.toString(),
        )
    }

    // -------------------------------------------------------------- réduction

    @Test
    fun `une image trop grande se decode plus petit, avant d'allouer`() {
        assertEquals(1, NettoyageDImage.pas(4000, 3000))
        assertEquals(1, NettoyageDImage.pas(6000, 5000))
        assertEquals(2, NettoyageDImage.pas(8160, 6120))
        assertEquals(4, NettoyageDImage.pas(16320, 12240))
        // Le produit dépasse un entier : c'est justement là qu'il faut le bon compte.
        val pas = NettoyageDImage.pas(60_000, 60_000)
        assertTrue((60_000L / pas) * (60_000L / pas) <= NettoyageDImage.PIXELS_MAXIMUM)
        assertEquals(8, NettoyageDImage.pasDeVignette(2000, 1600, 160))
        assertEquals(1, NettoyageDImage.pasDeVignette(100, 80, 160))
    }

    @Test
    fun `la reduction s'arrete au premier resultat qui tient`() {
        val essais = mutableListOf<Pair<Int, Int>>()
        val encodee = NettoyageDImage.reduire(4000, 3000) { largeur, hauteur ->
            essais += largeur to hauteur
            ByteArray(largeur * hauteur)
        }!!
        assertTrue(encodee.octets.size <= NettoyageDImage.POIDS_MAXIMUM)
        assertEquals(4000 to 3000, essais.first())
        assertEquals(encodee.largeur to encodee.hauteur, essais.last())
        assertEquals(encodee.largeur * encodee.hauteur, encodee.octets.size)
        // Les proportions tiennent, et on n'a pas réduit pour rien.
        assertEquals(4.0 / 3, encodee.largeur.toDouble() / encodee.hauteur, 0.01)
        assertTrue(encodee.octets.size > NettoyageDImage.POIDS_MAXIMUM / 2)
        assertTrue(essais.size <= 3, "$essais")
    }

    @Test
    fun `une image qui tient deja ne perd rien`() {
        val encodee = NettoyageDImage.reduire(800, 600) { _, _ -> ByteArray(10) }!!
        assertEquals(800 to 600, encodee.largeur to encodee.hauteur)
    }

    @Test
    fun `un encodeur qui echoue ou ne maigrit jamais ne tourne pas sans fin`() {
        assertNull(NettoyageDImage.reduire(800, 600) { _, _ -> null })
        assertNull(NettoyageDImage.reduire(800, 600) { _, _ -> ByteArray(0) })
        val lourd = ByteArray(NettoyageDImage.POIDS_MAXIMUM + 1)
        assertNull(NettoyageDImage.reduire(800, 600) { _, _ -> lourd })
    }

    // ------------------------------------------ une vraie photo de téléphone

    private fun jpeg(image: BufferedImage): ByteArray =
        ByteArrayOutputStream().also { ImageIO.write(image, "jpg", it) }.toByteArray()

    /** Rouge à gauche, bleu à droite : on verra dans quel sens elle est posée. */
    private fun dessin(): BufferedImage =
        BufferedImage(LARGEUR, HAUTEUR, BufferedImage.TYPE_INT_RGB).apply {
            createGraphics().run {
                color = Color.RED
                fillRect(0, 0, LARGEUR / 2, HAUTEUR)
                color = Color.BLUE
                fillRect(LARGEUR / 2, 0, LARGEUR / 2, HAUTEUR)
                dispose()
            }
        }

    /**
     * Un segment EXIF comme un téléphone l'écrit : l'orientation dans le premier
     * répertoire, et un répertoire GPS avec une latitude.
     */
    private fun exif(orientation: Int): ByteArray {
        val sortie = ByteArrayOutputStream()
        fun deux(v: Int) { sortie.write(v shr 8); sortie.write(v and 0xFF) }
        fun quatre(v: Int) { deux(v ushr 16); deux(v and 0xFFFF) }
        sortie.write("Exif".toByteArray()); deux(0)
        sortie.write("MM".toByteArray()); deux(42); quatre(8)
        // Premier répertoire : orientation (0x0112), puis l'adresse du GPS (0x8825).
        deux(2)
        deux(0x0112); deux(3); quatre(1); deux(orientation); deux(0)
        deux(0x8825); deux(4); quatre(1); quatre(38)
        quatre(0)
        // Répertoire GPS : « N », puis 48° 51' 24".
        deux(2)
        deux(1); deux(2); quatre(2); sortie.write("N".toByteArray()); sortie.write(0); deux(0)
        deux(2); deux(5); quatre(3); quatre(68)
        quatre(0)
        for (part in listOf(48, 51, 24)) { quatre(part); quatre(1) }
        return sortie.toByteArray()
    }

    private fun avecExif(image: ByteArray, orientation: Int): ByteArray {
        val exif = exif(orientation)
        val longueur = exif.size + 2
        val segment = byteArrayOf(
            0xFF.toByte(), 0xE1.toByte(), (longueur shr 8).toByte(), longueur.toByte(),
        )
        return image.copyOfRange(0, 2) + segment + exif + image.copyOfRange(2, image.size)
    }

    /** Ce que fait l'application, avec le dessin du JDK à la place de celui d'Android. */
    private fun redresser(octets: ByteArray, exif: Int): ByteArray {
        val lue = ImageIO.read(ByteArrayInputStream(octets))
        val orientation = Orientation.de(exif)
        val largeur = if (orientation.echangeLesCotes) lue.height else lue.width
        val hauteur = if (orientation.echangeLesCotes) lue.width else lue.height
        val m = orientation.matrice(lue.width to lue.height, largeur, hauteur)
        val droite = BufferedImage(largeur, hauteur, BufferedImage.TYPE_INT_RGB)
        droite.createGraphics().run {
            setRenderingHint(
                RenderingHints.KEY_INTERPOLATION,
                RenderingHints.VALUE_INTERPOLATION_NEAREST_NEIGHBOR,
            )
            drawImage(lue, AffineTransform(m[0], m[3], m[1], m[4], m[2], m[5]), null)
            dispose()
        }
        return jpeg(droite)
    }

    @Test
    fun `une photo avec position et orientation part droite et sans metadonnees`() {
        val photo = avecExif(jpeg(dessin()), orientation = 6)
        assertTrue("Exif" in String(photo, Charsets.ISO_8859_1))
        assertTrue(MetadonneesDImage.presentes(photo))

        val envoyee = redresser(photo, exif = 6)
        assertFalse(MetadonneesDImage.presentes(envoyee))
        assertFalse("Exif" in String(envoyee, Charsets.ISO_8859_1))

        // Un quart de tour vers la droite : la gauche passe en haut.
        val vue = ImageIO.read(ByteArrayInputStream(envoyee))
        assertEquals(HAUTEUR to LARGEUR, vue.width to vue.height)
        assertTrue(estRouge(vue, vue.width / 2, 4))
        assertFalse(estRouge(vue, vue.width / 2, vue.height - 4))
    }

    private fun estRouge(image: BufferedImage, x: Int, y: Int): Boolean =
        Color(image.getRGB(x, y)).let { it.red > 150 && it.blue < 100 }

    /** Où va le coin haut gauche du dessin enregistré, pour les huit orientations. */
    @Test
    fun `chaque orientation pose le premier pixel a sa place`() {
        val attendus = mapOf(
            1 to (0f to 0f), 2 to (40f to 0f), 3 to (40f to 20f), 4 to (0f to 20f),
            5 to (0f to 0f), 6 to (20f to 0f), 7 to (20f to 40f), 8 to (0f to 40f),
            // Hors de la norme : l'image est prise comme elle est.
            0 to (0f to 0f), 9 to (0f to 0f),
        )
        for ((exif, coin) in attendus) {
            val orientation = Orientation.de(exif)
            val (l, h) = if (orientation.echangeLesCotes) 20 to 40 else 40 to 20
            val m = orientation.matrice(40 to 20, l, h)
            assertEquals(coin, m[2] to m[5], "orientation $exif")
            // Le coin opposé tombe à l'opposé : rien ne sort du cadre.
            val x = m[0] * 40 + m[1] * 20 + m[2]
            val y = m[3] * 40 + m[4] * 20 + m[5]
            assertEquals(l - coin.first, x, 0.001f, "orientation $exif")
            assertEquals(h - coin.second, y, 0.001f, "orientation $exif")
        }
    }

    @Test
    fun `un PNG propre passe, un PNG annote ou un autre format non`() {
        val png = ByteArrayOutputStream().also { ImageIO.write(dessin(), "png", it) }.toByteArray()
        assertFalse(MetadonneesDImage.presentes(png))
        // Un bloc `tEXt` juste après l'en-tête : longueur, nom, contenu, somme.
        val bloc = byteArrayOf(0, 0, 0, 3) + "tEXta=b".toByteArray() + ByteArray(4)
        val annote = png.copyOfRange(0, 33) + bloc + png.copyOfRange(33, png.size)
        assertTrue(MetadonneesDImage.presentes(annote))
        assertTrue(MetadonneesDImage.presentes("RIFF....WEBP".toByteArray()))
        assertTrue(MetadonneesDImage.presentes(ByteArray(0)))
    }

    // ------------------------------------------------------------ description

    @Test
    fun `corriger la description garde les autres langues`() {
        val actuelle = ImageDEquipe(
            id = "1",
            path = "p.jpg",
            alt = mapOf("fr" to "Avant", "en" to "Before"),
            status = "draft",
        )
        val formulaire = RedactionDImage.formulaire(actuelle)
        assertEquals("Avant", formulaire[RedactionDImage.DESCRIPTION])
        val prete = RedactionDImage.corriger(
            formulaire.avec(RedactionDImage.DESCRIPTION, " Après "),
            actuelle,
        ) as Redaction.Prete
        assertEquals(setOf("alt"), prete.valeurs.keys)
        assertEquals("""{"en":"Before","fr":"Après"}""", prete.valeurs["alt"].toString())
    }

    @Test
    fun `une description vide est refusee avant d'ecrire`() {
        val refus = RedactionDImage.corriger(
            RedactionDImage.formulaire(null),
            ImageDEquipe(id = "1", path = "p.jpg", status = "draft"),
        )
        assertEquals(
            Redaction.Refusee("admin.media.altRequired", listOf(RedactionDImage.DESCRIPTION)),
            refus,
        )
        assertNull(RedactionDImage.reproche("Une abeille"))
        // La requête vise une seule fiche, et la liste ne filtre rien.
        assertEquals(mapOf("id" to "1"), ImageDEquipe.une("1").filtres)
        assertEquals(JsonPrimitive(7), image(null).fiche("c", "d")["byte_size"])
    }

    private companion object {
        const val LARGEUR = 64
        const val HAUTEUR = 32
    }
}
