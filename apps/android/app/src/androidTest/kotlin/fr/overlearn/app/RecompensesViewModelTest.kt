package fr.overlearn.app

import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.ui.enfant.RecompensesViewModel
import fr.overlearn.core.enfant.BadgeDeLEnfant
import fr.overlearn.core.enfant.CategorieDAvatar
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.EntreeDeBibliotheque
import fr.overlearn.core.enfant.ExerciceDuJour
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.parent.EtatDAcces
import fr.overlearn.core.enfant.MessageDAvatar
import fr.overlearn.core.enfant.FicheDeRessource
import fr.overlearn.core.enfant.PieceDAvatar
import fr.overlearn.core.enfant.QuestionARevoir
import fr.overlearn.core.enfant.ResultatDeTentative
import fr.overlearn.core.enfant.SerieDEntrainement
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.core.enfant.TypeDeRessource
import fr.overlearn.core.i18n.OverlearnLocale
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.After
import org.junit.Before
import org.junit.Test

/**
 * CE QU'UN SCRIPT DE RECETTE NE PEUT PAS PROUVER.
 *
 * Un script qui pilote l'interface frappe des coordonnées et lit un arbre : il
 * ne sait pas quand l'écran a fini de bouger, et il ne voit RIEN de ce qui
 * part vers la base. Ces tests-là regardent l'autre côté — ce que le modèle
 * demande à la passerelle, et ce qu'il fait de la réponse :
 *
 * 1. ENREGISTRER PUIS RELIRE. Après une écriture, l'état affiché vient d'une
 *    NOUVELLE lecture, pas du choix local : si la base refusait une pièce en
 *    silence, l'enfant verrait sinon un avatar qu'il ne porte pas.
 * 2. SEULES LES PIÈCES PORTÉES PARTENT. `set_child_avatar` parcourt
 *    `jsonb_each_text` : une catégorie vide entrerait comme une pièce
 *    inconnue et ferait refuser TOUT l'enregistrement (OL016).
 * 3. UN MORCEAU QUI MANQUE N'EMPORTE PAS L'ÉCRAN. La bulle, les badges et la
 *    série sont des à-côtés ; les chiffres, eux, sont l'écran.
 * 4. LA BULLE N'EST JAMAIS VIDE, même quand la base ne répond rien.
 *
 * CE QU'UNE PASSERELLE LÈVE, ET RIEN D'AUTRE : `executerOuRefuser` traduit
 * TOUT — refus de Postgres, réseau coupé, réponse illisible — en
 * `RefusDuServeur`. Une panne simulée autrement que par cette exception ne
 * dirait rien de l'application réelle ; ces tests s'en tiennent donc au
 * contrat de la passerelle.
 *
 * Ils tournent sur appareil parce que le modèle vit sur `viewModelScope`,
 * donc sur le répartiteur principal d'Android (ADR 0070).
 */
class RecompensesViewModelTest {

    /*
      `viewModelScope` part sur le répartiteur PRINCIPAL. Dans un test, ce
      serait la boucle de l'appareil : le test rendrait la main avant que la
      lecture soit finie, et dirait vrai ou faux selon la vitesse de la
      machine. On le remplace par un répartiteur de test non confiné — les
      coroutines s'exécutent alors là où elles sont lancées, donc avant la
      ligne suivante du test.
    */
    @Before
    fun poserLeRepartiteur() {
        @OptIn(kotlinx.coroutines.ExperimentalCoroutinesApi::class)
        Dispatchers.setMain(UnconfinedTestDispatcher())
    }

    @After
    fun rendreLeRepartiteur() {
        Dispatchers.resetMain()
    }

    /**
     * UNE PASSERELLE QUI REFUSE TOUT CE QU'ON NE LUI A PAS DEMANDÉ.
     *
     * Chaque méthode non redéfinie lève : un test qui déclencherait un appel
     * imprévu échoue en le nommant, au lieu de passer sur une valeur vide que
     * personne n'a voulue.
     */
    private open class PasserelleMuette : PasserelleEnfant {
        private fun jamais(nom: String): Nothing =
            error("La passerelle ne devait pas recevoir « $nom » dans ce test.")

        override suspend fun etatDAcces(): EtatDAcces = jamais("etatDAcces")
        override suspend fun matieres(): List<Matiere> = jamais("matieres")
        override suspend fun exerciceDuJour(idDeLEnfant: String): ExerciceDuJour =
            jamais("exerciceDuJour")

        override suspend fun compterLesQuestions(
            codeDeNiveau: String,
            codeDeMatiere: String?,
            types: List<TypeDExercice>,
            langue: String,
        ): Int = jamais("compterLesQuestions")

        override suspend fun serie(
            idDeLaSerie: String,
            locale: OverlearnLocale,
        ): SerieDEntrainement = jamais("serie")

        override suspend fun ouvrirUneSerie(
            idDeLEnfant: String,
            genre: String,
            codeDeMatiere: String?,
        ): String = jamais("ouvrirUneSerie")

        override suspend fun repondre(
            idDeLaSerie: String,
            idDeLaQuestion: String,
            idDuChoix: String,
            millisecondes: Int?,
        ): ResultatDeTentative = jamais("repondre")

        override suspend fun bonneReponse(idDeLaSerie: String, idDeLaQuestion: String): String? =
            jamais("bonneReponse")

        override suspend fun chiffres(
            idDeLEnfant: String,
            idDeLaSerie: String?,
        ): ChiffresDeLEnfant = jamais("chiffres")

        override suspend fun cloreLaSerie(idDeLaSerie: String): Unit = jamais("cloreLaSerie")

        override suspend fun bibliotheque(
            idDeLEnfant: String,
            type: TypeDeRessource?,
            codeDeMatiere: String?,
            locale: OverlearnLocale,
        ): List<EntreeDeBibliotheque> = jamais("bibliotheque")

        override suspend fun reprendreLaLecture(
            idDeLEnfant: String,
            locale: OverlearnLocale,
        ): List<EntreeDeBibliotheque> = jamais("reprendreLaLecture")

        override suspend fun fiche(
            type: TypeDeRessource,
            slug: String,
            locale: OverlearnLocale,
        ): FicheDeRessource? = jamais("fiche")

        override suspend fun octetsDIllustration(chemin: String): ByteArray =
            jamais("octetsDIllustration")

        override suspend fun confortDeLecture(idDeLEnfant: String): ConfortDeLecture =
            jamais("confortDeLecture")

        override suspend fun enregistrerLeConfort(
            idDeLEnfant: String,
            confort: ConfortDeLecture,
        ): ConfortDeLecture? = jamais("enregistrerLeConfort")

        override suspend fun noterLaPage(
            idDeLEnfant: String,
            type: TypeDeRessource,
            idDeLaRessource: String,
            page: Int,
            locale: OverlearnLocale,
        ): Unit = jamais("noterLaPage")

        override suspend fun joursDeSerie(idDeLEnfant: String): Int = jamais("joursDeSerie")

        override suspend fun badges(
            idDeLEnfant: String,
            locale: OverlearnLocale,
        ): List<BadgeDeLEnfant> = jamais("badges")

        override suspend fun aRevoir(idDeLEnfant: String, limite: Int): List<QuestionARevoir> =
            jamais("aRevoir")

        override suspend fun formesDAvatar(): Map<String, String> = jamais("formesDAvatar")

        override suspend fun piecesDAvatar(
            idDeLEnfant: String,
            locale: OverlearnLocale,
        ): List<PieceDAvatar> = jamais("piecesDAvatar")

        override suspend fun choixDAvatar(idDeLEnfant: String): ChoixDAvatar =
            jamais("choixDAvatar")

        override suspend fun messageDAvatar(idDeLEnfant: String): MessageDAvatar =
            jamais("messageDAvatar")

        override suspend fun enregistrerLAvatar(idDeLEnfant: String, choix: ChoixDAvatar): Unit =
            jamais("enregistrerLAvatar")
    }

    private fun modele(passerelle: PasserelleEnfant) =
        RecompensesViewModel(passerelle, ENFANT, OverlearnLocale.DEFAULT)

    private val piece = PieceDAvatar(
        cleDeLaPiece = "teint-1",
        categorie = CategorieDAvatar.TEINT,
        nom = "Teint 1",
        cleDeForme = "skin-1",
    )

    // ------------------------------------------------ enregistrer et relire

    @Test
    fun l_avatar_affiche_apres_enregistrement_vient_d_une_NOUVELLE_lecture() = runTest {
        // La base rend « cheveux-courts » là où l'enfant a demandé
        // « cheveux-longs » : c'est ce qu'elle a retenu qui doit s'afficher.
        val envoyes = mutableListOf<ChoixDAvatar>()
        var lectures = 0
        val passerelle = object : PasserelleMuette() {
            override suspend fun formesDAvatar(): Map<String, String> = mapOf("teint-1" to "skin-1")
            override suspend fun piecesDAvatar(
                idDeLEnfant: String,
                locale: OverlearnLocale,
            ): List<PieceDAvatar> = listOf(piece)

            override suspend fun choixDAvatar(idDeLEnfant: String): ChoixDAvatar {
                lectures += 1
                return ChoixDAvatar(hair = if (lectures == 1) null else "cheveux-courts")
            }

            override suspend fun enregistrerLAvatar(idDeLEnfant: String, choix: ChoixDAvatar) {
                envoyes += choix
            }
        }

        val modele = modele(passerelle)
        modele.ouvrirLAvatar()
        modele.enregistrerLAvatar(ChoixDAvatar(hair = "cheveux-longs"))

        assertEquals(listOf("cheveux-longs"), envoyes.map { it[CategorieDAvatar.CHEVEUX] })
        assertTrue("L'avatar doit être RELU après l'écriture.", lectures >= 2)
        assertEquals(
            "C'est ce que la base a retenu qui s'affiche, pas le choix local.",
            "cheveux-courts",
            modele.etat.value.choixPorte[CategorieDAvatar.CHEVEUX],
        )
        assertNotNull("Un succès doit être annoncé.", modele.etat.value.cleDeSucces)
    }

    @Test
    fun seules_les_pieces_portees_partent_a_la_base() = runTest {
        var envoye: ChoixDAvatar? = null
        val passerelle = object : PasserelleMuette() {
            override suspend fun formesDAvatar(): Map<String, String> = emptyMap()
            override suspend fun piecesDAvatar(
                idDeLEnfant: String,
                locale: OverlearnLocale,
            ): List<PieceDAvatar> = listOf(piece)

            override suspend fun choixDAvatar(idDeLEnfant: String): ChoixDAvatar = ChoixDAvatar()
            override suspend fun enregistrerLAvatar(idDeLEnfant: String, choix: ChoixDAvatar) {
                envoye = choix
            }
        }

        modele(passerelle).enregistrerLAvatar(
            ChoixDAvatar(skin = "teint-1", hair = null, accessory = ""),
        )

        // Une catégorie vide ne doit PAS voyager : `jsonb_each_text` la
        // prendrait pour une pièce inconnue et ferait tout refuser (OL016).
        assertEquals(setOf("skin"), envoye?.entrees()?.keys)
    }

    @Test
    fun un_refus_de_la_base_est_dit_et_l_ecriture_s_arrete() = runTest {
        val passerelle = object : PasserelleMuette() {
            override suspend fun enregistrerLAvatar(idDeLEnfant: String, choix: ChoixDAvatar) {
                throw RefusDuServeur(cle = "error.avatar.locked", diagnostic = "OL016")
            }
        }

        val modele = modele(passerelle)
        modele.enregistrerLAvatar(ChoixDAvatar(skin = "teint-1"))

        assertNotNull("Un refus doit s'afficher.", modele.etat.value.cleDErreur)
        assertNull("Rien ne doit être annoncé comme réussi.", modele.etat.value.cleDeSucces)
        assertTrue(
            "L'écran ne doit pas rester bloqué sur « enregistrement en cours ».",
            !modele.etat.value.enCoursDEcriture,
        )
    }

    // ------------------------------------------- ce qui manque sans tout casser

    @Test
    fun les_chiffres_arrivent_meme_quand_la_bulle_et_les_badges_echouent() = runTest {
        val passerelle = object : PasserelleMuette() {
            override suspend fun chiffres(
                idDeLEnfant: String,
                idDeLaSerie: String?,
            ): ChiffresDeLEnfant = ChiffresDeLEnfant(questionsCommencees = 4, solved = 3)

            override suspend fun joursDeSerie(idDeLEnfant: String): Int =
                throw RefusDuServeur(cle = "error.generic")
            override suspend fun badges(
                idDeLEnfant: String,
                locale: OverlearnLocale,
            ): List<BadgeDeLEnfant> = throw RefusDuServeur(cle = "error.generic")

            override suspend fun aRevoir(
                idDeLEnfant: String,
                limite: Int,
            ): List<QuestionARevoir> = throw RefusDuServeur(cle = "error.generic")
        }

        val modele = modele(passerelle)
        modele.ouvrirLaProgression()

        assertEquals(4, modele.etat.value.chiffres?.questionsCommencees)
        assertEquals(0, modele.etat.value.serie)
        assertTrue(modele.etat.value.badges.isEmpty())
    }

    @Test
    fun la_bulle_a_toujours_un_texte_meme_sans_reponse_de_la_base() = runTest {
        val passerelle = object : PasserelleMuette() {
            override suspend fun formesDAvatar(): Map<String, String> = emptyMap()
            override suspend fun choixDAvatar(idDeLEnfant: String): ChoixDAvatar = ChoixDAvatar()
            override suspend fun joursDeSerie(idDeLEnfant: String): Int = 0
            override suspend fun badges(
                idDeLEnfant: String,
                locale: OverlearnLocale,
            ): List<BadgeDeLEnfant> = emptyList()

            override suspend fun messageDAvatar(idDeLEnfant: String): MessageDAvatar =
                throw RefusDuServeur(cle = "error.generic")
        }

        val modele = modele(passerelle)
        modele.ouvrirLAccueil()

        assertTrue(
            "La bulle ne doit jamais être muette.",
            modele.etat.value.message.cle.isNotBlank(),
        )
    }

    private companion object {
        const val ENFANT = "11111111-1111-4111-8111-111111111111"
    }
}
