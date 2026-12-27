package fr.overlearn.app

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.assertHeightIsAtLeast
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.assertIsNotSelected
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.enfant.EtiquettesEnfant
import fr.overlearn.app.ui.enfant.ReglagesEnfantEcran
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.CranDeConfort
import fr.overlearn.core.enfant.EtatDeLaVoix
import fr.overlearn.core.enfant.PoliceDeLecture
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import fr.overlearn.designtokens.OverLearnSize
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * « MON CONFORT DE LECTURE » SUR UN VRAI APPAREIL.
 *
 * CE QUE CES ÉPREUVES DÉFENDENT, et aucune ne se prouve en JVM :
 *
 * 1. **L'APERÇU SUIT VRAIMENT LE RÉGLAGE.** C'est l'épreuve qui compte, et elle
 *    MESURE : la hauteur du nœud de la phrase d'exemple, telle que la
 *    composition l'a disposée, doit GRANDIR quand l'interligne grandit, et
 *    quand la taille grandit. L'arithmétique est prouvée en JVM
 *    (`ReglagesDeLEnfantTest`) et le branchement par une barrière
 *    (`check-android-apercu.mjs`) ; que des pixels bougent, non — cela demande
 *    un appareil, et c'est précisément ce qu'un enfant voit.
 * 2. **L'ÉCRAN TIENT À SON PROPRE RÉGLAGE MAXIMUM.** Un écran de taille de
 *    texte qui déborde dès la plus grande taille est l'erreur classique de cet
 *    écran-là : la sortie doit rester atteignable au plus gros réglage que
 *    l'écran propose lui-même.
 * 3. **L'ÉTAT CHOISI NE TIENT PAS À LA COULEUR.** `assertIsSelected` lit le
 *    même état que TalkBack annonce : si le choix ne tenait qu'à un aplat, cette
 *    assertion échouerait, et un enfant daltonien ne verrait rien.
 * 4. **SANS VOIX, PAS DE VITESSE À RÉGLER**, et l'écran dit pourquoi.
 * 5. **CHAQUE GESTE PART AVEC SON CRAN** : un bouton qui règle le mauvais champ
 *    ne se voit pas en relisant un diff.
 *
 * CE QU'ELLES NE COUVRENT PAS : le rendu clair/sombre et l'annonce réelle de
 * TalkBack. Les deux demandent un œil et une oreille ; ils sont nommés dans la
 * PR du lot, écran par écran, pour la session qui prendra les captures.
 *
 * LES CIBLES DE 44 DP sont mesurées ici, par ÉTIQUETTE, et non par le balayage
 * de `CiblesTactilesTest`. Raison : la phrase d'exemple est rendue mot à mot
 * pour qu'un mot puisse être écouté, et un mot court (« de », « la ») est plus
 * étroit que 44 dp. Ce n'est pas un défaut — WCAG 2.5.8 excepte explicitement
 * une cible posée DANS une phrase, et élargir chaque mot détruirait le texte.
 * Ce sont donc les CONTRÔLES qui sont mesurés, un par un et nommés.
 *
 * JUnit 4 : le lanceur d'AndroidX en est un (ADR 0073).
 */
class ReglagesEnfantEcranTest {
    @get:Rule val regle = createComposeRule()

    /**
     * UNE PHRASE RÉELLE POUR L'EXEMPLE, et des clés brutes pour le reste.
     *
     * L'exemple doit être une vraie phrase : c'est sa MISE EN PAGE qu'on
     * mesure, et `[[child.settings.sample]]` est un seul mot — il ne passerait
     * jamais à la ligne, donc la mesure ne dirait presque rien. Les autres clés
     * restent brutes, pour qu'aucune épreuve n'affirme quoi que ce soit sur un
     * texte qu'Aïda peut changer.
     */
    private class CorpusAvecUnExemple : Map<String, String> by emptyMap() {
        override fun get(key: String): String =
            if (key == "child.settings.sample") EXEMPLE else "[[" + key + "]]"

        override fun containsKey(key: String): Boolean = true

        companion object {
            const val EXEMPLE: String =
                "Samedi matin, Lina part faire les courses avec trente euros. " +
                    "Elle doit acheter de quoi preparer les repas de la semaine " +
                    "sans depasser son budget."
        }
    }

    private fun poser(contenu: @Composable () -> Unit) {
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(
                    LocalTextes provides Translator(
                        strings = CorpusAvecUnExemple(),
                        locale = OverlearnLocale.DEFAULT,
                    ),
                ) { contenu() }
            }
        }
    }

    /** L'écran, avec un confort qu'un test peut faire bouger sous lui. */
    private fun poserLEcran(
        confortInitial: ConfortDeLecture = ConfortDeLecture.DEFAUT,
        voix: EtatDeLaVoix = EtatDeLaVoix(disponible = true),
        theme: ModeDeTheme = ModeDeTheme.AUTOMATIQUE,
        onTheme: (ModeDeTheme) -> Unit = {},
        onCran: (CranDeConfort, Double) -> Unit = { _, _ -> },
        onPolice: (PoliceDeLecture) -> Unit = {},
        onFermer: () -> Unit = {},
    ) {
        poser {
            ReglagesEnfantEcran(
                confort = confortInitial,
                theme = theme,
                voix = voix,
                cleDErreur = null,
                onTheme = onTheme,
                onCran = onCran,
                onPolice = onPolice,
                onMot = {},
                onEcouter = {},
                onArreterLaVoix = {},
                onFermer = onFermer,
            )
        }
    }

    /** La hauteur, en pixels, du nœud de la phrase d'exemple. */
    private fun hauteurDeLApercu(): Int =
        regle.onNodeWithTag(EtiquettesEnfant.CONFORT_APERCU).fetchSemanticsNode().size.height

    // -----------------------------------------------------------------------
    // 1. L'APERÇU SUIT LE RÉGLAGE — MESURÉ
    // -----------------------------------------------------------------------

    /**
     * L'ÉPREUVE CENTRALE DE CET ÉCRAN.
     *
     * Deux compositions, le même texte, deux interlignes : la seconde doit être
     * PLUS HAUTE. Un aperçu rendu avec un style figé — la faute la plus facile
     * à commettre — rendrait les deux hauteurs égales et ferait tomber ceci.
     */
    @Test
    fun l_apercu_grandit_quand_l_interligne_grandit() {
        var confort by mutableStateOf(ConfortDeLecture(interligne = 1.4))
        poser {
            ReglagesEnfantEcran(
                confort = confort,
                theme = ModeDeTheme.CLAIR,
                voix = EtatDeLaVoix(disponible = true),
                cleDErreur = null,
                onTheme = {},
                onCran = { _, _ -> },
                onPolice = {},
                onMot = {},
                onEcouter = {},
                onArreterLaVoix = {},
                onFermer = {},
            )
        }
        regle.waitForIdle()
        val serre = hauteurDeLApercu()

        confort = ConfortDeLecture(interligne = 2.6)
        regle.waitForIdle()
        val large = hauteurDeLApercu()

        assertTrue(
            "L'aperçu doit GRANDIR quand l'interligne passe de 1,4 à 2,6 : " +
                serre + " px puis " + large + " px. Égales, c'est un aperçu qui ne " +
                "suit pas — l'enfant croit avoir réglé quelque chose.",
            large > serre,
        )
    }

    @Test
    fun l_apercu_grandit_quand_le_texte_grandit() {
        var confort by mutableStateOf(ConfortDeLecture(taille = ConfortDeLecture.TAILLES.first()))
        poser {
            ReglagesEnfantEcran(
                confort = confort,
                theme = ModeDeTheme.CLAIR,
                voix = EtatDeLaVoix(disponible = true),
                cleDErreur = null,
                onTheme = {},
                onCran = { _, _ -> },
                onPolice = {},
                onMot = {},
                onEcouter = {},
                onArreterLaVoix = {},
                onFermer = {},
            )
        }
        regle.waitForIdle()
        val petit = hauteurDeLApercu()

        confort = ConfortDeLecture(taille = ConfortDeLecture.TAILLES.last())
        regle.waitForIdle()
        val grand = hauteurDeLApercu()

        assertTrue(
            "L'aperçu doit grandir du plus petit cran au plus grand : " +
                petit + " px puis " + grand + " px.",
            grand > petit,
        )
    }

    // -----------------------------------------------------------------------
    // 2. L'ÉCRAN TIENT À SON PROPRE RÉGLAGE MAXIMUM
    // -----------------------------------------------------------------------

    /**
     * AU PLUS GROS RÉGLAGE QUE CET ÉCRAN PROPOSE, LA SORTIE RESTE ATTEIGNABLE.
     *
     * C'est l'erreur classique d'un écran de taille de texte : il déborde dès
     * qu'on choisit la plus grande taille, et l'enfant se retrouve enfermé. Les
     * bornes employées ici sont celles de `set_reading_preferences` (taille 1,6
     * et interligne 2,6) — les plus grandes que la base retiendra.
     *
     * `CadreDEcran` pose l'action HORS de la colonne qui défile : c'est cette
     * décision que l'épreuve garde.
     */
    @Test
    fun au_plus_gros_reglage_la_sortie_reste_atteignable() {
        poserLEcran(confortInitial = ConfortDeLecture(taille = 1.6, interligne = 2.6))
        regle.onNodeWithTag(EtiquettesEnfant.CONFORT_FERMER)
            .assertIsDisplayed()
            .assertHeightIsAtLeast(OverLearnSize.touchTarget)
        regle.onNodeWithTag(EtiquettesEnfant.CONFORT_APERCU).performScrollTo().assertIsDisplayed()
    }

    /** Chaque CONTRÔLE fait au moins la cible de la charte. Les mots de la
     *  phrase d'exemple en sont exceptés : voir l'en-tête de la classe. */
    @Test
    fun les_controles_font_la_cible_de_la_charte() {
        poserLEcran()
        val etiquettes = buildList {
            add(EtiquettesEnfant.CONFORT_FERMER)
            add(EtiquettesEnfant.CONFORT_VOIX)
            ModeDeTheme.entries.forEach { add(EtiquettesEnfant.confortTheme(it)) }
            PoliceDeLecture.entries.forEach { add(EtiquettesEnfant.confortPolice(it)) }
            CranDeConfort.offerts(voixDisponible = true).forEach {
                add(EtiquettesEnfant.cranMoins(it))
                add(EtiquettesEnfant.cranPlus(it))
            }
        }
        etiquettes.forEach { etiquette ->
            regle.onNodeWithTag(etiquette).assertHeightIsAtLeast(OverLearnSize.touchTarget)
        }
    }

    // -----------------------------------------------------------------------
    // 3. L'ÉTAT CHOISI NE TIENT PAS À LA COULEUR
    // -----------------------------------------------------------------------

    /**
     * `assertIsSelected` LIT CE QUE TALKBACK ANNONCE. Un choix qui ne tiendrait
     * qu'à un aplat de couleur n'aurait pas cet état : l'épreuve tomberait, et
     * un enfant daltonien ne verrait pas lequel est actif.
     */
    @Test
    fun le_theme_en_place_s_annonce_comme_choisi() {
        poserLEcran(theme = ModeDeTheme.SOMBRE)
        regle.onNodeWithTag(EtiquettesEnfant.confortTheme(ModeDeTheme.SOMBRE)).assertIsSelected()
        regle.onNodeWithTag(EtiquettesEnfant.confortTheme(ModeDeTheme.CLAIR)).assertIsNotSelected()
        regle.onNodeWithTag(EtiquettesEnfant.confortTheme(ModeDeTheme.AUTOMATIQUE))
            .assertIsNotSelected()
    }

    @Test
    fun la_police_en_place_s_annonce_comme_choisie() {
        poserLEcran(confortInitial = ConfortDeLecture(police = PoliceDeLecture.OPENDYSLEXIC))
        regle.onNodeWithTag(EtiquettesEnfant.confortPolice(PoliceDeLecture.OPENDYSLEXIC))
            .assertIsSelected()
        regle.onNodeWithTag(EtiquettesEnfant.confortPolice(PoliceDeLecture.LEXEND))
            .assertIsNotSelected()
    }

    @Test
    fun choisir_un_theme_le_demande() {
        var choisi: ModeDeTheme? = null
        poserLEcran(theme = ModeDeTheme.CLAIR, onTheme = { choisi = it })
        regle.onNodeWithTag(EtiquettesEnfant.confortTheme(ModeDeTheme.SOMBRE)).performClick()
        assertEquals(ModeDeTheme.SOMBRE, choisi)
    }

    @Test
    fun choisir_une_police_la_demande() {
        var choisie: PoliceDeLecture? = null
        poserLEcran(onPolice = { choisie = it })
        regle.onNodeWithTag(EtiquettesEnfant.confortPolice(PoliceDeLecture.ATKINSON))
            .performScrollTo().performClick()
        assertEquals(PoliceDeLecture.ATKINSON, choisie)
    }

    // -----------------------------------------------------------------------
    // 4. SANS VOIX, PAS DE VITESSE
    // -----------------------------------------------------------------------

    /**
     * UN APPAREIL SANS MOTEUR VOCAL N'OFFRE PAS LA VITESSE, ET LE DIT.
     *
     * Régler la vitesse d'une voix muette fait croire à une application cassée.
     * Et un réglage qui disparaît sans un mot fait chercher — d'où la phrase.
     */
    @Test
    fun sans_voix_ni_cran_de_vitesse_ni_bouton_ecouter() {
        poserLEcran(voix = EtatDeLaVoix(disponible = false))
        regle.onNodeWithTag(EtiquettesEnfant.cranMoins(CranDeConfort.VITESSE)).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesEnfant.cranPlus(CranDeConfort.VITESSE)).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesEnfant.CONFORT_VOIX).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesEnfant.CONFORT_VOIX_ABSENTE)
            .performScrollTo().assertIsDisplayed()
        // Le reste de l'écran ne dépend pas de la voix.
        regle.onNodeWithTag(EtiquettesEnfant.cranPlus(CranDeConfort.TAILLE))
            .performScrollTo().assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.CONFORT_APERCU).performScrollTo().assertIsDisplayed()
    }

    @Test
    fun avec_une_voix_la_vitesse_se_regle_et_l_exemple_s_ecoute() {
        poserLEcran(voix = EtatDeLaVoix(disponible = true))
        regle.onNodeWithTag(EtiquettesEnfant.cranPlus(CranDeConfort.VITESSE))
            .performScrollTo().assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.CONFORT_VOIX).performScrollTo().assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.CONFORT_VOIX_ABSENTE).assertDoesNotExist()
    }

    // -----------------------------------------------------------------------
    // 5. CHAQUE GESTE PART AVEC SON CRAN
    // -----------------------------------------------------------------------

    /**
     * UN BOUTON QUI RÈGLE LE MAUVAIS CHAMP NE SE VOIT PAS EN RELISANT UN DIFF :
     * les quatre rangées sont dessinées par la même fonction, et seul le cran
     * qu'elle porte les distingue.
     */
    @Test
    fun chaque_cran_envoie_son_nom_et_son_sens() {
        val gestes = mutableListOf<Pair<CranDeConfort, Double>>()
        poserLEcran(onCran = { cran, pas -> gestes += cran to pas })
        CranDeConfort.offerts(voixDisponible = true).forEach { cran ->
            regle.onNodeWithTag(EtiquettesEnfant.cranMoins(cran)).performClick()
            regle.onNodeWithTag(EtiquettesEnfant.cranPlus(cran)).performClick()
        }
        assertEquals(
            CranDeConfort.offerts(voixDisponible = true).flatMap {
                listOf(it to -1.0, it to 1.0)
            },
            gestes.toList(),
        )
    }

    @Test
    fun la_sortie_ramene_a_l_accueil() {
        var ferme = false
        poserLEcran(onFermer = { ferme = true })
        regle.onNodeWithTag(EtiquettesEnfant.CONFORT_FERMER).performClick()
        assertTrue(ferme)
    }
}
