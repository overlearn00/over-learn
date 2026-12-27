package fr.overlearn.app.admin

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.view.WindowManager
import androidx.activity.ComponentActivity
import androidx.activity.compose.LocalActivityResultRegistryOwner
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.ActivityResultRegistry
import androidx.activity.result.ActivityResultRegistryOwner
import androidx.activity.result.contract.ActivityResultContract
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.ExperimentalComposeUiApi
import androidx.compose.ui.platform.InterceptPlatformTextInput
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.platform.SoftwareKeyboardController
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsNode
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasScrollAction
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTextReplacement
import androidx.compose.ui.text.TextLayoutResult
import androidx.core.app.ActivityOptionsCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.test.platform.app.InstrumentationRegistry
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.ReplisEmbarques
import fr.overlearn.app.navigation.CadreDeLApplication
import fr.overlearn.app.ui.admin.EspaceDEquipe
import fr.overlearn.app.ui.admin.EtiquettesAdmin
import fr.overlearn.app.ui.enfant.EtiquettesEnfant
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import fr.overlearn.core.parent.EtatDuCompte
import java.io.File
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule

/**
 * LES OUTILS DES PARCOURS DE L'ADMINISTRATION (ADR 0094). Aucune épreuve ici.
 *
 * L'administration entière, du code à l'écran, avec les textes français embarqués et le
 * cadre de la vraie application. Seuls le serveur et les sélecteurs du système sont
 * joués ([FausseEquipe]). Le jumeau iOS est `AdminUITestCase.swift`, et les captures
 * portent les mêmes noms que les siennes.
 */
internal abstract class ParcoursDAdministration {
    @get:Rule
    val regle = createAndroidComposeRule<ComponentActivity>()

    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    /** La personne a retiré son propre rôle, ou demandé son espace de famille. */
    protected var sortie: String? = null
        private set

    /** Dits ensemble à la fin : un défaut n'empêche pas les captures suivantes. */
    private val releves = mutableListOf<String>()

    @After
    fun aucun_defaut_de_mise_en_page() {
        assertEquals("", releves.joinToString("\n"))
    }

    // ------------------------------------------------------------- l'ouverture

    /** L'application, devant la porte du second facteur. */
    protected fun lancer(
        role: RoleDEquipe = RoleDEquipe.ADMIN,
        equipe: FausseEquipe = FausseEquipe(),
    ) {
        val textes = Translator(
            strings = runBlocking { ReplisEmbarques(instrumentation.targetContext).lire() },
            locale = OverlearnLocale.DEFAULT,
        )
        var verifie by mutableStateOf(false)
        regle.runOnUiThread { regle.activity.enableEdgeToEdge() }
        regle.setContent {
            SansSelecteurNiClavier {
                CadreDeLApplication(ModeDeTheme.CLAIR, textes) {
                    EspaceDEquipe(
                        portes = equipe,
                        visite = 1,
                        adresse = "equipe@exemple.test",
                        compte = EtatDuCompte(roleDEquipe = role.code),
                        verifie = verifie,
                        relecture = false,
                        cleDErreur = null,
                        onRelire = { verifie = equipe.porte.ouverte },
                        onFamille = { sortie = "famille" },
                        onRoleRetire = { sortie = "role" },
                        onSeDeconnecter = { sortie = "deconnexion" },
                    )
                }
            }
        }
        attendre(EtiquettesAdmin.SECOND_FACTEUR)
    }

    protected fun presenterLaCle(code: String = FausseEquipe.BON_CODE) {
        remplir(EtiquettesAdmin.CODE, code)
        toucher(EtiquettesAdmin.VERIFIER)
    }

    protected fun ouvrirLAdministration(
        role: RoleDEquipe = RoleDEquipe.ADMIN,
        equipe: FausseEquipe = FausseEquipe(),
    ) {
        lancer(role, equipe)
        presenterLaCle()
        attendre(EtiquettesAdmin.OUVRIR_LE_MENU)
    }

    /** Une entrée du menu, depuis n'importe quel écran. */
    protected fun entrer(entree: EntreeDAdministration, ecran: String) {
        toucher(EtiquettesAdmin.OUVRIR_LE_MENU)
        toucher(EtiquettesAdmin.entree(entree))
        attendre(ecran)
    }

    // ------------------------------------------------------------- les gestes

    private fun existe(cible: SemanticsMatcher): Boolean =
        regle.onAllNodes(cible).fetchSemanticsNodes().isNotEmpty()

    protected fun existe(etiquette: String): Boolean = existe(hasTestTag(etiquette))

    protected fun attendre(etiquette: String) {
        regle.waitUntil("« $etiquette » n'apparaît pas", ATTENTE) { existe(etiquette) }
        regle.waitForIdle()
    }

    protected fun attendreLaFin(etiquette: String) {
        regle.waitUntil("« $etiquette » reste à l'écran", ATTENTE) { !existe(etiquette) }
    }

    private fun cible(etiquette: String, dans: String?): SemanticsMatcher =
        if (dans == null) {
            hasTestTag(etiquette)
        } else {
            hasTestTag(etiquette) and hasAnyAncestor(hasTestTag(dans))
        }

    /**
     * Amène un élément à l'écran. Loin dans une longue liste, il n'est pas encore
     * composé : c'est la liste qu'on fait défiler jusqu'à lui.
     */
    protected fun amener(etiquette: String, dans: String? = null): SemanticsNodeInteraction {
        val cible = cible(etiquette, dans)
        regle.waitUntil("« $etiquette » introuvable", ATTENTE) {
            existe(cible) || chercherDansLaListe(cible)
        }
        if (existe(cible and hasAnyAncestor(hasScrollAction()))) {
            regle.onAllNodes(cible).onFirst().performScrollTo()
        }
        regle.waitForIdle()
        return regle.onAllNodes(cible).onFirst()
    }

    /** Attend une ligne, où qu'elle soit dans la liste, puis revient en haut de l'écran. */
    protected fun attendreLaLigne(etiquette: String) {
        amener(etiquette)
        defilant()?.performSemanticsAction(SemanticsActions.ScrollBy) { it(0f, TOUT_EN_HAUT) }
        regle.waitForIdle()
    }

    private fun chercherDansLaListe(cible: SemanticsMatcher): Boolean {
        if (!existe(hasScrollToNodeAction())) return false
        return try {
            regle.onAllNodes(hasScrollToNodeAction()).onFirst().performScrollToNode(cible)
            true
        } catch (_: AssertionError) {
            false
        }
    }

    protected fun toucher(etiquette: String, dans: String? = null) {
        amener(etiquette, dans).assertIsEnabled().performClick()
        regle.waitForIdle()
    }

    protected fun remplir(etiquette: String, texte: String) {
        amener(etiquette).performTextReplacement(texte)
        regle.waitForIdle()
    }

    protected fun remplirLeChamp(champ: String, texte: String) =
        remplir(EtiquettesAdmin.champ(champ), texte)

    protected fun choisir(champ: String, valeur: String) {
        toucher(EtiquettesAdmin.champ(champ))
        toucher(EtiquettesAdmin.option(valeur))
    }

    /** Un message doit se VOIR : écrit deux écrans plus haut, il ne dit rien. */
    protected fun voir(etiquette: String) {
        attendre(etiquette)
        regle.onAllNodes(hasTestTag(etiquette)).onFirst().assertIsDisplayed()
    }

    // ----------------------------------------------------------- les captures

    /**
     * L'écran du téléphone, barres du système et boîtes de dialogue comprises. La
     * capture vérifie aussi ce qu'elle montre : aucun texte coupé, aucune clé brute,
     * aucune cible sous 44, et une image qui n'est pas vide.
     *
     * [boiteDeMaterial] : le calendrier est celui de Material, dont les flèches sont
     * dessinées à 40 dans une zone d'appui de 48. On ne mesure que ce que nous dessinons.
     */
    protected fun capturer(nom: String, boiteDeMaterial: Boolean = false) {
        fermerLeClavier()
        regle.waitForIdle()
        // Ce que Compose a dessiné met encore quelques images à atteindre l'écran.
        Thread.sleep(REPOS)
        val image = requireNotNull(instrumentation.uiAutomation.takeScreenshot())
            .copy(Bitmap.Config.ARGB_8888, false)
        File(dossier(), "$nom.png").outputStream().use {
            image.compress(Bitmap.CompressFormat.PNG, 100, it)
        }
        assertTrue("$nom : l'image est vide", couleurs(image) > 2)
        val cibles = if (boiteDeMaterial) emptyList() else ciblesTropPetites()
        releves += (cibles + textesFautifs()).map { "$nom : $it" }
    }

    /**
     * [nom], puis tout ce qui se trouve plus bas : `-2`, `-3`, etc. [bas] nomme la fin de
     * l'écran, là où l'iPhone a une capture de ce nom.
     */
    protected fun capturerTout(nom: String, bas: String? = null) {
        capturer(nom)
        val base = nom.removeSuffix("-1")
        var page = 2
        while (page <= PAGES && descendre()) {
            capturer(if (bas != null && estEnBas()) bas else "$base-${page++}")
        }
    }

    private fun estEnBas(): Boolean {
        val axe = defilant()?.fetchSemanticsNode()?.config
            ?.getOrNull(SemanticsProperties.VerticalScrollAxisRange) ?: return true
        return axe.value() >= axe.maxValue()
    }

    /**
     * Un écran que le système refuse de photographier. Le test s'en assure, puis lève
     * l'interdiction le temps d'une image : la clé est fictive, et aucun mot de passe ni
     * code n'est saisi à ce moment-là.
     */
    protected fun capturerProtege(nom: String, toutLEcran: Boolean = false) {
        val secret = WindowManager.LayoutParams.FLAG_SECURE
        val fenetre = regle.activity.window
        assertTrue("$nom se laisse photographier", fenetre.attributes.flags and secret != 0)
        regle.runOnUiThread { fenetre.clearFlags(secret) }
        if (toutLEcran) capturerTout(nom) else capturer(nom)
        regle.runOnUiThread { fenetre.addFlags(secret) }
    }

    private fun fermerLeClavier() {
        val fenetre = regle.activity.window
        regle.runOnUiThread {
            WindowCompat.getInsetsController(fenetre, fenetre.decorView)
                .hide(WindowInsetsCompat.Type.ime())
        }
        regle.waitUntil("le clavier reste ouvert", ATTENTE) {
            ViewCompat.getRootWindowInsets(fenetre.decorView)
                ?.isVisible(WindowInsetsCompat.Type.ime()) != true
        }
    }

    /** Ce qui défile dans l'écran : la plus haute zone, et pas un champ de texte. */
    private fun defilant(): SemanticsNodeInteraction? {
        val trouves = regle.onAllNodes(
            hasScrollAction() and SemanticsMatcher.keyIsDefined(
                SemanticsProperties.VerticalScrollAxisRange,
            ),
        )
        val noeuds = trouves.fetchSemanticsNodes()
        return noeuds.indices.maxByOrNull { noeuds[it].size.height }?.let { trouves[it] }
    }

    /** Un peu moins d'un écran plus bas. `false` : on était déjà en bas. */
    private fun descendre(): Boolean {
        val zone = defilant() ?: return false
        val noeud = zone.fetchSemanticsNode()
        val axe = noeud.config[SemanticsProperties.VerticalScrollAxisRange]
        if (axe.value() >= axe.maxValue()) return false
        zone.performSemanticsAction(SemanticsActions.ScrollBy) {
            it(0f, noeud.size.height * PART_D_ECRAN)
        }
        regle.waitForIdle()
        // Une longue liste ESTIME sa position, qui peut reculer d'une carte haute à une
        // courte : « on n'a pas avancé » ne se déduit pas d'elle.
        return true
    }

    private fun couleurs(image: Bitmap): Int {
        val vues = mutableSetOf<Int>()
        // Le milieu seulement : les barres du système ont toujours leurs couleurs.
        for (x in 0 until image.width step 7) {
            for (y in image.height / 8 until image.height * 7 / 8 step 7) {
                vues += image.getPixel(x, y)
            }
        }
        return vues.size
    }

    private fun ciblesTropPetites(): List<String> {
        val cote = MINIMUM_D_UNE_CIBLE * regle.density.density
        return regle.onAllNodes(hasClickAction()).fetchSemanticsNodes()
            // Un mot dans une phrase est excepté de la règle (WCAG 2.5.8).
            .filterNot { it.etiquette().startsWith(EtiquettesEnfant.mot(0).dropLast(1)) }
            .filter { it.size.height < cote - 1 || it.size.width < cote - 1 }
            .map { "cible de ${it.size} : ${nomDe(it)}" }
    }

    private fun textesFautifs(): List<String> {
        val textes = regle
            .onAllNodes(
                SemanticsMatcher.keyIsDefined(SemanticsProperties.Text), useUnmergedTree = true,
            )
            .fetchSemanticsNodes()
        val coupes = textes.filter(::estCoupe).map { "texte coupé : ${nomDe(it)}" }
        val cles = textes.filter { CLE_BRUTE.matches(ecrit(it)) }.map { "clé brute : ${ecrit(it)}" }
        return coupes + cles
    }

    private fun estCoupe(noeud: SemanticsNode): Boolean {
        val mesures = mutableListOf<TextLayoutResult>()
        noeud.config.getOrNull(SemanticsActions.GetTextLayoutResult)?.action?.invoke(mesures)
        // `hasVisualOverflow` se déclenche aussi pour un texte entier, arrondi au pixel.
        return mesures.any { mesure ->
            mesure.didOverflowHeight || (0 until mesure.lineCount).any { ligne ->
                mesure.isLineEllipsized(ligne) ||
                    mesure.getLineRight(ligne) - mesure.getLineLeft(ligne) > mesure.size.width + 1
            }
        }
    }

    private fun ecrit(noeud: SemanticsNode): String =
        noeud.config.getOrNull(SemanticsProperties.Text)?.joinToString(" ") { it.text }.orEmpty()

    private fun SemanticsNode.etiquette(): String =
        config.getOrNull(SemanticsProperties.TestTag).orEmpty()

    private fun nomDe(noeud: SemanticsNode): String = listOfNotNull(
        noeud.config.getOrNull(SemanticsProperties.TestTag),
        ecrit(noeud).takeIf { it.isNotEmpty() },
        noeud.config.getOrNull(SemanticsProperties.ContentDescription)?.joinToString(" "),
    ).joinToString(" / ")

    /** Le dossier que Gradle rapporte du téléphone à la fin de la suite. */
    private fun dossier(): File {
        val demande = InstrumentationRegistry.getArguments().getString("additionalTestOutputDir")
        val dossier = demande?.let(::File)
            ?: File(instrumentation.targetContext.cacheDir, "captures")
        return dossier.apply { mkdirs() }
    }

    private companion object {
        const val ATTENTE = 15_000L
        const val REPOS = 400L
        const val PAGES = 9
        const val PART_D_ECRAN = 0.85f
        const val TOUT_EN_HAUT = -1_000_000f
        const val MINIMUM_D_UNE_CIBLE = 44
        val CLE_BRUTE = Regex("(admin|error)\\.[A-Za-z0-9_.]+")
    }
}

/**
 * Sans le clavier du système. Il s'ouvre bien après le texte posé, l'écran entier se
 * resserre, et l'appui suivant tombait parfois à côté de sa cible (exécution 52040954189).
 */
@OptIn(ExperimentalComposeUiApi::class)
@Composable
private fun SansSelecteurNiClavier(contenu: @Composable () -> Unit) {
    CompositionLocalProvider(
        LocalActivityResultRegistryOwner provides Selecteurs,
        LocalSoftwareKeyboardController provides ClavierAbsent,
    ) {
        InterceptPlatformTextInput(
            interceptor = { _, _ -> awaitCancellation() },
            content = contenu,
        )
    }
}

private object ClavierAbsent : SoftwareKeyboardController {
    override fun show() = Unit
    override fun hide() = Unit
}

/**
 * Les sélecteurs de fichiers sont ceux du système : une suite ne les pilote pas. Ils
 * rendent ici une image ou un classeur fictifs, et une place où écrire.
 */
private object Selecteurs : ActivityResultRegistryOwner {
    override val activityResultRegistry = object : ActivityResultRegistry() {
        override fun <I, O> onLaunch(
            requestCode: Int,
            contract: ActivityResultContract<I, O>,
            input: I,
            options: ActivityOptionsCompat?,
        ) {
            val uneImage = contract is ActivityResultContracts.PickVisualMedia ||
                (input as? Array<*>)?.any { it.toString().startsWith("image") } == true
            val choisi = if (uneImage) FauxFichiers.IMAGE else FauxFichiers.CLASSEUR
            dispatchResult(requestCode, Activity.RESULT_OK, Intent().setData(choisi))
        }
    }
}
