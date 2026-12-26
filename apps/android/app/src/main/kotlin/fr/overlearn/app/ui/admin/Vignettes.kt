package fr.overlearn.app.ui.admin

import android.graphics.BitmapFactory
import android.os.SystemClock
import android.util.LruCache
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.ProvidableCompositionLocal
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.lifecycle.ViewModel
import fr.overlearn.app.donnees.PasserelleDImages
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.admin.NettoyageDImage
import fr.overlearn.designtokens.OverLearnShape
import fr.overlearn.designtokens.OverLearnSize
import kotlin.time.Duration.Companion.minutes
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

/** Ce qui sait montrer une image du stockage privé. */
public interface Vignettes {
    /**
     * L'image réduite, ou `null` si elle ne se lit pas. [parmi] : les autres chemins
     * de l'écran, signés dans le même appel. [cote] : le côté voulu, en pixels.
     */
    public suspend fun lire(chemin: String, parmi: List<String>, cote: Int): ImageBitmap?
}

/** Le défaut, et celui des tests : aucune image ne se lit. */
public object AucuneVignette : Vignettes {
    override suspend fun lire(chemin: String, parmi: List<String>, cote: Int): ImageBitmap? = null
}

public val LocalVignettes: ProvidableCompositionLocal<Vignettes> =
    staticCompositionLocalOf { AucuneVignette }

/**
 * LES VIGNETTES DE L'ÉQUIPE (lot A4). EN MÉMOIRE SEULEMENT : ces images peuvent être
 * des brouillons, rien ne s'écrit sur l'appareil. Les adresses signées ne sortent
 * pas d'ici, et tout disparaît avec la visite.
 */
public class VignettesViewModel(
    private val passerelle: PasserelleDImages,
) : ViewModel(), Vignettes {

    private val verrou = Mutex()
    private var adresses: Map<String, String> = emptyMap()
    private var signeesA = 0L

    private val images = object : LruCache<String, ImageBitmap>(OCTETS_EN_MEMOIRE) {
        override fun sizeOf(key: String, value: ImageBitmap): Int =
            value.width * value.height * OCTETS_PAR_PIXEL
    }

    // Un échec ne se retient pas : la vignette se redemande quand elle revient à
    // l'écran.
    override suspend fun lire(chemin: String, parmi: List<String>, cote: Int): ImageBitmap? {
        images.get(chemin)?.let { return it }
        return try {
            adresse(chemin, parmi)?.let { adresse ->
                val octets = passerelle.lire(adresse)
                withContext(Dispatchers.Default) { reduire(octets, cote) }
                    ?.also { images.put(chemin, it) }
            }
        } catch (_: RefusDuServeur) {
            null
        }
    }

    /**
     * Le verrou fait attendre les autres vignettes de l'écran : la première signe pour
     * toutes, et il n'y a qu'un appel. Tout se signe à nouveau avant l'heure.
     */
    private suspend fun adresse(chemin: String, parmi: List<String>): String? = verrou.withLock {
        val maintenant = SystemClock.elapsedRealtime()
        if (maintenant - signeesA > VIE.inWholeMilliseconds) adresses = emptyMap()
        if (chemin !in adresses) {
            if (adresses.isEmpty()) signeesA = maintenant
            val manquants = (parmi + chemin).distinct() - adresses.keys
            adresses = adresses + passerelle.signer(manquants)
        }
        adresses[chemin]
    }

    private companion object {
        /** Une adresse vit une heure ; on la change un peu avant. */
        val VIE = 55.minutes
        const val OCTETS_EN_MEMOIRE = 16 * 1024 * 1024
        const val OCTETS_PAR_PIXEL = 4
    }
}

/** Des octets en petite image, ou `null` s'ils n'en sont pas une. */
internal fun reduire(octets: ByteArray, cote: Int): ImageBitmap? {
    val bornes = BitmapFactory.Options().apply { inJustDecodeBounds = true }
    BitmapFactory.decodeByteArray(octets, 0, octets.size, bornes)
    if (bornes.outWidth <= 0 || bornes.outHeight <= 0) return null
    val options = BitmapFactory.Options().apply {
        inSampleSize = NettoyageDImage.pasDeVignette(bornes.outWidth, bornes.outHeight, cote)
    }
    return BitmapFactory.decodeByteArray(octets, 0, octets.size, options)?.asImageBitmap()
}

@Composable
internal fun coteDeVignette(): Int =
    with(LocalDensity.current) { OverLearnSize.thumb.roundToPx() }

/** Une image du stockage, ou le texte qui dit qu'elle ne se lit pas. */
@Composable
internal fun Vignette(
    chemin: String,
    parmi: List<String>,
    /** `null` : son nom est écrit juste à côté. */
    description: String?,
    /** Dans une liste de choix : un cadre vide, pas la phrase à chaque ligne. */
    compacte: Boolean = false,
) {
    val vignettes = LocalVignettes.current
    val cote = coteDeVignette()
    var lue by remember(chemin) { mutableStateOf<ImageBitmap?>(null) }
    var finie by remember(chemin) { mutableStateOf(false) }
    LaunchedEffect(vignettes, chemin) {
        lue = vignettes.lire(chemin, parmi, cote)
        finie = true
    }
    if (lue == null && finie && !compacte) {
        TexteDAppoint(
            texte("admin.media.notReadable"),
            Modifier.testTag(EtiquettesAdmin.IMAGE_ILLISIBLE),
        )
    } else {
        CadreDImage(lue, description)
    }
}

/** Le cadre d'une vignette, vide tant que l'image n'est pas là. */
@Composable
internal fun CadreDImage(image: ImageBitmap?, description: String?) {
    Box(
        modifier = Modifier
            .size(OverLearnSize.thumb)
            .clip(RoundedCornerShape(OverLearnShape.radiusControl))
            .background(LocalPalette.current.surfaceSunken),
    ) {
        if (image != null) {
            // Entière, comme sur le site : recadrée, on ne reconnaîtrait plus laquelle.
            Image(
                bitmap = image,
                contentDescription = description,
                contentScale = ContentScale.Fit,
                modifier = Modifier.size(OverLearnSize.thumb),
            )
        }
    }
}

/** Ce qu'une liste de choix montre à côté d'un nom : la vignette de l'image. */
internal fun vignettesDesChoix(
    chemins: Map<String, String>,
): @Composable (valeur: String, dansLaListe: Boolean) -> Unit = { valeur, dansLaListe ->
    chemins[valeur]?.let { chemin ->
        Vignette(chemin, chemins.values.toList(), description = null, compacte = dansLaListe)
    }
}
