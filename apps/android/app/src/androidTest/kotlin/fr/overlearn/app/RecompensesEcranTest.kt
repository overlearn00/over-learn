package fr.overlearn.app

import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.LocalTextes
import fr.overlearn.app.ui.enfant.AccueilEnfantEcran
import fr.overlearn.app.ui.enfant.AvatarEcran
import fr.overlearn.app.ui.enfant.BadgesEcran
import fr.overlearn.app.ui.enfant.EtatDesRecompenses
import fr.overlearn.app.ui.enfant.EtatModeEnfant
import fr.overlearn.app.ui.enfant.EtiquettesEnfant
import fr.overlearn.app.ui.enfant.ProgresEcran
import fr.overlearn.app.ui.theme.ThemeOverLearn
import fr.overlearn.core.enfant.BadgeDeLEnfant
import fr.overlearn.core.enfant.CategorieDAvatar
import fr.overlearn.core.enfant.MessageDAvatar
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.ChiffresParMatiere
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.enfant.PieceDAvatar
import fr.overlearn.core.enfant.QuestionARevoir
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/**
 * LA PROGRESSION, LES BADGES ET L'AVATAR, SUR UN VRAI APPAREIL.
 *
 * Ces tests défendent ce que seule la composition peut trahir :
 *
 * 1. LE VIDE NE S'ANNONCE QU'APRÈS LECTURE. Tant que `child_metrics` n'a pas
 *    répondu, l'écran attend — « tu n'as encore rien fait » pendant un
 *    chargement serait un mensonge, et à un enfant.
 * 2. LA PASTILLE DE SÉRIE N'EXISTE PAS À ZÉRO. « Série : 0 jour » n'encourage
 *    personne, et l'or de la charte est réservé à la réussite.
 * 3. L'ÉTAT D'UN BADGE EST ÉCRIT, pas seulement coloré : la recette et un
 *    élève daltonien doivent distinguer « gagné » de « à gagner ».
 * 4. UNE PIÈCE VERROUILLÉE RESTE VISIBLE ET DÉSACTIVÉE, avec son badge nommé :
 *    la cacher ferait disparaître l'objectif (ADR 0051).
 * 5. L'ÉDITEUR N'ENVOIE QUE LES PIÈCES PORTÉES — une catégorie vide doit
 *    sortir de l'objet, sinon `set_child_avatar` refuse tout (OL016).
 *
 * JUnit 4 : le lanceur d'AndroidX en est un (ADR 0073).
 */
class RecompensesEcranTest {
    @get:Rule val regle = createComposeRule()

    /** Rend chaque clé telle quelle, pour qu'un test n'affirme rien sur un texte. */
    private class CorpusQuiRepondATout : Map<String, String> by emptyMap() {
        override fun get(key: String): String = "[[" + key + "]]"
        override fun containsKey(key: String): Boolean = true
    }

    private fun poser(contenu: @Composable () -> Unit) {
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

    private val badgeGagne = BadgeDeLEnfant(
        code = "streak-7",
        nom = "Sept jours",
        condition = "Sept jours d'affilée.",
        nomDIcone = "flame",
        gagne = true,
    )

    private val badgeAGagner = BadgeDeLEnfant(
        code = "explorer",
        nom = "Exploratrice",
        condition = "Trois matières.",
        // Un nom d'icône qu'aucune version n'embarque : le repli doit le
        // remplacer sans laisser de trou.
        nomDIcone = "licorne",
        gagne = false,
    )

    private fun progres(etat: EtatDesRecompenses, onBadges: () -> Unit = {}) = poser {
        ProgresEcran(
            etat = etat,
            locale = OverlearnLocale.DEFAULT,
            nomDeMatiere = { code -> "matière $code" },
            onBadges = onBadges,
            onEntrainement = {},
            onFermer = {},
        )
    }

    // ------------------------------------------------------- la progression

    @Test
    fun les_chiffres_attendent_la_base_avant_d_annoncer_le_vide() {
        progres(EtatDesRecompenses(chiffres = null))

        regle.onNodeWithTag(EtiquettesEnfant.CHARGEMENT).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.PROGRES_VIDE).assertDoesNotExist()
    }

    @Test
    fun un_enfant_qui_n_a_rien_fait_voit_une_phrase_et_aucun_chiffre() {
        progres(EtatDesRecompenses(chiffres = ChiffresDeLEnfant()))

        regle.onNodeWithTag(EtiquettesEnfant.PROGRES_VIDE).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.PROGRES_REPONDUES).assertDoesNotExist()
    }

    @Test
    fun les_trois_chiffres_et_la_barre_par_matiere_s_affichent() {
        progres(
            EtatDesRecompenses(
                chiffres = ChiffresDeLEnfant(
                    questionsCommencees = 7,
                    solved = 5,
                    trouveesSansAide = 4,
                    parMatiere = mapOf("math" to ChiffresParMatiere(attempted = 4, solved = 3)),
                ),
            ),
        )

        regle.onNodeWithTag(EtiquettesEnfant.PROGRES_REPONDUES).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.PROGRES_BONNES).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.PROGRES_SANS_AIDE).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.progresMatiere("math")).assertIsDisplayed()
    }

    @Test
    fun la_pastille_de_serie_n_apparait_pas_a_zero() {
        val chiffres = ChiffresDeLEnfant(questionsCommencees = 3, solved = 2)

        progres(EtatDesRecompenses(chiffres = chiffres, serie = 0))
        regle.onNodeWithTag(EtiquettesEnfant.PROGRES_SERIE).assertDoesNotExist()
    }

    @Test
    fun la_pastille_de_serie_apparait_des_le_premier_jour() {
        progres(
            EtatDesRecompenses(
                chiffres = ChiffresDeLEnfant(questionsCommencees = 3, solved = 2),
                serie = 1,
            ),
        )

        regle.onNodeWithTag(EtiquettesEnfant.PROGRES_SERIE).assertIsDisplayed()
    }

    @Test
    fun a_revoir_nomme_les_questions_qui_ont_resiste() {
        progres(
            EtatDesRecompenses(
                chiffres = ChiffresDeLEnfant(questionsCommencees = 3, solved = 1),
                aRevoir = listOf(
                    QuestionARevoir("abc", "math", "Combien de parts reste-t-il ?"),
                ),
            ),
        )

        regle.onNodeWithTag(EtiquettesEnfant.aRevoir("abc")).assertIsDisplayed()
    }

    // ------------------------------------------------------------ les badges

    @Test
    fun la_galerie_montre_les_gagnes_et_les_autres_avec_leur_etat_en_mots() {
        poser {
            BadgesEcran(
                etat = EtatDesRecompenses(
                    badges = listOf(badgeGagne, badgeAGagner),
                    badgesLus = true,
                ),
                onFermer = {},
            )
        }

        regle.onNodeWithTag(EtiquettesEnfant.badge("streak-7")).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.badge("explorer")).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.BADGES_COMPTE).assertIsDisplayed()
    }

    @Test
    fun une_galerie_vide_le_dit_au_lieu_de_rester_blanche() {
        poser {
            BadgesEcran(
                etat = EtatDesRecompenses(badges = emptyList(), badgesLus = true),
                onFermer = {},
            )
        }

        regle.onNodeWithTag(EtiquettesEnfant.BADGES_VIDE).assertIsDisplayed()
    }

    /**
     * LES TROIS ÉTATS DE LA GALERIE, CÔTE À CÔTE (lot A11).
     *
     * `badgesLus = true` ci-dessus n'est pas un détail d'écriture : sans lui,
     * ce test passait AVANT le lot pour la mauvaise raison — la galerie disait
     * « Aucun badge pour l'instant » parce que la liste était vide, et elle le
     * disait aussi pendant le chargement. Les deux tests qui suivent sont ceux
     * qui distinguent les trois états, et c'est la preuve du lot.
     */
    @Test
    fun la_galerie_attend_la_base_avant_d_annoncer_le_vide() {
        poser {
            BadgesEcran(
                etat = EtatDesRecompenses(badges = emptyList(), badgesLus = false),
                onFermer = {},
            )
        }

        regle.onNodeWithTag(EtiquettesEnfant.CHARGEMENT).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.BADGES_VIDE).assertDoesNotExist()
    }

    /**
     * UN REFUS N'EST PAS UN VIDE, ET IL N'A PAS L'AIR D'UN VIDE.
     *
     * C'est la distinction que le brief A11 demande de prouver par une épreuve
     * et non par un commentaire : l'écran montre l'encart de retour, et AUCUNE
     * phrase de vide — sinon l'enfant lirait « il n'y a rien » là où la vraie
     * réponse est « on n'a pas pu savoir ».
     */
    @Test
    fun un_refus_montre_l_erreur_et_pas_le_vide() {
        poser {
            BadgesEcran(
                etat = EtatDesRecompenses(
                    badges = emptyList(),
                    badgesLus = false,
                    cleDErreur = "error.OL001",
                ),
                onFermer = {},
            )
        }

        regle.onNodeWithTag(EtiquettesEnfant.ERREUR).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.BADGES_VIDE).assertDoesNotExist()
        regle.onNodeWithTag(EtiquettesEnfant.CHARGEMENT).assertDoesNotExist()
    }

    @Test
    fun la_pastille_dit_l_etat_dans_son_etiquette() {
        // La recette doit distinguer « gagné » de « à gagner » sans lire une
        // couleur sur une capture.
        progres(
            EtatDesRecompenses(
                chiffres = ChiffresDeLEnfant(questionsCommencees = 3, solved = 2),
                badges = listOf(badgeGagne, badgeAGagner),
            ),
        )

        regle.onNodeWithTag(EtiquettesEnfant.badgeGagne("streak-7")).assertIsDisplayed()
        // Les badges NON gagnés ne sont pas sur cet écran : la galerie les
        // montre, la progression ne montre que les récompenses obtenues.
        regle.onNodeWithTag(EtiquettesEnfant.badgeAGagner("explorer")).assertDoesNotExist()
    }

    @Test
    fun la_progression_mene_a_la_galerie() {
        var demande = false
        progres(
            EtatDesRecompenses(
                chiffres = ChiffresDeLEnfant(questionsCommencees = 3, solved = 2),
            ),
            onBadges = { demande = true },
        )

        regle.onNodeWithTag(EtiquettesEnfant.BADGES_OUVRIR).performClick()
        assertTrue("le lien doit ouvrir la galerie", demande)
    }

    // ------------------------------------------------------------- l'avatar

    private val piecesDuCatalogue = listOf(
        PieceDAvatar(
            cleDeLaPiece = "teint-clair",
            categorie = CategorieDAvatar.TEINT,
            nom = "Teint clair",
            cleDeForme = "skin-1",
        ),
        PieceDAvatar(
            cleDeLaPiece = "fond-uni",
            categorie = CategorieDAvatar.FOND,
            nom = "Fond uni",
            cleDeForme = "bg-uni",
        ),
        PieceDAvatar(
            cleDeLaPiece = "medaille",
            categorie = CategorieDAvatar.ACCESSOIRE,
            nom = "Médaille",
            cleDeForme = "acc-medaille",
            codeDuBadge = "streak-7",
            ouverte = false,
            nomDuBadge = "Sept jours",
        ),
    )

    private fun avatar(
        etat: EtatDesRecompenses,
        onEnregistrer: (ChoixDAvatar) -> Unit = {},
    ) = poser {
        AvatarEcran(
            etat = etat,
            onEnregistrer = onEnregistrer,
            onFermer = {},
            // Les défauts du modèle, recopiés au plus simple : teint et fond
            // reçoivent la première pièce de leur catégorie.
            avecLesDefauts = { choix ->
                var complet = choix
                CategorieDAvatar.entries.filter { it.toujoursRemplie }.forEach { categorie ->
                    if (complet[categorie] == null) {
                        val premiere = etat.pieces.firstOrNull { it.categorie == categorie }
                        if (premiere != null) {
                            complet = complet.avec(categorie, premiere.cleDeLaPiece)
                        }
                    }
                }
                complet
            },
        )
    }

    @Test
    fun une_piece_verrouillee_reste_visible_et_desactivee() {
        avatar(EtatDesRecompenses(pieces = piecesDuCatalogue))

        regle.onNodeWithTag(EtiquettesEnfant.piece("medaille"))
            .assertIsDisplayed()
            .assertIsNotEnabled()
    }

    @Test
    fun teint_et_fond_recoivent_un_defaut_mais_pas_l_accessoire() {
        var envoye: ChoixDAvatar? = null
        avatar(EtatDesRecompenses(pieces = piecesDuCatalogue)) { envoye = it }

        regle.onNodeWithTag(EtiquettesEnfant.AVATAR_ENREGISTRER).performClick()

        assertEquals("teint-clair", envoye?.get(CategorieDAvatar.TEINT))
        assertEquals("fond-uni", envoye?.get(CategorieDAvatar.FOND))
        // Ne pas porter d'accessoire est une décision, pas un oubli.
        assertNull(envoye?.get(CategorieDAvatar.ACCESSOIRE))
    }

    @Test
    fun ce_qui_part_a_la_base_ne_contient_que_les_pieces_portees() {
        // `set_child_avatar` parcourt `jsonb_each_text` : une catégorie à
        // `null` y entre comme une pièce inconnue et fait refuser TOUT
        // l'enregistrement (OL016).
        var envoye: ChoixDAvatar? = null
        avatar(EtatDesRecompenses(pieces = piecesDuCatalogue)) { envoye = it }

        regle.onNodeWithTag(EtiquettesEnfant.AVATAR_ENREGISTRER).performClick()

        assertEquals(setOf("skin", "background"), envoye?.entrees()?.keys)
    }

    @Test
    fun choisir_une_piece_la_marque_selectionnee() {
        avatar(EtatDesRecompenses(pieces = piecesDuCatalogue))

        regle.onNodeWithTag(EtiquettesEnfant.piece("teint-clair"))
            .performClick()
            .assertIsSelected()
    }

    @Test
    fun aucune_n_existe_pour_l_accessoire_et_pas_pour_le_teint() {
        avatar(EtatDesRecompenses(pieces = piecesDuCatalogue))

        regle.onNodeWithTag(EtiquettesEnfant.pieceAucune("accessory")).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.pieceAucune("skin")).assertDoesNotExist()
    }

    @Test
    fun l_apercu_est_la_et_le_bouton_attend_pendant_une_ecriture() {
        avatar(EtatDesRecompenses(pieces = piecesDuCatalogue, enCoursDEcriture = true))

        regle.onNodeWithTag(EtiquettesEnfant.AVATAR_APERCU).assertIsDisplayed()
        regle.onNodeWithTag(EtiquettesEnfant.AVATAR_ENREGISTRER).assertIsNotEnabled()
    }

    // ------------------------------------- l'accueil reste parcourable

    @Test
    fun l_accueil_laisse_atteindre_les_cours_sous_la_bande_d_avatar() {
        /*
          A5 A ALLONGÉ L'ACCUEIL, et c'est là que ça se joue : la bande
          d'avatar, la série et les badges poussent « Cours » et « Mes
          progrès » sous le bas de l'écran. Si le cadre ne défilait pas, un
          enfant sur un petit téléphone ne les verrait JAMAIS — et la recette
          du 2026-12-09, qui n'a pas réussi à ouvrir « Cours », ne disait pas
          si le fautif était l'écran ou son propre geste.

          Ce test répond à cette question sans émulateur piloté à la main :
          il fait défiler jusqu'à la carte, la touche, et vérifie que le
          rappel part. Il échoue si l'écran cesse de défiler.
        */
        var coursDemandes = false
        poser {
            AccueilEnfantEcran(
                prenom = "Lina",
                niveau = "Quatrième",
                etat = EtatModeEnfant(chargement = false),
                recompenses = EtatDesRecompenses(
                    badges = listOf(badgeGagne, badgeAGagner),
                    serie = 3,
                    choixPorte = ChoixDAvatar(),
                    message = MessageDAvatar("avatar.message.hello", emptyMap()),
                ),
                onEntrainement = {},
                onCommencerLaSerie = {},
                onReprendre = {},
                onCours = { coursDemandes = true },
                onProgres = {},
                onBadges = {},
                onAvatar = {},
                onConfort = {},
                onAide = {},
                onSortir = {},
            )
        }

        regle.onNodeWithTag(EtiquettesEnfant.COURS_OUVRIR)
            .performScrollTo()
            .assertIsDisplayed()
            .performClick()
        assertTrue("La carte « Cours » doit rester atteignable.", coursDemandes)

        regle.onNodeWithTag(EtiquettesEnfant.PROGRES_OUVRIR)
            .performScrollTo()
            .assertIsDisplayed()
    }
}
