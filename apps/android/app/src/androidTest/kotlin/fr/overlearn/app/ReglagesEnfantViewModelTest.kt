package fr.overlearn.app

import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.ui.enfant.LectureViewModel
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.CranDeConfort
import fr.overlearn.core.enfant.PoliceDeLecture
import fr.overlearn.core.i18n.OverlearnLocale
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.UnconfinedTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

/**
 * CE QUI PART VERS LA BASE QUAND UN ENFANT RÈGLE SA LECTURE (lot A10).
 *
 * Un test d'écran voit des pixels ; il ne voit RIEN de ce qui part vers
 * Postgres. Ces épreuves regardent l'autre côté — ce que le modèle demande à la
 * passerelle, et ce qu'il fait de la réponse :
 *
 * 1. **LES BORNES SONT CELLES DE LA BASE, ET ELLES GAGNENT.** Le modèle affiche
 *    tout de suite la valeur demandée — un enfant qui grossit son texte doit le
 *    voir grandir —, puis `set_reading_preferences` rend CE QU'ELLE A RETENU, et
 *    c'est CELLE-LÀ que l'écran garde. C'est ce qui permet de ne borner nulle
 *    part en Kotlin (ADR 0059), et c'est l'épreuve qui le prouve : la passerelle
 *    ramène la valeur, et l'état suit la base, pas la demande.
 * 2. **UN REFUS NE CASSE PAS LA SÉANCE.** Enregistrer un confort est un effet de
 *    bord du geste, pas le but de l'enfant. Un refus laisse donc le réglage de
 *    la séance et ne pose AUCUNE erreur à l'écran : une erreur rouge au milieu
 *    d'un réglage de confort serait une interruption pour un détail.
 * 3. **UNE LECTURE IMPOSSIBLE RETOMBE SUR LES DÉFAUTS**, qui sont une copie de
 *    ceux de la fonction SQL — et la copie est tenue par
 *    `scripts/check-lecture-parite.mjs`. Un enfant hors ligne règle donc sa
 *    lecture, et la base reprendra la main au prochain geste réussi.
 * 4. **L'ÉCRAN DE CONFORT NE LIT QUE LE CONFORT.** `ouvrirLeConfort` ne doit pas
 *    appeler la bibliothèque : la passerelle de ces tests REFUSE tout ce qu'on
 *    ne lui a pas demandé, donc un appel de trop fait échouer en se nommant.
 * 5. **CHAQUE CRAN ÉCRIT SON CHAMP, ET LUI SEUL.** Les quatre rangées sont
 *    dessinées par la même fonction ; seul le cran les distingue, et une
 *    correspondance fausse ne se voit pas en relisant un diff.
 *
 * Elles tournent sur appareil parce que le modèle vit sur `viewModelScope`,
 * donc sur le répartiteur principal d'Android (ADR 0070).
 */
class ReglagesEnfantViewModelTest {

    @Before
    fun poserLeRepartiteur() {
        @OptIn(kotlinx.coroutines.ExperimentalCoroutinesApi::class)
        Dispatchers.setMain(UnconfinedTestDispatcher())
    }

    @After
    fun rendreLeRepartiteur() {
        Dispatchers.resetMain()
    }

    private companion object {
        const val ENFANT = "enfant-1"
    }

    private fun modele(passerelle: PasserelleEnfant) =
        LectureViewModel(passerelle, ENFANT, OverlearnLocale.DEFAULT)

    /**
     * UNE PASSERELLE QUI RETIENT CE QU'ON LUI ÉCRIT, et qui peut RAMENER la
     * valeur comme le fait la fonction SQL.
     */
    private class PasserelleDeConfort(
        private val enBase: ConfortDeLecture = ConfortDeLecture.DEFAUT,
        private val retenu: (ConfortDeLecture) -> ConfortDeLecture? = { it },
    ) : PasserelleMuette() {
        val ecritures = mutableListOf<ConfortDeLecture>()

        override suspend fun confortDeLecture(idDeLEnfant: String): ConfortDeLecture = enBase

        override suspend fun enregistrerLeConfort(
            idDeLEnfant: String,
            confort: ConfortDeLecture,
        ): ConfortDeLecture? {
            ecritures += confort
            return retenu(confort)
        }
    }

    // -----------------------------------------------------------------------
    // 1. LA BASE BORNE, PAS LE CLIENT
    // -----------------------------------------------------------------------

    @Test
    fun la_valeur_que_la_base_retient_remplace_celle_qu_on_demande() = runTest {
        // La fonction SQL borne l'interligne à 2,6 : on simule ce ramenage.
        val borne = 2.6
        val passerelle = PasserelleDeConfort(
            enBase = ConfortDeLecture(interligne = 2.5),
            retenu = { demande -> demande.copy(interligne = minOf(demande.interligne, borne)) },
        )
        val modele = modele(passerelle)
        modele.ouvrirLeConfort()

        // Trois crans de plus : 2,5 → 3,1 demandé, 2,6 retenu.
        repeat(3) { modele.regler(CranDeConfort.INTERLIGNE, 1.0) }

        assertTrue(
            "La DEMANDE doit partir telle quelle : borner en Kotlin serait la " +
                "quatrième écriture de la même règle. Écritures : " +
                passerelle.ecritures.map { it.interligne },
            passerelle.ecritures.any { it.interligne > borne },
        )
        assertEquals(
            "L'écran doit afficher la valeur que la BASE a retenue.",
            borne,
            modele.etat.value.confort.interligne,
            0.0001,
        )
    }

    // -----------------------------------------------------------------------
    // 2. UN REFUS NE CASSE PAS LA SÉANCE
    // -----------------------------------------------------------------------

    @Test
    fun un_refus_d_enregistrement_laisse_le_reglage_de_la_seance_sans_erreur() = runTest {
        val passerelle = object : PasserelleMuette() {
            override suspend fun confortDeLecture(idDeLEnfant: String): ConfortDeLecture =
                ConfortDeLecture.DEFAUT

            override suspend fun enregistrerLeConfort(
                idDeLEnfant: String,
                confort: ConfortDeLecture,
            ): ConfortDeLecture? = throw RefusDuServeur("error.generic")
        }
        val modele = modele(passerelle)
        modele.ouvrirLeConfort()
        val avant = modele.etat.value.confort.taille

        modele.regler(CranDeConfort.TAILLE, 1.0)

        assertTrue(
            "Le réglage doit valoir pour cette séance même si la base l'a refusé.",
            modele.etat.value.confort.taille > avant,
        )
        assertNull(
            "Une erreur rouge au milieu d'un réglage de confort serait une " +
                "interruption pour un effet de bord.",
            modele.etat.value.cleDErreur,
        )
    }

    // -----------------------------------------------------------------------
    // 3. UNE LECTURE IMPOSSIBLE RETOMBE SUR LES DÉFAUTS
    // -----------------------------------------------------------------------

    @Test
    fun un_confort_illisible_retombe_sur_les_defauts_de_la_fonction_sql() = runTest {
        val passerelle = object : PasserelleMuette() {
            override suspend fun confortDeLecture(idDeLEnfant: String): ConfortDeLecture =
                throw RefusDuServeur("error.generic")
        }
        val modele = modele(passerelle)
        modele.ouvrirLeConfort()

        assertEquals(ConfortDeLecture.DEFAUT, modele.etat.value.confort)
        assertNull(modele.etat.value.cleDErreur)
    }

    // -----------------------------------------------------------------------
    // 4. L'ÉCRAN DE CONFORT NE LIT QUE LE CONFORT
    // -----------------------------------------------------------------------

    /**
     * `PasserelleMuette` LÈVE SUR TOUT CE QU'ON NE LUI A PAS DEMANDÉ : si
     * `ouvrirLeConfort` appelait `bibliotheque` ou `reprendreLaLecture` — ce que
     * fait `ouvrir`, l'entrée de l'onglet « Cours » —, ce test échouerait en le
     * nommant. Deux appels pour grossir un texte, c'est deux appels pour rien.
     */
    @Test
    fun ouvrir_le_confort_ne_lit_ni_la_bibliotheque_ni_les_reprises() = runTest {
        val passerelle = PasserelleDeConfort(enBase = ConfortDeLecture(taille = 1.35))
        val modele = modele(passerelle)
        modele.ouvrirLeConfort()
        assertEquals(1.35, modele.etat.value.confort.taille, 0.0001)
        assertTrue(modele.etat.value.entrees.isEmpty())
        assertTrue(modele.etat.value.aReprendre.isEmpty())
    }

    // -----------------------------------------------------------------------
    // 5. CHAQUE CRAN ÉCRIT SON CHAMP, ET LUI SEUL
    // -----------------------------------------------------------------------

    @Test
    fun chaque_cran_ecrit_son_champ_et_ne_touche_pas_les_autres() = runTest {
        for (cran in CranDeConfort.entries) {
            val passerelle = PasserelleDeConfort()
            val modele = modele(passerelle)
            modele.ouvrirLeConfort()
            modele.regler(cran, 1.0)

            val envoye = passerelle.ecritures.last()
            val depart = ConfortDeLecture.DEFAUT
            val bouges = buildList {
                if (envoye.taille != depart.taille) add(CranDeConfort.TAILLE)
                if (envoye.interligne != depart.interligne) add(CranDeConfort.INTERLIGNE)
                if (envoye.lettres != depart.lettres) add(CranDeConfort.LETTRES)
                if (envoye.vitesse != depart.vitesse) add(CranDeConfort.VITESSE)
            }
            assertEquals(
                "Le cran « " + cran.code + " » doit bouger SON champ, et lui seul.",
                listOf(cran),
                bouges,
            )
            assertEquals(
                "Un cran de confort ne change pas la police.",
                depart.police,
                envoye.police,
            )
        }
    }

    @Test
    fun choisir_une_police_l_ecrit_sans_toucher_au_reste() = runTest {
        val passerelle = PasserelleDeConfort(
            enBase = ConfortDeLecture(taille = 1.35, interligne = 2.0, lettres = 0.04),
        )
        val modele = modele(passerelle)
        modele.ouvrirLeConfort()
        modele.choisirLaPolice(PoliceDeLecture.ATKINSON)

        val envoye = passerelle.ecritures.single()
        assertEquals(PoliceDeLecture.ATKINSON, envoye.police)
        assertEquals(1.35, envoye.taille, 0.0001)
        assertEquals(2.0, envoye.interligne, 0.0001)
        assertEquals(0.04, envoye.lettres, 0.0001)
    }
}
