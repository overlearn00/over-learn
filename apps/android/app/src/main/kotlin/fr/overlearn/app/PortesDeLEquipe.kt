package fr.overlearn.app

import fr.overlearn.app.donnees.FichiersDeLAppareil
import fr.overlearn.app.donnees.PasserelleDImages
import fr.overlearn.app.donnees.PasserelleDuSite
import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.core.admin.PorteDuSecondFacteur

/**
 * CE QUE L'ADMINISTRATION DEMANDE AU MONDE EXTÉRIEUR, ET RIEN DE PLUS (ADR 0094).
 *
 * [AppContainer] y répond avec le vrai serveur. Les tests d'interface y répondent avec
 * des contenus fictifs, en mémoire : l'administration entière se joue alors sur un
 * émulateur, sans réseau, sans compte et sans clé.
 */
public interface PortesDeLEquipe {
    public val passerelleEquipe: PasserelleEquipe?
    public val porteDuSecondFacteur: PorteDuSecondFacteur?

    /** Pour l'illustration d'un aperçu. */
    public val passerelleEnfant: PasserelleEnfant?
    public val passerelleDImages: PasserelleDImages?
    public val passerelleDuSite: PasserelleDuSite?
    public val fichiersDeLAppareil: FichiersDeLAppareil
    public val urlDuSite: String

    /** L'identifiant du membre connecté : retirer son propre rôle fait quitter l'écran. */
    public fun membreConnecte(): String?
}
