package fr.overlearn.app

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toPixelMap
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.parent.EspaceParentEcran
import fr.overlearn.app.ui.parent.EtiquettesParent
import fr.overlearn.app.ui.parent.QuiJoueEcran
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import fr.overlearn.core.parent.EtatDuCompte
import fr.overlearn.core.parent.ProfilEnfant
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * L'AVATAR SUR UNE CARTE, PROUVÉ PAR LES PIXELS — ET NON PAR UNE CAPTURE
 * QU'ON REGARDE.
 *
 * POURQUOI CE FICHIER NE RESSEMBLE À AUCUN AUTRE TEST DU DÉPÔT. Un avatar est
 * un `Canvas` : il n'a aucun texte à chercher, et il est muet pour TalkBack par
 * décision de produit. Un test d'interface ordinaire ne peut donc rien exiger
 * de lui — et c'est exactement ainsi qu'une capture montrant une roue de
 * chargement sur fond vide a été livrée, commitée et revue sur ce dépôt, le
 * 2026-12-09. « Le test est vert » voulait dire « l'écran s'est composé », pas
 * « l'avatar était dessiné ».
 *
 * CE QUE CES TESTS FONT À LA PLACE : ils capturent le rectangle de l'avatar et
 * COMPTENT SES COULEURS DISTINCTES. Un portrait composé en peint beaucoup
 * (teint, cheveux, étoffe, col, accent, contour, fond) ; le rond de repli en
 * peint deux, plus l'anticrénelage de son bord ; un écran vide ou une roue en
 * peint une ou deux. Les trois états se distinguent donc par un NOMBRE, et pas
 * par un œil. C'est le même procédé que le lot K côté iOS, qui compte les
 * couleurs du rectangle de chaque carte sur la capture.
 *
 * LE TEST QUI ATTRAPE LE DÉFAUT QU'ON CRAIGNAIT VRAIMENT, et il vaut d'être
 * nommé : [le_portrait_complet_a_plus_de_couleurs_que_le_portrait_appauvri].
 * `avatar_shapes` est indexée par CLÉ DE PIÈCE (`teint-4`), pas par catégorie
 * (`skin`). Un décodeur qui aurait supposé la catégorie compilerait, passerait
 * des tests écrits sur la même supposition, et ne trouverait JAMAIS une forme :
 * tous les avatars tomberaient alors sur les défauts du dessinateur et
 * rendraient la MÊME image qu'un avatar dont aucune pièce n'est plus publiée.
 * Comparer les deux comptes le dit tout seul, sans que personne n'ait à relire
 * la migration.
 */
class CarteDEnfantTest {

    @get:Rule
    val regle = createComposeRule()

    // -------------------------------------------------------- les trois états
    //
    // LES VECTEURS VIENNENT DU pgTAP DU LOT J (`supabase/tests/J1_children_avatar.sql`),
    // caractère pour caractère. `fond-cercles` est absent de la table des formes
    // parce que l'éditrice l'a repassé en brouillon : la base garde le choix et
    // retire la forme.

    private val lina = ProfilEnfant(
        id = "e1",
        prenom = "Lina",
        codeDeNiveau = "ce2",
        etiquetteDeNiveau = mapOf("fr" to "CE2"),
        avatar = ChoixDAvatar(
            skin = "teint-4",
            hair = "cheveux-longs-brun",
            outfit = "tenue-simple",
            accessory = "lunettes",
            background = "fond-cercles",
        ),
        formesDeLAvatar = mapOf(
            "teint-4" to "skin-4",
            "cheveux-longs-brun" to "hair-long-t2",
            "tenue-simple" to "outfit-classique",
            "lunettes" to "acc-lunettes",
        ),
    )

    /** Noé n'a rien composé : `avatar` et `avatar_shapes` sont nuls. */
    private val noe = ProfilEnfant(
        id = "e2",
        prenom = "Noé",
        codeDeNiveau = "cm1",
        etiquetteDeNiveau = mapOf("fr" to "CM1"),
    )

    /**
     * Sacha A composé, mais plus rien de ce qu'il porte n'est publié. Il garde
     * un portrait — appauvri, aux défauts du dessinateur — et pas un rond.
     */
    private val sacha = ProfilEnfant(
        id = "e3",
        prenom = "Sacha",
        codeDeNiveau = "ce2",
        avatar = ChoixDAvatar(skin = "teint-4", background = "fond-cercles"),
        formesDeLAvatar = null,
    )

    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[" + key + "]]"
        override fun containsKey(key: String): Boolean = true
    }

    private fun poser(mode: ModeDeTheme = ModeDeTheme.CLAIR, contenu: @Composable () -> Unit) {
        regle.setContent {
            ThemeOverLearn(mode = mode) {
                CompositionLocalProvider(
                    LocalTextes provides Translator(
                        strings = CorpusQuiRepondATout(),
                        locale = OverlearnLocale.DEFAULT,
                    ),
                ) { contenu() }
            }
        }
    }

    private fun quiJoue(enfants: List<ProfilEnfant>) = poser {
        QuiJoueEcran(
            enfants = enfants,
            langue = "fr",
            onEnfantChoisi = {},
            onEspaceParent = {},
        )
    }

    private fun espaceParent(enfants: List<ProfilEnfant>) = poser {
        EspaceParentEcran(
            compte = EtatDuCompte(nombreDEnfants = enfants.size, peutAjouterUnEnfant = true),
            enfants = enfants,
            langue = "fr",
            onAjouter = {},
            onModifier = {},
            onSupprimer = {},
            onReglages = {},
            onAbonnement = {},
        )
    }

    /**
     * L'avatar d'un enfant, trouvé dans l'arbre NON FUSIONNÉ.
     *
     * `useUnmergedTree` n'est pas une commodité : sur « Qui joue ? » la carte
     * entière est `clickable`, donc Compose fusionne ses descendants en un seul
     * nœud. L'enveloppe de l'avatar existe bien à l'écran, et elle serait
     * introuvable dans l'arbre fusionné.
     */
    private fun avatarDe(enfant: ProfilEnfant): SemanticsNodeInteraction =
        regle.onNodeWithTag(EtiquettesParent.avatarDeLEnfant(enfant.id), useUnmergedTree = true)

    /**
     * LE COMPTE DE COULEURS DISTINCTES DU RECTANGLE D'UN AVATAR.
     *
     * Toutes les couleurs, anticrénelage compris : on ne cherche pas à nommer
     * les pièces, seulement à mesurer la RICHESSE du dessin. C'est précisément
     * ce qu'un écran vide, une roue de chargement et un aplat gris échouent à
     * produire.
     */
    private fun couleursDe(enfant: ProfilEnfant): Int {
        val pixels = avatarDe(enfant).captureToImage().toPixelMap()
        val vues = HashSet<Color>()
        for (y in 0 until pixels.height) {
            for (x in 0 until pixels.width) {
                vues.add(pixels[x, y])
            }
        }
        return vues.size
    }

    // ------------------------------------------- l'avatar est vraiment dessiné

    @Test
    fun sur_qui_joue_le_portrait_est_peint_et_le_rond_ne_l_est_pas() {
        quiJoue(listOf(lina, noe))

        avatarDe(lina).assertIsDisplayed()
        avatarDe(noe).assertIsDisplayed()

        val portrait = couleursDe(lina)
        val rond = couleursDe(noe)

        // LE SEUIL BAS EXISTE POUR UNE RAISON : un écran qui n'aurait rien
        // dessiné, ou qui chargerait encore, rendrait un aplat — une ou deux
        // couleurs. Vingt est très au-dessous de ce qu'un portrait de cinq
        // pièces produit, et très au-dessus de tout ce qu'un aplat peut faire.
        assertTrue(
            "Le portrait de Lina ne peint que $portrait couleurs : il n'est pas dessiné.",
            portrait >= 20,
        )
        // Le rond, lui, est DEUX couleurs et un bord anticrénelé. S'il en
        // peignait vingt, c'est qu'un portrait aurait été dessiné pour un
        // enfant qui n'a rien composé — donc inventé.
        assertTrue(
            "Le rond de Noé peint $rond couleurs : ce n'est plus un rond.",
            rond in 2..12,
        )
        assertTrue(
            "Le portrait ($portrait) doit être bien plus riche que le rond ($rond).",
            portrait > rond * 2,
        )
    }

    @Test
    fun dans_l_espace_parent_les_deux_cartes_montrent_la_meme_chose() {
        // Le même couple, sur l'autre écran : deux formes différentes pour la
        // même carte seraient deux dessinateurs à tenir.
        espaceParent(listOf(lina, noe))

        avatarDe(lina).assertIsDisplayed()
        avatarDe(noe).assertIsDisplayed()

        val portrait = couleursDe(lina)
        val rond = couleursDe(noe)
        assertTrue("Portrait appauvri dans l'espace parent : $portrait couleurs.", portrait >= 20)
        assertTrue("Le rond de Noé peint $rond couleurs.", rond in 2..12)
        assertTrue("$portrait doit dépasser largement $rond.", portrait > rond * 2)
    }

    /**
     * LE TEST QUI ATTRAPE UNE TABLE DES FORMES MAL LUE.
     *
     * Les deux enfants ont un `avatar`. Lina a ses formes, Sacha n'en a plus
     * aucune de publiée. Si le client indexait la table par CATÉGORIE au lieu
     * de la CLÉ DE PIÈCE, il ne trouverait jamais une forme et les deux
     * portraits seraient identiques : même défaut de teint, aucune coiffure,
     * aucune tenue. Ce test échouerait, et c'est tout son objet.
     */
    @Test
    fun le_portrait_complet_a_plus_de_couleurs_que_le_portrait_appauvri() {
        quiJoue(listOf(lina, sacha, noe))

        val complet = couleursDe(lina)
        val appauvri = couleursDe(sacha)
        val rond = couleursDe(noe)

        assertTrue(
            "Le portrait complet ($complet) et le portrait appauvri ($appauvri) peignent " +
                "autant de couleurs : la table des formes n'est pas lue.",
            complet > appauvri,
        )
        // Et l'appauvri reste un PORTRAIT : le dessinateur pose sa tête par
        // défaut. Le confondre avec le rond effacerait le fait que cet enfant a
        // composé quelque chose.
        assertTrue(
            "Le portrait appauvri de Sacha ($appauvri) se confond avec un rond ($rond).",
            appauvri > rond,
        )
    }

    @Test
    fun le_portrait_tient_aussi_en_theme_sombre() {
        // Les couleurs changent, la richesse non : un avatar qui ne se
        // dessinerait qu'en clair passerait toutes les assertions ci-dessus.
        poser(mode = ModeDeTheme.SOMBRE) {
            QuiJoueEcran(
                enfants = listOf(lina, noe),
                langue = "fr",
                onEnfantChoisi = {},
                onEspaceParent = {},
            )
        }

        val portrait = couleursDe(lina)
        val rond = couleursDe(noe)
        assertTrue("En sombre, le portrait ne peint que $portrait couleurs.", portrait >= 20)
        assertTrue("En sombre, le rond peint $rond couleurs.", rond in 2..12)
    }

    // ---------------------------------------------------------- accessibilité

    @Test
    fun l_avatar_n_est_jamais_annonce_deux_fois() {
        // LA DÉCISION : l'avatar est décoratif. Le prénom est écrit à côté et il
        // est lu ; un avatar qui se décrirait « cheveux longs, lunettes » ferait
        // entendre trois choix de style avant chaque prénom, sur un écran dont
        // tout le travail est de faire choisir un prénom.
        quiJoue(listOf(lina, noe))

        for (enfant in listOf(lina, noe)) {
            val noeud = avatarDe(enfant).fetchSemanticsNode()
            assertNotNull(
                "L'avatar de ${enfant.prenom} n'est pas caché du lecteur d'écran.",
                noeud.config.getOrNull(SemanticsProperties.HideFromAccessibility),
            )
            // Et il ne porte aucun texte : rien à lire, donc rien à répéter.
            assertEquals(null, noeud.config.getOrNull(SemanticsProperties.ContentDescription))
            assertEquals(null, noeud.config.getOrNull(SemanticsProperties.Text))
        }

        // Le prénom, lui, reste bien lisible : cacher l'avatar ne doit pas
        // cacher la carte.
        regle.onNodeWithText("Lina").assertIsDisplayed()
        regle.onNodeWithText("Noé").assertIsDisplayed()
    }

    // --------------------------------------------------------- cible tactile

    @Test
    fun la_carte_reste_au_dessus_de_la_cible_tactile() {
        // L'avatar fait grandir la carte ; il ne doit pas la faire RÉTRÉCIR, et
        // la carte de « Qui joue ? » est touchable. `CiblesTactilesTest` tient
        // la règle sur les écrans de l'enfant ; on la tient ici sur les cartes.
        quiJoue(listOf(lina, noe))

        for (enfant in listOf(lina, noe)) {
            val carte = regle.onNodeWithTag(EtiquettesParent.enfant(enfant.id))
                .fetchSemanticsNode()
            val hauteur = with(regle.density) { carte.size.height.toDp() }
            assertTrue(
                "La carte de ${enfant.prenom} mesure $hauteur de haut.",
                hauteur >= fr.overlearn.designtokens.OverLearnSize.touchTarget,
            )
        }
    }
}
