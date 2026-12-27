package fr.overlearn.app

import android.content.Context
import fr.overlearn.app.config.Environnement
import fr.overlearn.app.donnees.Authentification
import fr.overlearn.app.donnees.CoffreKeystore
import fr.overlearn.app.donnees.CoffreSecurise
import fr.overlearn.app.donnees.FichiersDeLAppareil
import fr.overlearn.app.donnees.FichiersDuSysteme
import fr.overlearn.app.donnees.PasserelleDImages
import fr.overlearn.app.donnees.PasserelleDImagesSupabase
import fr.overlearn.app.donnees.PasserelleDuSite
import fr.overlearn.app.donnees.PasserelleDuSiteHttp
import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.PasserelleEnfantSupabase
import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.PasserelleEquipeSupabase
import fr.overlearn.app.donnees.PasserelleParent
import fr.overlearn.app.donnees.PasserelleParentSupabase
import fr.overlearn.app.donnees.Reglages
import fr.overlearn.app.donnees.SecondFacteurSupabase
import fr.overlearn.app.donnees.SessionDansLeCoffre
import fr.overlearn.app.donnees.creerClientSupabase
import fr.overlearn.app.i18n.CacheDeTextes
import fr.overlearn.app.i18n.PasserelleDeTextes
import fr.overlearn.app.i18n.PasserelleSupabase
import fr.overlearn.app.i18n.ReplisEmbarques
import fr.overlearn.app.donnees.PasserelleVisiteur
import fr.overlearn.app.donnees.PasserelleVisiteurSupabase
import fr.overlearn.core.admin.AdresseDuSite
import fr.overlearn.core.admin.PorteDuSecondFacteur
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.auth.auth

/**
 * L'INJECTION DE DÉPENDANCES, À LA MAIN — et c'est une décision (ADR 0070).
 *
 * Hilt coûte un traitement d'annotations à chaque compilation, une couche de
 * code généré à lire quand une injection échoue, et une dépendance de plus à
 * suivre. Cette application a SIX objets de longue vie. Les voici. Quand il
 * en faudra quarante, la question se reposera.
 *
 * `environnement.estConfigure` est faux quand `local.properties` n'a pas été
 * rempli : il n'y a alors ni client ni authentification, et l'application
 * affiche un écran qui le dit. Elle ne plante pas au démarrage.
 */
public class AppContainer(contexte: Context) : PortesDeLEquipe {

    public val environnement: Environnement = Environnement.depuisLeBuild()

    public val reglages: Reglages = Reglages(contexte)

    private val coffre: CoffreSecurise = CoffreKeystore(
        contexte.getSharedPreferences("coffre", Context.MODE_PRIVATE),
    )

    public val client: SupabaseClient? =
        if (environnement.estConfigure) {
            creerClientSupabase(environnement, SessionDansLeCoffre(coffre))
        } else {
            null
        }

    public val authentification: Authentification? = client?.let { Authentification(it) }

    public val passerelleDeTextes: PasserelleDeTextes? = client?.let { PasserelleSupabase(it) }

    /**
     * La passerelle de l'espace parent. Elle parle avec le jeton DU PARENT —
     * c'est `supabase-kt` qui le pose, en le rafraîchissant — alors que la
     * passerelle des textes ci-dessus parle avec la clé publiable, parce que
     * `ui_strings` se lit sans session. Les confondre rendrait un espace parent
     * vide : sans session, `auth.uid()` est nul et la RLS ne rend rien.
     */
    /**
     * LA PASSERELLE DU MODE ENFANT. Même client, mêmes droits : c'est le jeton
     * du PARENT connecté qui porte les lectures de l'enfant, puisqu'un enfant
     * n'a pas de compte. La RLS ne rend donc que ce qui appartient à cette
     * famille, et `daily_exercise` refuse un profil d'un autre compte.
     */
    override val passerelleEnfant: PasserelleEnfant? = client?.let { PasserelleEnfantSupabase(it) }

    public val passerelleParent: PasserelleParent? = client?.let { PasserelleParentSupabase(it) }

    /**
     * L'ADMINISTRATION (ADR 0092). Même client, même jeton : celui du membre
     * d'équipe connecté. Aucune clé de service n'entre dans l'application.
     */
    override val passerelleEquipe: PasserelleEquipe? = client?.let { PasserelleEquipeSupabase(it) }

    /** Les images de l'équipe : le seau privé, avec le même jeton. */
    override val passerelleDImages: PasserelleDImages? = client?.let { PasserelleDImagesSupabase(it) }

    /**
     * Les gestes qui exigent une clé secrète passent par le site, qui la garde (lot A5).
     * `null` : aucune adresse en HTTPS n'est réglée, et les écrans le disent.
     */
    override val passerelleDuSite: PasserelleDuSite? = client?.let { ouvert ->
        AdresseDuSite.lire(environnement.urlDuSite)?.let { PasserelleDuSiteHttp(ouvert, it) }
    }

    /** Les fichiers qu'un membre de l'équipe désigne, pour importer ou exporter. */
    override val fichiersDeLAppareil: FichiersDeLAppareil = FichiersDuSysteme(contexte.contentResolver)

    override val porteDuSecondFacteur: PorteDuSecondFacteur? =
        client?.let { SecondFacteurSupabase(it) }

    override val urlDuSite: String get() = environnement.urlDuSite

    override fun membreConnecte(): String? = client?.auth?.currentUserOrNull()?.id

    /** Ce qui se lit sans compte : inscription, démonstration, textes légaux. */
    public val passerelleVisiteur: PasserelleVisiteur? =
        client?.let { PasserelleVisiteurSupabase(it, environnement) }

    public val cacheDeTextes: CacheDeTextes = CacheDeTextes(contexte)

    public val replisEmbarques: ReplisEmbarques = ReplisEmbarques(contexte)
}
