package fr.overlearn.app

import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.core.enfant.BadgeDeLEnfant
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.EntreeDeBibliotheque
import fr.overlearn.core.enfant.ExerciceDuJour
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.enfant.MessageDAvatar
import fr.overlearn.core.enfant.FicheDeRessource
import fr.overlearn.core.enfant.PieceDAvatar
import fr.overlearn.core.enfant.QuestionARevoir
import fr.overlearn.core.enfant.ResultatDeTentative
import fr.overlearn.core.enfant.SerieDEntrainement
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.core.enfant.TypeDeRessource
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.parent.EtatDAcces

/**
 * ELLE ÉTAIT PRIVÉE DANS `RecompensesViewModelTest` ; LE LOT A10 L'A SORTIE.
 *
 * Le confort de lecture a maintenant son propre modèle à éprouver
 * (`ReglagesEnfantViewModelTest`), et il parle à la même passerelle. La
 * recopier aurait fait deux listes de vingt-cinq méthodes à tenir d'accord avec
 * l'interface : la seconde aurait cessé de compiler au premier ajout, et c'est
 * le genre de dette qu'on paie en recopiant une troisième fois.
 *
 * Rien n'a changé de son comportement — seulement sa visibilité et sa place.
 */
/**
 * UNE PASSERELLE QUI REFUSE TOUT CE QU'ON NE LUI A PAS DEMANDÉ.
 *
 * Chaque méthode non redéfinie lève : un test qui déclencherait un appel
 * imprévu échoue en le nommant, au lieu de passer sur une valeur vide que
 * personne n'a voulue.
 */
internal open class PasserelleMuette : PasserelleEnfant {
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
