package fr.overlearn.app

import fr.overlearn.app.donnees.PasserelleParent
import fr.overlearn.core.parent.DocumentLegal
import fr.overlearn.core.parent.EtatDAcces
import fr.overlearn.core.parent.EtatDuCodeParental
import fr.overlearn.core.parent.EtatDuCompte
import fr.overlearn.core.parent.LangueDeLApplication
import fr.overlearn.core.parent.LigneDePositionnement
import fr.overlearn.core.parent.MessageAuParent
import fr.overlearn.core.parent.NiveauScolaire
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.core.parent.ReglesDesMessages
import fr.overlearn.core.parent.VerdictDuCode

/**
 * LA JUMELLE DE [PasserelleMuette], CÔTÉ PARENT : chaque appel non redéfini
 * lève en se nommant, au lieu de rendre une valeur vide que personne n'a voulue.
 */
internal open class PasserelleParentMuette : PasserelleParent {
    private fun jamais(nom: String): Nothing =
        error("La passerelle parent ne devait pas recevoir « $nom » dans ce test.")

    override suspend fun etatDuCompte(): EtatDuCompte = jamais("etatDuCompte")

    /**
     * La seule qui réponde d'elle-même : l'appel part dès que l'émulateur n'est pas à l'heure
     * de Paris, ce qu'aucun test d'écran ne choisit. Elle garde le fuseau du compte.
     */
    override suspend fun retenirLeFuseau(fuseau: String): String = "Europe/Paris"
    override suspend fun enfants(): List<ProfilEnfant> = jamais("enfants")
    override suspend fun niveaux(): List<NiveauScolaire> = jamais("niveaux")
    override suspend fun langues(): List<LangueDeLApplication> = jamais("langues")
    override suspend fun documentsLegaux(versions: List<String>): List<DocumentLegal> =
        jamais("documentsLegaux")

    override suspend fun etatDuCode(): EtatDuCodeParental = jamais("etatDuCode")
    override suspend fun etatDAcces(): EtatDAcces = jamais("etatDAcces")
    override suspend fun derniereActivite(idDeLEnfant: String): String? =
        jamais("derniereActivite")

    override suspend fun dernierPositionnement(idDeLEnfant: String): LigneDePositionnement? =
        jamais("dernierPositionnement")

    override suspend fun messages(): List<MessageAuParent> = jamais("messages")
    override suspend fun recoitLesMessages(): Boolean = jamais("recoitLesMessages")
    override suspend fun reglesDesMessages(): ReglesDesMessages = jamais("reglesDesMessages")
    override suspend fun marquerLesMessagesLus(): Unit = jamais("marquerLesMessagesLus")
    override suspend fun choisirLesMessages(dansLApplication: Boolean): Unit =
        jamais("choisirLesMessages")

    override suspend fun enregistrerLeConsentement(
        versionCgu: String,
        versionConfidentialite: String,
    ): Unit = jamais("enregistrerLeConsentement")

    override suspend fun choisirLeCode(nouveau: String, actuel: String?): VerdictDuCode =
        jamais("choisirLeCode")

    override suspend fun verifierLeCode(code: String): VerdictDuCode = jamais("verifierLeCode")
    override suspend fun reinitialiserLeCode(nouveau: String): Unit =
        jamais("reinitialiserLeCode")

    override suspend fun creerUnEnfant(prenom: String, codeDeNiveau: String): String =
        jamais("creerUnEnfant")

    override suspend fun modifierUnEnfant(
        id: String,
        prenom: String,
        codeDeNiveau: String,
    ): Unit = jamais("modifierUnEnfant")

    override suspend fun supprimerUnEnfant(id: String, code: String): VerdictDuCode =
        jamais("supprimerUnEnfant")

    override suspend fun modifierLeProfil(nomAffiche: String?, langue: String): Unit =
        jamais("modifierLeProfil")

    override suspend fun supprimerLeCompte(
        motDeConfirmation: String,
        code: String,
    ): VerdictDuCode = jamais("supprimerLeCompte")
}
