package fr.overlearn.app

import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.enfant.CoursEcran
import fr.overlearn.app.ui.enfant.EtatDIllustration
import fr.overlearn.app.ui.enfant.EtatDeLecture
import fr.overlearn.app.ui.enfant.EtiquettesEnfant
import fr.overlearn.app.ui.enfant.LecteurEcran
import fr.overlearn.app.ui.enfant.ReglagesDeLectureEcran
import fr.overlearn.app.ui.enfant.RessourceOuverte
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.EntreeDeBibliotheque
import fr.overlearn.core.enfant.IllustrationDeRessource
import fr.overlearn.core.enfant.PageDeRessource
import fr.overlearn.core.enfant.PoliceDeLecture
import fr.overlearn.core.enfant.TypeDeRessource
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import java.util.Base64
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

/**
 * LA LECTURE, SUR UN VRAI APPAREIL.
 *
 * Ces tests défendent ce que seule la composition peut trahir :
 *
 * 1. LA COUPURE DE PARAGRAPHE. Le texte est rendu mot à mot pour qu'un mot
 *    puisse être touché ; une rangée qui passe à la ligne ne sait pas lire un
 *    `\n`, et sans élément de coupure « longtemps. » et « Au rayon » se
 *    touchent. Relevé en recette iOS le 2026-12-09 ; le test compte les
 *    coupures, donc la régression se voit sans relire une capture.
 * 2. LE VIDE NE S'ANNONCE QU'APRÈS LECTURE de la bibliothèque : « rien pour ton
 *    niveau » pendant un chargement serait un mensonge une seconde sur deux.
 * 3. L'AVANCEMENT DIT VRAI — terminé, commencé, pas commencé.
 * 4. LES BOUTONS DE PAGE suivent les bornes de la ressource.
 * 5. LE BOUTON DE POLICE DYS ANNONCE SON EFFET, et il change quand la police
 *    change.
 *
 * JUnit 4 : le lanceur d'AndroidX en est un (ADR 0073).
 */
class LecteurEcranTest {
    @get:Rule val regle = createComposeRule()

    /** Rend chaque clé telle quelle, pour qu'un test n'affirme rien sur un texte. */
    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[" + key + "]]"
        override fun containsKey(key: String): Boolean = true
    }

    private fun poser(contenu: @androidx.compose.runtime.Composable () -> Unit) {
        regle.setContent {
            ThemeOverLearn(mode = ModeDeTheme.CLAIR) {
                CompositionLocalProvider(
                    LocalTextes provides Translator(
                        strings = CorpusQuiRepondATout(),
                        locale = OverlearnLocale.DEFAULT,
                    ),
                ) { contenu() }
            }
        }
    }

    private fun entree(
        id: String = "r1",
        type: TypeDeRessource = TypeDeRessource.TEXTE,
        pagesEnTout: Int = 3,
        pagesLues: Int = 0,
        dernierePage: Int = 1,
        terminee: Boolean = false,
    ) = EntreeDeBibliotheque(
        idDeLaRessource = id,
        type = type,
        slug = "au-marche",
        titre = "Au marché",
        resume = "Lina fait les courses.",
        codeDeMatiere = "francais",
        codeDeNiveau = "4e",
        pagesEnTout = pagesEnTout,
        pagesLues = pagesLues,
        dernierePage = dernierePage,
        terminee = terminee,
    )

    // ------------------------------------------------------- la coupure

    @Test
    fun deuxParagraphesNeSeTouchentPas() {
        val corps = "Lina attend depuis longtemps.\n\nAu rayon des pâtes, elle hésite."
        poser {
            LecteurEcran(
                etat = EtatDeLecture(
                    bibliothequeLue = true,
                    ouverte = RessourceOuverte(
                        entree = entree(),
                        pages = listOf(PageDeRessource(null, corps, null)),
                        page = 1,
                    ),
                ),
                onPagePrecedente = {},
                onPageSuivante = {},
                onMot = {},
                onReglages = {},
                onFermer = {},
            )
        }

        // Une coupure, et une seule : celle du `\n\n`.
        assertEquals(1, regle.onAllNodesWithTag(EtiquettesEnfant.LECTURE_COUPURE).fetchSemanticsNodes().size)
        // Et les deux mots qui se recollaient sont bien DEUX nœuds distincts.
        regle.onNodeWithText("longtemps.").assertIsDisplayed()
        regle.onNodeWithText("Au").assertIsDisplayed()
    }

    @Test
    fun unCorpsDUnSeulParagrapheNAPasDeCoupure() {
        poser {
            LecteurEcran(
                etat = EtatDeLecture(
                    bibliothequeLue = true,
                    ouverte = RessourceOuverte(
                        entree = entree(),
                        pages = listOf(PageDeRessource(null, "Trois mots ici.", null)),
                        page = 1,
                    ),
                ),
                onPagePrecedente = {},
                onPageSuivante = {},
                onMot = {},
                onReglages = {},
                onFermer = {},
            )
        }
        assertEquals(0, regle.onAllNodesWithTag(EtiquettesEnfant.LECTURE_COUPURE).fetchSemanticsNodes().size)
    }

    // --------------------------------------------------------- les pages

    @Test
    fun laDernierePageNePropsePlusDeSuivante() {
        poser {
            LecteurEcran(
                etat = EtatDeLecture(
                    bibliothequeLue = true,
                    ouverte = RessourceOuverte(
                        entree = entree(pagesEnTout = 2),
                        pages = listOf(
                            PageDeRessource(null, "Un.", null),
                            PageDeRessource(null, "Deux.", null),
                        ),
                        page = 2,
                    ),
                ),
                onPagePrecedente = {},
                onPageSuivante = {},
                onMot = {},
                onReglages = {},
                onFermer = {},
            )
        }
        regle.onNodeWithTag(EtiquettesEnfant.LECTURE_SUIVANTE).assertIsNotEnabled()
        regle.onNodeWithTag(EtiquettesEnfant.LECTURE_PRECEDENTE).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.LECTURE_FIN).assertIsDisplayed()
    }

    @Test
    fun lePremierePageNaPasDePrecedente() {
        var suivantes = 0
        poser {
            LecteurEcran(
                etat = EtatDeLecture(
                    bibliothequeLue = true,
                    ouverte = RessourceOuverte(
                        entree = entree(pagesEnTout = 2),
                        pages = listOf(
                            PageDeRessource(null, "Un.", null),
                            PageDeRessource(null, "Deux.", null),
                        ),
                        page = 1,
                    ),
                ),
                onPagePrecedente = {},
                onPageSuivante = { suivantes += 1 },
                onMot = {},
                onReglages = {},
                onFermer = {},
            )
        }
        assertEquals(
            0,
            regle.onAllNodesWithTag(EtiquettesEnfant.LECTURE_PRECEDENTE).fetchSemanticsNodes().size,
        )
        regle.onNodeWithTag(EtiquettesEnfant.LECTURE_SUIVANTE).performClick()
        assertEquals(1, suivantes)
    }

    @Test
    fun uneLeconMontreLEtiquetteDeSaSection() {
        poser {
            LecteurEcran(
                etat = EtatDeLecture(
                    bibliothequeLue = true,
                    ouverte = RessourceOuverte(
                        entree = entree(type = TypeDeRessource.LECON),
                        pages = listOf(PageDeRessource("La notion", "Un texte.", "notion")),
                        page = 1,
                    ),
                ),
                onPagePrecedente = {},
                onPageSuivante = {},
                onMot = {},
                onReglages = {},
                onFermer = {},
            )
        }
        regle.onNodeWithTag(EtiquettesEnfant.LECTURE_SECTION).assertIsDisplayed()
        regle.onNodeWithText("[[lesson.kind.notion]]").assertIsDisplayed()
    }

    @Test
    fun unTexteSansGenreNaPasDEtiquetteDeSection() {
        poser {
            LecteurEcran(
                etat = EtatDeLecture(
                    bibliothequeLue = true,
                    ouverte = RessourceOuverte(
                        entree = entree(),
                        pages = listOf(PageDeRessource(null, "Un texte.", null)),
                        page = 1,
                    ),
                ),
                onPagePrecedente = {},
                onPageSuivante = {},
                onMot = {},
                onReglages = {},
                onFermer = {},
            )
        }
        assertEquals(
            0,
            regle.onAllNodesWithTag(EtiquettesEnfant.LECTURE_SECTION).fetchSemanticsNodes().size,
        )
    }

    // --------------------------------------------------- la bibliothèque

    @Test
    fun leVideNeSAnnoncePasAvantDAvoirLu() {
        poser {
            CoursEcran(
                etat = EtatDeLecture(bibliothequeLue = false),
                nomDeMatiere = { "Français" },
                matieres = listOf("francais"),
                onFiltrer = { _, _ -> },
                onOuvrir = {},
                onFermer = {},
            )
        }
        regle.onNodeWithTag(EtiquettesEnfant.CHARGEMENT).assertIsDisplayed()
        assertEquals(
            0,
            regle.onAllNodesWithTag(EtiquettesEnfant.COURS_VIDE).fetchSemanticsNodes().size,
        )
    }

    @Test
    fun uneBibliothequeLueEtVideLeDit() {
        poser {
            CoursEcran(
                etat = EtatDeLecture(bibliothequeLue = true),
                nomDeMatiere = { "Français" },
                matieres = emptyList(),
                onFiltrer = { _, _ -> },
                onOuvrir = {},
                onFermer = {},
            )
        }
        regle.onNodeWithTag(EtiquettesEnfant.COURS_VIDE).assertIsDisplayed()
    }

    @Test
    fun unFiltreDeTypePasseALaBase() {
        var demande: Pair<TypeDeRessource?, String?>? = null
        poser {
            CoursEcran(
                etat = EtatDeLecture(bibliothequeLue = true, entrees = listOf(entree())),
                nomDeMatiere = { "Français" },
                matieres = listOf("francais"),
                onFiltrer = { type, matiere -> demande = type to matiere },
                onOuvrir = {},
                onFermer = {},
            )
        }
        regle.onNodeWithTag(EtiquettesEnfant.COURS_FILTRE_LECONS).performClick()
        assertEquals(TypeDeRessource.LECON to null, demande)
    }

    @Test
    fun uneRessourceSOuvreParSaCarte() {
        var ouverte: String? = null
        val uneEntree = entree()
        poser {
            CoursEcran(
                etat = EtatDeLecture(bibliothequeLue = true, entrees = listOf(uneEntree)),
                nomDeMatiere = { "Français" },
                matieres = listOf("francais"),
                onFiltrer = { _, _ -> },
                onOuvrir = { ouverte = it.id },
                onFermer = {},
            )
        }
        regle.onNodeWithTag(EtiquettesEnfant.ressource(uneEntree.id)).performClick()
        assertEquals("text:r1", ouverte)
    }

    @Test
    fun unAvancementAZeroNeDitPasZero() {
        poser {
            CoursEcran(
                etat = EtatDeLecture(bibliothequeLue = true, entrees = listOf(entree(pagesLues = 0))),
                nomDeMatiere = { "Français" },
                matieres = emptyList(),
                onFiltrer = { _, _ -> },
                onOuvrir = {},
                onFermer = {},
            )
        }
        regle.onNodeWithText("[[courses.progress.none]]").assertIsDisplayed()
    }

    @Test
    fun uneRessourceTermineeLeDit() {
        poser {
            CoursEcran(
                etat = EtatDeLecture(
                    bibliothequeLue = true,
                    entrees = listOf(entree(pagesLues = 3, terminee = true)),
                ),
                nomDeMatiere = { "Français" },
                matieres = emptyList(),
                onFiltrer = { _, _ -> },
                onOuvrir = {},
                onFermer = {},
            )
        }
        regle.onNodeWithText("[[courses.completed]]").assertIsDisplayed()
    }

    @Test
    fun laBandeDeRepriseNApparaitQueSiLaBaseEnDonne() {
        poser {
            CoursEcran(
                etat = EtatDeLecture(bibliothequeLue = true, entrees = listOf(entree())),
                nomDeMatiere = { "Français" },
                matieres = emptyList(),
                onFiltrer = { _, _ -> },
                onOuvrir = {},
                onFermer = {},
            )
        }
        assertEquals(
            0,
            regle.onAllNodesWithTag(EtiquettesEnfant.ACCUEIL_REPRENDRE).fetchSemanticsNodes().size,
        )
    }

    // ------------------------------------------------------- le confort

    @Test
    fun leBoutonDePoliceAnnonceSonEffet() {
        poser {
            ReglagesDeLectureEcran(
                confort = ConfortDeLecture.DEFAUT,
                onPlusGrand = {},
                onPlusPetit = {},
                onInterligne = {},
                onLettres = {},
                onPoliceDys = {},
                onFermer = {},
            )
        }
        regle.onNodeWithText("[[reading.font.dys]]").assertIsDisplayed()
    }

    @Test
    fun avecLaPoliceDysLeBoutonProposeDEnSortir() {
        poser {
            ReglagesDeLectureEcran(
                confort = ConfortDeLecture.DEFAUT.copy(police = PoliceDeLecture.DYS),
                onPlusGrand = {},
                onPlusPetit = {},
                onInterligne = {},
                onLettres = {},
                onPoliceDys = {},
                onFermer = {},
            )
        }
        regle.onNodeWithText("[[reading.font.dys.off]]").assertIsDisplayed()
        regle.onNodeWithText("[[reading.font.opendyslexic]]").assertIsDisplayed()
    }

    @Test
    fun unCranDInterligneNeFixeAucuneValeur() {
        var pas: Double? = null
        poser {
            ReglagesDeLectureEcran(
                confort = ConfortDeLecture.DEFAUT,
                onPlusGrand = {},
                onPlusPetit = {},
                onInterligne = { pas = it },
                onLettres = {},
                onPoliceDys = {},
                onFermer = {},
            )
        }
        regle.onNodeWithTag(EtiquettesEnfant.REGLAGE_INTERLIGNE_PLUS).performClick()
        // Un CRAN, pas une valeur : la base dira ce qu'elle retient.
        assertEquals(1.0, pas)
    }

    // ------------------------------------------------ l'illustration (lot L)

    /**
     * UNE VRAIE IMAGE, PAS UN TABLEAU D'OCTETS AU HASARD.
     *
     * Douze pixels sur huit, en damier : `BitmapFactory` la décode vraiment, et
     * elle n'est pas un aplat — une capture d'écran la montre. Un tableau
     * arbitraire ne se décoderait pas, et le test passerait alors au vert en
     * prouvant le contraire de ce qu'il annonce.
     */
    private val imageDeDouzePixels: ByteArray = Base64.getDecoder().decode(
        "iVBORw0KGgoAAAANSUhEUgAAAAwAAAAICAIAAABChommAAAAIUlEQVR42mO4M00Z" +
            "gmzcDkMQpggDUYrwyMFFiFM0CN0EADCpiOEznZ2sAAAAAElFTkSuQmCC",
    )

    private val corpsLisible = "Lina attend devant l'etal."

    /** Le lecteur, avec l'état d'illustration que l'épreuve veut éprouver. */
    private fun poserLeLecteur(
        illustration: IllustrationDeRessource?,
        image: EtatDIllustration,
    ) {
        poser {
            LecteurEcran(
                etat = EtatDeLecture(
                    bibliothequeLue = true,
                    ouverte = RessourceOuverte(
                        entree = entree(),
                        pages = listOf(PageDeRessource(null, corpsLisible, null)),
                        page = 1,
                        illustration = illustration,
                        image = image,
                    ),
                ),
                onPagePrecedente = {},
                onPageSuivante = {},
                onMot = {},
                onReglages = {},
                onFermer = {},
            )
        }
    }

    private val illustrationDecrite = IllustrationDeRessource(
        chemin = "h1/marche.jpg",
        texteDeRemplacement = "Un etal de legumes sur un marche",
    )

    /**
     * CHAQUE ÉPREUVE EXIGE AUSSI QUE LE TEXTE SOIT LÀ.
     *
     * Sans cela, un écran entièrement vide passerait les six épreuves
     * ci-dessous : « pas d'illustration » et « rien du tout » se ressemblent
     * trop pour qu'on s'en remette à l'absence seule. C'est le piège du
     * 2026-12-09 — un test d'interface doit exiger ce qu'il prétend montrer.
     */
    private fun leTexteEstLisible() {
        regle.onNodeWithTag(EtiquettesEnfant.LECTURE_TEXTE).assertIsDisplayed()
        regle.onNodeWithText("Lina").assertIsDisplayed()
    }

    private fun aucuneIllustrationNiAttente() {
        assertEquals(
            0,
            regle.onAllNodesWithTag(EtiquettesEnfant.LECTURE_ILLUSTRATION)
                .fetchSemanticsNodes().size,
        )
        assertEquals(
            0,
            regle.onAllNodesWithTag(EtiquettesEnfant.LECTURE_ILLUSTRATION_ATTENTE)
                .fetchSemanticsNodes().size,
        )
    }

    @Test
    fun uneIllustrationAfficheePorteLaDescriptionDeLaBase() {
        poserLeLecteur(illustrationDecrite, EtatDIllustration.Affichee(imageDeDouzePixels))

        regle.onNodeWithTag(EtiquettesEnfant.LECTURE_ILLUSTRATION)
            .assertIsDisplayed()
            // LA DESCRIPTION VIENT DE LA BASE, et c'est elle que TalkBack lit.
            .assert(hasContentDescription("Un etal de legumes sur un marche"))
        leTexteEstLisible()
    }

    /**
     * SANS DESCRIPTION, L'IMAGE RESTE AFFICHÉE MAIS DEVIENT MUETTE.
     *
     * Elle n'est pas retirée de l'écran — un enfant qui voit doit la voir —,
     * mais elle sort de l'arbre d'accessibilité : mieux vaut le silence que
     * « h1/marche.jpg » lu à voix haute.
     */
    @Test
    fun uneIllustrationSansDescriptionSeTaitPourTalkBack() {
        poserLeLecteur(
            illustrationDecrite.copy(texteDeRemplacement = ""),
            EtatDIllustration.Affichee(imageDeDouzePixels),
        )

        regle.onNodeWithTag(EtiquettesEnfant.LECTURE_ILLUSTRATION)
            .assertIsDisplayed()
            .assert(SemanticsMatcher.keyNotDefined(SemanticsProperties.ContentDescription))
        leTexteEstLisible()
    }

    /**
     * PENDANT LE CHARGEMENT : UNE ATTENTE, ET LE TEXTE DÉJÀ LISIBLE.
     *
     * L'image ne retient pas la lecture — c'est tout l'intérêt de charger
     * l'illustration APRÈS la fiche, hors de l'appel qui pose l'erreur.
     */
    @Test
    fun leChargementMontreUneAttenteEtLaisseLireLeTexte() {
        poserLeLecteur(illustrationDecrite, EtatDIllustration.Chargement)

        regle.onNodeWithTag(EtiquettesEnfant.LECTURE_ILLUSTRATION_ATTENTE).assertIsDisplayed()
        assertEquals(
            0,
            regle.onAllNodesWithTag(EtiquettesEnfant.LECTURE_ILLUSTRATION)
                .fetchSemanticsNodes().size,
        )
        leTexteEstLisible()
    }

    /**
     * L'ÉPREUVE CENTRALE DU LOT : UN ÉCHEC SE REND COMME UNE ABSENCE.
     *
     * Ni image, ni roue, ni BANDEAU D'ERREUR. Un enfant à qui l'on dirait
     * « quelque chose n'a pas fonctionné » croirait avoir cassé le texte qui
     * est pourtant là devant lui. C'est la décision prise sur iOS, et les deux
     * clients doivent se comporter pareil.
     */
    @Test
    fun unEchecDIllustrationSeRendCommeUneAbsence() {
        poserLeLecteur(illustrationDecrite, EtatDIllustration.Echec)

        aucuneIllustrationNiAttente()
        assertEquals(
            "un echec d'image ne pose AUCUN message d'erreur",
            0,
            regle.onAllNodesWithTag(EtiquettesEnfant.ERREUR).fetchSemanticsNodes().size,
        )
        leTexteEstLisible()
    }

    /** LE CAS COURANT : pas d'illustration, et aucune place réservée. */
    @Test
    fun uneRessourceSansIllustrationNeReserveAucunePlace() {
        poserLeLecteur(null, EtatDIllustration.Aucune)

        aucuneIllustrationNiAttente()
        leTexteEstLisible()
    }

    /**
     * DES OCTETS ILLISIBLES SE RENDENT COMME UNE ABSENCE, EUX AUSSI.
     *
     * Un fichier tronqué, un format qu'Android ne décode pas, ou une page
     * d'erreur renvoyée par le stockage : `BitmapFactory` rend `null` sans
     * lever. Sans ce chemin, l'écran garderait un cadre vide à la place du
     * dessin — un défaut qui ne se voit QUE sur un appareil, d'où ce test ici
     * et non dans `:core`.
     */
    @Test
    fun desOctetsIllisiblesSeRendentCommeUneAbsence() {
        poserLeLecteur(
            illustrationDecrite,
            EtatDIllustration.Affichee(byteArrayOf(0x4E, 0x4F, 0x4E)),
        )

        aucuneIllustrationNiAttente()
        assertEquals(
            0,
            regle.onAllNodesWithTag(EtiquettesEnfant.ERREUR).fetchSemanticsNodes().size,
        )
        leTexteEstLisible()
    }
}

