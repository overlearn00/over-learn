package fr.overlearn.core

import fr.overlearn.core.enfant.CLE_TEXTE_INTROUVABLE
import fr.overlearn.core.enfant.EffetDuRetour
import fr.overlearn.core.enfant.EntreeDeBibliotheque
import fr.overlearn.core.enfant.LigneDeQuestion
import fr.overlearn.core.enfant.QuestionDExercice
import fr.overlearn.core.enfant.SaisieDeSerie
import fr.overlearn.core.enfant.SurfaceEnfant
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.core.enfant.TypeDeRessource
import fr.overlearn.core.enfant.entreeDuTexte
import fr.overlearn.core.enfant.texteARelire
import fr.overlearn.core.i18n.OverlearnLocale
import kotlinx.serialization.json.Json
import org.junit.jupiter.api.Assertions.assertEquals
import org.junit.jupiter.api.Assertions.assertNotNull
import org.junit.jupiter.api.Assertions.assertNull
import org.junit.jupiter.api.Test

/**
 * « RELIRE LE TEXTE » PENDANT UNE SÉRIE — VÉRIFIÉ SANS APPAREIL.
 *
 * Ces épreuves tiennent les quatre décisions du lot A9, et AUCUNE n'est une
 * vérification d'affichage : ce sont des valeurs et des fonctions pures, donc
 * elles tournent en JVM, sans émulateur, en quelques secondes.
 *
 *   1. le bouton n'existe que s'il y a un texte — et c'est la base qui le dit ;
 *   2. aller relire NE DÉCOCHE PAS la réponse en cours, changer de question si ;
 *   3. un texte dépublié ne s'ouvre pas, et il le dit avec une clé ;
 *   4. le retour système depuis le texte ramène AUX QUESTIONS, pas à l'accueil.
 *
 * Chacune a été vue ROUGE avant d'être verte : la trace des quatre mutations est
 * dans le corps de la pull request du lot.
 */
class RelectureTest {
    private val json = Json { ignoreUnknownKeys = true }

    private fun question(slug: String? = "la-liste-de-lina") = QuestionDExercice(
        id = "q1",
        type = TypeDExercice.COMPREHENSION,
        codeDeMatiere = "francais",
        consigne = "Que fait Lina ?",
        explication = "Parce que les fruits sont au fond.",
        choix = emptyList(),
        idDuTexte = "t1",
        slugDuTexte = slug,
    )

    private fun entree(
        slug: String,
        type: TypeDeRessource = TypeDeRessource.TEXTE,
    ) = EntreeDeBibliotheque(
        idDeLaRessource = "r-$slug",
        type = type,
        slug = slug,
        titre = "La liste de Lina",
        resume = "",
        codeDeMatiere = "francais",
        codeDeNiveau = "ce2",
        pagesEnTout = 3,
        pagesLues = 0,
        dernierePage = 1,
        terminee = false,
    )

    // ------------------------------------------------------------------------
    // 1. LE BOUTON N'EXISTE QUE S'IL Y A UN TEXTE
    // ------------------------------------------------------------------------

    @Test
    fun `une question rattachee a un texte publie donne son slug`() {
        assertEquals("la-liste-de-lina", texteARelire(question()))
    }

    @Test
    fun `une question sans texte ne donne rien a relire`() {
        // Une reformulation n'a pas de texte, et la jointure `texts` ne rend
        // rien non plus quand le texte rattaché n'est pas publié : les deux
        // arrivent ici sous la même forme, et c'est voulu.
        assertNull(texteARelire(question(slug = null)))
    }

    @Test
    fun `un slug vide ou blanc vaut pas de texte, comme sur iOS`() {
        // Une chaîne vide est une adresse qui n'ouvre rien. Un bouton qui
        // n'ouvre rien est pire qu'un bouton absent.
        assertNull(texteARelire(question(slug = "")))
        assertNull(texteARelire(question(slug = "   ")))
    }

    @Test
    fun `le slug vient de la base, pas du client`() {
        /*
          LA PREUVE QUE RIEN N'EST DEVINÉ ICI : on décode une vraie réponse de
          `practice_session_view`. Sans jointure `texts`, pas de slug — donc pas
          de bouton. La condition de publication reste en SQL, où elle est.
        */
        val sansTexte = """
            {
              "id": "q1", "type": "reformulation", "subject_code": "francais",
              "content": {"fr": {"prompt": "Reformule.", "explanation": "Parce que.",
                          "choices": [{"id":"a","label":"A"}]}},
              "tries": 0, "correct": false, "skipped": false, "settled": false
            }
        """.trimIndent()
        val avecTexte = """
            {
              "id": "q2", "type": "comprehension", "subject_code": "francais",
              "text_id": "t1", "texts": {"slug": "la-liste-de-lina"},
              "content": {"fr": {"prompt": "Que fait Lina ?", "explanation": "Parce que.",
                          "choices": [{"id":"a","label":"A"}]}},
              "tries": 0, "correct": false, "skipped": false, "settled": false
            }
        """.trimIndent()

        val muette = json.decodeFromString<LigneDeQuestion>(sansTexte)
            .localisee(OverlearnLocale.DEFAULT)
        val parlante = json.decodeFromString<LigneDeQuestion>(avecTexte)
            .localisee(OverlearnLocale.DEFAULT)

        assertNotNull(muette)
        assertNotNull(parlante)
        assertNull(texteARelire(muette!!))
        assertEquals("la-liste-de-lina", texteARelire(parlante!!))
    }

    // ------------------------------------------------------------------------
    // 2. ALLER RELIRE NE COÛTE RIEN
    // ------------------------------------------------------------------------

    @Test
    fun `la reponse cochee survit a l'aller-retour vers le texte`() {
        /*
          LE CŒUR DU LOT, et la raison pour laquelle le choix coché est une
          VALEUR au-dessus de l'écran et non un `rememberSaveable` dedans :
          l'écran de série sort de la composition le temps de la lecture, et un
          `rememberSaveable` qui sort de la composition meurt.

          L'ALLER-RETOUR EST JOUÉ EN ENTIER, enregistrement compris : l'enfant
          peut tourner son téléphone pendant qu'il relit, et une recréation
          d'activité fait passer la saisie par le `Saver`. Ce test échoue si un
          champ est perdu en route — c'est-à-dire si l'enfant revient sur sa
          question avec sa réponse décochée, puni d'avoir relu.
        */
        val avant = SaisieDeSerie.VIDE.cocher("q1", "b")
        val apres = SaisieDeSerie.depuisLEnregistrement(avant.aEnregistrer())
        assertEquals(avant, apres)
        assertEquals("b", apres.choixPour("q1"))
    }

    @Test
    fun `un enregistrement mal forme ne prete pas un choix a une autre question`() {
        assertEquals(SaisieDeSerie.VIDE, SaisieDeSerie.depuisLEnregistrement(emptyList()))
        assertEquals(SaisieDeSerie.VIDE, SaisieDeSerie.depuisLEnregistrement(listOf("q1")))
        assertEquals("", SaisieDeSerie.depuisLEnregistrement(listOf("q1")).choixPour("q1"))
    }

    @Test
    fun `changer de question decoche`() {
        // Sans cela, la réponse « b » de la question précédente resterait
        // cochée sur la suivante, et l'enfant validerait sans avoir choisi.
        val saisie = SaisieDeSerie.VIDE.cocher("q1", "b")
        assertEquals("", saisie.choixPour("q2"))
    }

    @Test
    fun `un second essai sur la meme question garde le choix`() {
        // Le compteur d'essais ne bouge pas entre deux essais sur la même
        // question : c'est l'identifiant qui dit qu'on a changé, et lui seul.
        val saisie = SaisieDeSerie.VIDE.cocher("q1", "a").cocher("q1", "b")
        assertEquals("b", saisie.choixPour("q1"))
    }

    @Test
    fun `une saisie vide ne coche rien`() {
        assertEquals("", SaisieDeSerie.VIDE.choixPour("q1"))
        assertEquals("", SaisieDeSerie.VIDE.choixPour(""))
    }

    // ------------------------------------------------------------------------
    // 3. LE TEXTE PEUT AVOIR DISPARU
    // ------------------------------------------------------------------------

    @Test
    fun `le texte est retrouve dans la bibliotheque de l'enfant`() {
        /*
          ON NE LIT PAS UN TEXTE PAR SON SLUG : on le retrouve dans la liste que
          `child_library` compose — niveau, statut publié, fenêtre de
          publication. Refaire ces trois filtres en Kotlin serait la faute que
          `CLAUDE.md` interdit.
        */
        val entrees = listOf(entree("autre-texte"), entree("la-liste-de-lina"))
        val trouvee = entreeDuTexte(entrees, "la-liste-de-lina")
        assertEquals("r-la-liste-de-lina", trouvee?.idDeLaRessource)
    }

    @Test
    fun `un texte depublie pendant la serie ne se retrouve pas`() {
        // Aïda dépublie : la ressource sort de `child_library`, donc de cette
        // liste. L'écran le dira avec `CLE_TEXTE_INTROUVABLE`, et la série, qui
        // vit dans son modèle, continue.
        assertNull(entreeDuTexte(listOf(entree("autre-texte")), "la-liste-de-lina"))
        assertNull(entreeDuTexte(emptyList(), "la-liste-de-lina"))
        assertEquals("error.notFound", CLE_TEXTE_INTROUVABLE)
    }

    @Test
    fun `une lecon qui porterait le meme slug n'est pas prise pour le texte`() {
        // Un texte et une leçon vivent dans deux tables : rien n'empêche deux
        // `slug` identiques, et ouvrir la leçon à la place du texte poserait une
        // question sur un passage que l'enfant n'a pas lu.
        val entrees = listOf(entree("la-liste-de-lina", TypeDeRessource.LECON))
        assertNull(entreeDuTexte(entrees, "la-liste-de-lina"))
    }

    // ------------------------------------------------------------------------
    // 4. LE RETOUR ARRIÈRE DU TÉLÉPHONE
    // ------------------------------------------------------------------------

    @Test
    fun `la relecture passe devant la serie`() {
        assertEquals(
            SurfaceEnfant.RELECTURE,
            SurfaceEnfant.depuis(
                aideOuverte = false,
                choixOuvert = false,
                serieOuverte = true,
                relectureOuverte = true,
            ),
        )
    }

    @Test
    fun `sans serie derriere, aucune relecture ne s'ouvre`() {
        // « Revenir aux questions » ne mènerait à aucune question : un état
        // resté à vrai après la fin d'une série ne doit pas ouvrir un lecteur
        // orphelin.
        assertEquals(
            SurfaceEnfant.ACCUEIL,
            SurfaceEnfant.depuis(
                aideOuverte = false,
                choixOuvert = false,
                serieOuverte = false,
                relectureOuverte = true,
            ),
        )
    }

    @Test
    fun `l'aide passe devant une relecture, comme devant tout`() {
        // Un enfant qui a besoin du 119 ne doit pas avoir à refermer un texte.
        assertEquals(
            SurfaceEnfant.AIDE,
            SurfaceEnfant.depuis(
                aideOuverte = true,
                choixOuvert = false,
                serieOuverte = true,
                relectureOuverte = true,
            ),
        )
    }

    @Test
    fun `le retour depuis le texte relu ramene aux questions`() {
        /*
          LE GESTE SYSTÈME FAIT LA MÊME CHOSE QUE LE BOUTON. S'il ramenait à
          l'accueil, la série serait refermée — et l'enfant aurait perdu son
          travail pour avoir voulu relire.
        */
        assertEquals(
            EffetDuRetour.REVENIR_AUX_QUESTIONS,
            EffetDuRetour.depuis(SurfaceEnfant.RELECTURE),
        )
    }

    @Test
    fun `le retour depuis le texte relu ne sort ni de la serie ni du mode enfant`() {
        val effet = EffetDuRetour.depuis(SurfaceEnfant.RELECTURE)
        assertEquals(false, effet == EffetDuRetour.REVENIR_A_L_ACCUEIL)
        assertEquals(false, effet == EffetDuRetour.METTRE_EN_ARRIERE_PLAN)
        assertEquals(false, effet == EffetDuRetour.REVENIR_AUX_COURS)
    }
}
