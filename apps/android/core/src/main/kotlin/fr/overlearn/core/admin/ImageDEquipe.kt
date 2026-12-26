package fr.overlearn.core.admin

import fr.overlearn.core.parent.TexteTraduit
import fr.overlearn.core.parent.traduire
import java.text.Normalizer
import kotlin.math.sqrt
import kotlin.random.Random
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * LES IMAGES (lot A4) — port de `app/admin/medias` et de `lib/{media,image}.ts`.
 *
 * Le site nettoie l'image sur son serveur ; une application n'en a pas, elle le
 * fait donc sur l'appareil, AVANT l'envoi. Tout ce qui peut se vérifier sans
 * appareil est ici : tailles, orientation, chemin, et le contrôle de ce qui part.
 */
@Serializable
public data class ImageDEquipe(
    val id: String,
    val path: String,
    @SerialName("mime_type") val typeMime: String = "",
    @SerialName("byte_size") val poids: Int = 0,
    @SerialName("width") val largeur: Int? = null,
    @SerialName("height") val hauteur: Int? = null,
    val alt: TexteTraduit? = null,
    val status: String,
) {
    public val statut: StatutDeContenu?
        get() = StatutDeContenu.entries.firstOrNull { it.code == status }

    public fun description(langue: String): String = traduire(alt, langue)

    public companion object {
        /** `listMedia` : les deux cents dernières. */
        public val LISTE: RequeteDeListe = RequeteDeListe(
            table = EntiteDeContenu.MEDIA.table,
            colonnes = listOf(
                "id", "path", "mime_type", "byte_size", "width", "height", "alt", "status",
            ),
            ordre = "created_at",
        )

        public fun une(id: String): RequeteDeListe =
            LISTE.copy(filtres = mapOf("id" to id), plafond = 1)
    }
}

/** Les deux formats que l'application écrit. Le stockage accepte aussi le WebP. */
public enum class FormatDImage(public val typeMime: String, public val extension: String) {
    JPEG("image/jpeg", "jpg"),
    PNG("image/png", "png"),
}

/** Le fichier qui part, et ce que la fiche en dira : ses mesures, jamais celles de l'original. */
public class ImageAEnvoyer(
    public val octets: ByteArray,
    public val format: FormatDImage,
    public val largeur: Int,
    public val hauteur: Int,
    /** Le nom du fichier choisi, ou `null` pour une photo de la photothèque. */
    private val nom: String?,
) {
    /** `mediaPath`. [suffixe] : deux envois du même fichier ne s'écrasent pas. */
    public fun chemin(suffixe: String = suffixeAuHasard()): String =
        "${racine(nom)}-$suffixe.${format.extension}"

    /** La fiche. `created_by` et le statut (brouillon) ne se décident pas ici. */
    public fun fiche(chemin: String, description: String): JsonObject = JsonObject(
        mapOf(
            "path" to JsonPrimitive(chemin),
            "mime_type" to JsonPrimitive(format.typeMime),
            "byte_size" to JsonPrimitive(octets.size),
            "width" to JsonPrimitive(largeur),
            "height" to JsonPrimitive(hauteur),
            "alt" to JsonObject(mapOf(LangueDEdition.FRANCAIS.code to JsonPrimitive(description.trim()))),
        ),
    )

    private companion object {
        const val LONGUEUR = 48
        const val SUFFIXE = 6
        const val BASE = 36
        val ACCENTS = Regex("[\u0300-\u036F]")
        val EXTENSION = Regex("\\.[a-z0-9]+$")
        val AUTRES = Regex("[^a-z0-9]+")

        /**
         * Une photo de la photothèque s'appelle toujours `image` : le nom que
         * l'appareil lui donne porte sa date, parfois un prénom.
         */
        fun racine(nom: String?): String =
            Normalizer.normalize(nom.orEmpty(), Normalizer.Form.NFD)
                .replace(ACCENTS, "")
                .lowercase()
                .replace(EXTENSION, "")
                .replace(AUTRES, "-")
                .trim('-')
                .take(LONGUEUR)
                .ifEmpty { "image" }

        fun suffixeAuHasard(): String =
            List(SUFFIXE) { Random.nextInt(BASE).toString(BASE) }.joinToString("")
    }
}

/** Les bornes du nettoyage, et la règle qui réduit. */
public object NettoyageDImage {
    /** Deux mégaoctets : la contrainte du seau et celle de la table. */
    public const val POIDS_MAXIMUM: Int = 2_097_152

    /** Au-delà, le site refuse ; ici on décode plus petit. */
    public const val PIXELS_MAXIMUM: Int = 30_000_000

    /** La qualité du site. */
    public const val QUALITE: Int = 82

    /** Un fichier plus lourd ne se lit même pas : aucune photo n'en approche. */
    public const val ORIGINAL_MAXIMUM: Int = 100 * 1024 * 1024

    private const val PLUS_PETIT = 0.9

    /**
     * Le pas de lecture, une puissance de deux : un pixel sur [pas] dans chaque
     * sens. Il se décide sur les dimensions annoncées par le fichier, AVANT
     * d'allouer un seul pixel.
     */
    public fun pas(largeur: Int, hauteur: Int, pixels: Int = PIXELS_MAXIMUM): Int {
        var pas = 1
        while ((largeur / pas).toLong() * (hauteur / pas) > pixels) pas *= 2
        return pas
    }

    /** Le pas d'une vignette : le petit côté reste au moins aussi grand que [cote]. */
    public fun pasDeVignette(largeur: Int, hauteur: Int, cote: Int): Int {
        var pas = 1
        while (minOf(largeur, hauteur) / (pas * 2) >= cote) pas *= 2
        return pas
    }

    /**
     * RÉDUIT JUSQU'À CE QUE LE RÉSULTAT TIENNE. On garde la qualité et on baisse les
     * dimensions : le poids suit à peu près la surface, d'où la racine carrée. À
     * chaque tour l'image rétrécit d'au moins un dixième, donc la boucle finit.
     *
     * `null` : même à un pixel, [encoder] n'a rien rendu d'acceptable.
     */
    public fun reduire(
        largeur: Int,
        hauteur: Int,
        encoder: (largeur: Int, hauteur: Int) -> ByteArray?,
    ): Encodee? {
        var l = largeur
        var h = hauteur
        while (true) {
            val octets = encoder(l, h)?.takeIf { it.isNotEmpty() } ?: return null
            if (octets.size <= POIDS_MAXIMUM) return Encodee(octets, l, h)
            if (l == 1 && h == 1) return null
            val rapport = minOf(PLUS_PETIT, PLUS_PETIT * sqrt(POIDS_MAXIMUM.toDouble() / octets.size))
            l = (l * rapport).toInt().coerceAtLeast(1)
            h = (h * rapport).toInt().coerceAtLeast(1)
        }
    }

    public class Encodee(
        public val octets: ByteArray,
        public val largeur: Int,
        public val hauteur: Int,
    )
}

/**
 * L'ORIENTATION EXIF, de 1 à 8 : un appareil photo enregistre l'image comme il est
 * tenu, et note à part comment la redresser. Cette note part avec les métadonnées ;
 * il faut donc l'appliquer aux pixels, sinon l'image s'affiche couchée.
 */
public class Orientation private constructor(private val valeur: Int) {
    /** L'image se retrouve sur le côté : largeur et hauteur s'échangent. */
    public val echangeLesCotes: Boolean get() = valeur >= TRANSPOSEE

    /**
     * La transformation affine qui pose l'image, droite, dans un cadre de
     * [largeur] par [hauteur]. Six nombres : `x' = a·x + b·y + c`, puis
     * `y' = d·x + e·y + f`.
     *
     * [source] : largeur et hauteur du dessin tel qu'il est enregistré.
     */
    public fun matrice(source: Pair<Int, Int>, largeur: Int, hauteur: Int): FloatArray {
        // `x` et `y` ramenés entre 0 et 1, puis étirés au cadre : l'orientation et
        // la réduction se font en un seul dessin.
        val x = 1f / source.first
        val y = 1f / source.second
        val (ligneX, ligneY) = when (valeur) {
            MIROIR -> floatArrayOf(-x, 0f, 1f) to floatArrayOf(0f, y, 0f)
            DEMI_TOUR -> floatArrayOf(-x, 0f, 1f) to floatArrayOf(0f, -y, 1f)
            RENVERSEE -> floatArrayOf(x, 0f, 0f) to floatArrayOf(0f, -y, 1f)
            TRANSPOSEE -> floatArrayOf(0f, y, 0f) to floatArrayOf(x, 0f, 0f)
            QUART_DE_TOUR -> floatArrayOf(0f, -y, 1f) to floatArrayOf(x, 0f, 0f)
            TRANSVERSE -> floatArrayOf(0f, -y, 1f) to floatArrayOf(-x, 0f, 1f)
            TROIS_QUARTS -> floatArrayOf(0f, y, 0f) to floatArrayOf(-x, 0f, 1f)
            else -> floatArrayOf(x, 0f, 0f) to floatArrayOf(0f, y, 0f)
        }
        return FloatArray(COEFFICIENTS) { rang ->
            if (rang < COEFFICIENTS / 2) ligneX[rang] * largeur else ligneY[rang - COEFFICIENTS / 2] * hauteur
        }
    }

    public companion object {
        private const val MIROIR = 2
        private const val DEMI_TOUR = 3
        private const val RENVERSEE = 4
        private const val TRANSPOSEE = 5
        private const val QUART_DE_TOUR = 6
        private const val TRANSVERSE = 7
        private const val TROIS_QUARTS = 8
        private const val COEFFICIENTS = 6

        /** Absente ou inconnue : l'image est déjà droite. */
        public fun de(exif: Int): Orientation =
            Orientation(if (exif in MIROIR..TROIS_QUARTS) exif else 1)
    }
}

/**
 * LE DERNIER CONTRÔLE AVANT L'ENVOI : ce fichier porte-t-il encore des métadonnées ?
 *
 * Réécrire les pixels suffit, et ce contrôle ne devrait jamais rien trouver. Il est
 * là parce qu'une version du système peut se mettre à recopier la position d'une
 * photo sans qu'une ligne d'ici ait changé, et que l'écran promet le contraire.
 */
public object MetadonneesDImage {
    private const val DEBUT = 0xFF
    private const val APP0 = 0xE0
    private const val APP15 = 0xEF
    private const val COMMENTAIRE = 0xFE
    private const val DONNEES = 0xDA
    private const val PROFIL_DE_COULEUR = "ICC_PROFILE"
    private const val ADOBE = "Adobe"
    private const val SIGNATURE_PNG = 8
    private const val EN_TETE_DE_BLOC = 8
    private const val SOMME = 4

    /** Les blocs d'un PNG qui disent comment l'afficher, et rien de qui l'a pris. */
    private val BLOCS_ADMIS = setOf(
        "IHDR", "PLTE", "IDAT", "IEND", "tRNS", "sRGB", "gAMA", "cHRM", "iCCP", "cICP", "sBIT",
        "bKGD", "pHYs",
    )

    /** `true` dès qu'un segment inattendu est là, ou que le fichier n'est ni JPEG ni PNG. */
    public fun presentes(octets: ByteArray): Boolean = when {
        octets.lire(0) == DEBUT && octets.lire(1) == 0xD8 -> dansUnJpeg(octets)
        octets.nom(1, 3) == "PNG" -> dansUnPng(octets)
        else -> true
    }

    private fun dansUnJpeg(octets: ByteArray): Boolean {
        var rang = 2
        while (octets.lire(rang) == DEBUT) {
            val genre = octets.lire(rang + 1)
            // Les pixels commencent : il n'y a plus d'en-tête à lire.
            if (genre == DONNEES) return false
            val longueur = octets.lire(rang + 2) * 256 + octets.lire(rang + 3)
            val nom = octets.nom(rang + 4, PROFIL_DE_COULEUR.length)
            val admis = genre !in APP0..APP15 && genre != COMMENTAIRE ||
                genre == APP0 || nom == PROFIL_DE_COULEUR || nom.startsWith(ADOBE)
            if (!admis) return true
            rang += 2 + longueur
        }
        return true
    }

    private fun dansUnPng(octets: ByteArray): Boolean {
        var rang = SIGNATURE_PNG
        while (rang + EN_TETE_DE_BLOC <= octets.size) {
            val longueur = (0 until SOMME).fold(0L) { total, i -> total * 256 + octets.lire(rang + i) }
            val nom = octets.nom(rang + SOMME, SOMME)
            if (nom !in BLOCS_ADMIS) return true
            if (nom == "IEND") return false
            val suivant = rang + EN_TETE_DE_BLOC + longueur + SOMME
            if (suivant > octets.size) return true
            rang = suivant.toInt()
        }
        return true
    }

    private fun ByteArray.lire(rang: Int): Int = getOrNull(rang)?.toInt()?.and(0xFF) ?: 0

    private fun ByteArray.nom(rang: Int, longueur: Int): String =
        String(CharArray(longueur) { lire(rang + it).toChar() })
}

/** La description d'une image, à l'envoi et à la correction. */
public object RedactionDImage {
    public const val DESCRIPTION: String = "alt"

    public fun formulaire(image: ImageDEquipe?): FormulaireDEquipe = FormulaireDEquipe(
        mapOf(DESCRIPTION to LangueDEdition.FRANCAIS.lire(image?.alt)),
    )

    /** `null` si la description est là. La base refuserait de publier sans elle. */
    public fun reproche(description: String): Redaction.Refusee? =
        if (description.isBlank()) {
            Redaction.Refusee("admin.media.altRequired", listOf(DESCRIPTION))
        } else {
            null
        }

    /** [actuelle] vient d'être relue : c'est d'elle que viennent les autres langues. */
    public fun corriger(formulaire: FormulaireDEquipe, actuelle: ImageDEquipe): Redaction {
        val description = formulaire[DESCRIPTION]
        reproche(description)?.let { return it }
        val langues = LangueDEdition.FRANCAIS.ecrire(actuelle.alt, description)
        return Redaction.Prete(
            JsonObject(mapOf("alt" to JsonObject(langues.mapValues { JsonPrimitive(it.value) }))),
        )
    }
}
