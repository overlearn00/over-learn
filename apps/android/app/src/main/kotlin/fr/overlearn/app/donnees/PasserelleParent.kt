package fr.overlearn.app.donnees

import fr.overlearn.core.api.ErrorKeys
import fr.overlearn.core.parent.DocumentLegal
import fr.overlearn.core.parent.EtatDAcces
import fr.overlearn.core.parent.EtatDuCodeParental
import fr.overlearn.core.parent.EtatDuCompte
import fr.overlearn.core.parent.LangueDeLApplication
import fr.overlearn.core.parent.LigneDActivite
import fr.overlearn.core.parent.LigneDePositionnement
import fr.overlearn.core.parent.LigneDePreferences
import fr.overlearn.core.parent.LigneDeReglage
import fr.overlearn.core.parent.MessageAuParent
import fr.overlearn.core.parent.NiveauScolaire
import fr.overlearn.core.parent.ProfilEnfant
import fr.overlearn.core.parent.ReglesDesMessages
import fr.overlearn.core.parent.VerdictDuCode
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.postgrest.exception.PostgrestRestException
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Order
import io.github.jan.supabase.postgrest.query.filter.FilterOperator
import kotlinx.coroutines.CancellationException
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.JsonNull

/**
 * UN REFUS, RÉDUIT À SA CLÉ DE TEXTE.
 *
 * Le message du serveur — anglais, parfois avec un nom de contrainte — ne doit
 * jamais atteindre un parent. Seule [cle] gouverne l'écran.
 *
 * [diagnostic] ne sert qu'au développeur, et seulement en debug : il porte le
 * nom de l'appel et le code technique, jamais un prénom, une adresse, un
 * identifiant, ni le message du serveur, qui pourrait en porter. iOS a payé
 * cette absence une nuit entière à déduire une cause par élimination.
 */
public class RefusDuServeur(
    public val cle: String,
    public val diagnostic: String? = null,
) : Exception(cle)

/**
 * LA FRONTIÈRE DE L'ESPACE PARENT : un appel par geste, et Postgres décide.
 *
 * Cette interface ne contient AUCUNE règle. Elle ne compte pas les enfants (un
 * trigger le fait, OL002), ne compte pas les essais de code
 * (`verify_parent_pin` le fait), ne compare pas le mot de confirmation
 * (`delete_account` le fait, OL068), ne décide d'aucun droit d'accès
 * (`access_state` le fait). Elle traduit un refus en CLÉ `ui_strings`, et c'est
 * tout ce qu'elle ajoute.
 *
 * POURQUOI UNE INTERFACE alors qu'il n'y aura jamais qu'une implémentation
 * réelle : les modèles d'écran se testent alors sans réseau, et les tests
 * Compose peuvent jouer la porte du code et la suppression du compte sans
 * projet Supabase joignable — ce qui est la seule façon de les jouer du tout.
 *
 * ATTENTION AUX QUATRE RETOURS [VerdictDuCode] : ces appels RÉUSSISSENT quand
 * le code est faux. Voir le commentaire de ce type ; c'est le piège le plus
 * grave du portage.
 */
public interface PasserelleParent {
    // -------------------------------------------------------------- lectures
    public suspend fun etatDuCompte(): EtatDuCompte
    public suspend fun enfants(): List<ProfilEnfant>
    public suspend fun niveaux(): List<NiveauScolaire>
    public suspend fun langues(): List<LangueDeLApplication>
    public suspend fun documentsLegaux(versions: List<String>): List<DocumentLegal>
    public suspend fun etatDuCode(): EtatDuCodeParental
    public suspend fun etatDAcces(): EtatDAcces

    /** Le début de la dernière série, ou `null` si l'enfant n'en a ouvert aucune. */
    public suspend fun derniereActivite(idDeLEnfant: String): String?

    /** Le dernier positionnement terminé, ou `null` si l'enfant n'en a passé aucun. */
    public suspend fun dernierPositionnement(idDeLEnfant: String): LigneDePositionnement?
    public suspend fun messages(): List<MessageAuParent>
    public suspend fun recoitLesMessages(): Boolean
    public suspend fun reglesDesMessages(): ReglesDesMessages

    // ------------------------------------------------------------- écritures
    public suspend fun marquerLesMessagesLus()
    public suspend fun choisirLesMessages(dansLApplication: Boolean)

    public suspend fun enregistrerLeConsentement(versionCgu: String, versionConfidentialite: String)

    /** Rend un STATUT : `set_parent_pin` ne lève pas sur un code actuel faux. */
    public suspend fun choisirLeCode(nouveau: String, actuel: String?): VerdictDuCode

    /** Rend un STATUT : `verify_parent_pin` ne lève pas sur un code faux. */
    public suspend fun verifierLeCode(code: String): VerdictDuCode

    /** Lève OL004 si la connexion a plus de cinq minutes ; aucun compteur ne bouge. */
    public suspend fun reinitialiserLeCode(nouveau: String)

    public suspend fun creerUnEnfant(prenom: String, codeDeNiveau: String): String
    public suspend fun modifierUnEnfant(id: String, prenom: String, codeDeNiveau: String)

    /** Rend un STATUT : `delete_child` ne lève pas sur un code faux (ADR 0055). */
    public suspend fun supprimerUnEnfant(id: String, code: String): VerdictDuCode

    public suspend fun modifierLeProfil(nomAffiche: String?, langue: String)

    /** Rend un STATUT : `delete_account` ne lève pas sur un code faux. */
    public suspend fun supprimerLeCompte(
        motDeConfirmation: String,
        code: String,
    ): VerdictDuCode
}

/**
 * L'IMPLÉMENTATION RÉELLE : PostgREST, avec le jeton DU PARENT.
 *
 * Le jeton n'est posé nulle part dans ce fichier, et c'est volontaire :
 * `supabase-kt` lit la session du greffon Auth avant CHAQUE requête et pose
 * l'en-tête lui-même, en la rafraîchissant si elle a expiré. C'est une
 * différence réelle avec iOS, où `SupabaseParentGateway` relit le jeton à
 * chaque appel — là-bas, un en-tête figé à la construction aurait déconnecté le
 * parent au bout d'une heure, au milieu d'un geste.
 *
 * Ce qu'il faut tout de même savoir : si la session a disparu, PostgREST répond
 * avec `auth.uid()` nul, la RLS ne rend rien et les fonctions lèvent
 * « Connexion requise ». L'écran racine ramène alors à la connexion, parce
 * qu'il suit `SessionStatus` — pas parce que ce fichier l'aurait deviné.
 */
public class PasserelleParentSupabase(
    private val client: SupabaseClient,
) : PasserelleParent {

    // ------------------------------------------------------------ plomberie

    /**
     * Un refus de PostgREST, traduit. Le SQLSTATE devient la clé, et nos codes
     * OL001…OL071 arrivent intacts.
     *
     * [CancellationException] N'EST PAS UNE ERREUR : c'est une coroutine qu'on
     * annule (l'écran quitté, par exemple). L'attraper et la traduire en
     * message afficherait « Quelque chose n'a pas fonctionné » à un parent qui
     * vient simplement d'appuyer sur Retour — et casserait l'annulation, que
     * Kotlin propage par cette exception.
     */
    private suspend fun <T> appel(nom: String, bloc: suspend () -> T): T =
        executerOuRefuser(nom, bloc)

    /** Les paramètres d'une fonction SQL, `null` compris (`p_current_pin`). */
    private fun parametres(vararg paires: Pair<String, String?>): JsonObject =
        JsonObject(paires.associate { (cle, valeur) ->
            cle to (valeur?.let { JsonPrimitive(it) } ?: JsonNull)
        })

    private suspend inline fun <reified T> fonction(
        nom: String,
        parametres: JsonObject? = null,
    ): T = appel(nom) {
        val reponse = if (parametres == null) {
            client.postgrest.rpc(nom)
        } else {
            client.postgrest.rpc(nom, parametres)
        }
        reponse.decodeAs<T>()
    }

    /** Le statut rendu par les quatre fonctions à code parental. */
    private suspend fun statut(nom: String, parametres: JsonObject): VerdictDuCode =
        VerdictDuCode.depuisLeStatut(fonction<String>(nom, parametres))

    // -------------------------------------------------------------- lectures

    override suspend fun etatDuCompte(): EtatDuCompte = fonction("account_state")

    override suspend fun enfants(): List<ProfilEnfant> = fonction("children_for_device")

    // TOUS LES NIVEAUX, FERMÉS COMPRIS, avec leur drapeau : `niveauxProposes`
    // écarte les fermés, sauf celui que l'enfant porte déjà.
    override suspend fun niveaux(): List<NiveauScolaire> = appel("school_levels") {
        client.from("school_levels").select(Columns.list("code", "label", "is_active")) {
            order("sort_order", Order.ASCENDING)
        }.decodeList()
    }

    override suspend fun langues(): List<LangueDeLApplication> = appel("languages") {
        client.from("languages").select(Columns.list("code", "label")) {
            filter { eq("is_active", true) }
            order("sort_order", Order.ASCENDING)
        }.decodeList()
    }

    override suspend fun documentsLegaux(versions: List<String>): List<DocumentLegal> =
        appel("legal_documents") {
            client.from("legal_documents")
                .select(Columns.list("doc_type", "version", "title")) {
                    filter { isIn("version", versions) }
                }.decodeList()
        }

    override suspend fun etatDuCode(): EtatDuCodeParental = fonction("parent_pin_state")

    override suspend fun etatDAcces(): EtatDAcces = fonction("access_state")

    // Les deux lectures d'`attempt_sessions` ne filtrent pas sur le parent : la
    // RLS le fait, et l'identifiant vient d'un profil déjà rendu par
    // `children_for_device`, qui porte ce filtre dans son corps.
    override suspend fun derniereActivite(idDeLEnfant: String): String? =
        appel("attempt_sessions.last") {
            client.from("attempt_sessions").select(Columns.list("started_at")) {
                filter { eq("child_id", idDeLEnfant) }
                order("started_at", Order.DESCENDING)
                limit(1)
            }.decodeList<LigneDActivite>().firstOrNull()?.debut
        }

    override suspend fun dernierPositionnement(idDeLEnfant: String): LigneDePositionnement? =
        appel("attempt_sessions.placement") {
            client.from("attempt_sessions").select(Columns.list("result", "ended_at")) {
                filter {
                    eq("child_id", idDeLEnfant)
                    eq("kind", "placement")
                    filterNot("ended_at", FilterOperator.IS, "null")
                }
                order("ended_at", Order.DESCENDING)
                limit(1)
            }.decodeList<LigneDePositionnement>().firstOrNull()
        }

    override suspend fun messages(): List<MessageAuParent> = appel("notifications") {
        client.from("notifications")
            .select(Columns.list("id", "kind", "payload", "created_at", "read_at")) {
                order("created_at", Order.DESCENDING)
                limit(MESSAGES_AU_PLUS)
            }.decodeList()
    }

    override suspend fun recoitLesMessages(): Boolean {
        val parent = idDuParent("recoitLesMessages")
        return appel("parents.notification_prefs") {
            client.from("parents").select(Columns.list("notification_prefs")) {
                filter { eq("id", parent) }
            }.decodeList<LigneDePreferences>().firstOrNull()?.dansLApplication ?: true
        }
    }

    override suspend fun reglesDesMessages(): ReglesDesMessages = appel("app_settings") {
        ReglesDesMessages.depuis(
            client.from("app_settings").select(Columns.list("key", "value")) {
                filter {
                    isIn(
                        "key",
                        listOf(
                            ReglesDesMessages.CLE_DEBUT,
                            ReglesDesMessages.CLE_FIN,
                            ReglesDesMessages.CLE_MAXIMUM,
                        ),
                    )
                }
            }.decodeList<LigneDeReglage>(),
        )
    }

    private fun idDuParent(nom: String): String = client.auth.currentUserOrNull()?.id
        ?: throw RefusDuServeur(ErrorKeys.GENERIC, "$nom → aucune session")

    // ------------------------------------------------------------- écritures

    override suspend fun marquerLesMessagesLus() {
        appel("mark_notifications_read") { client.postgrest.rpc("mark_notifications_read") }
    }

    override suspend fun choisirLesMessages(dansLApplication: Boolean) {
        val parent = idDuParent("choisirLesMessages")
        appel("parents.notification_prefs.update") {
            // `email` reste à faux, comme sur le web : aucun courriel n'est
            // envoyé tant que le produit n'en envoie pas. Et on relit la ligne,
            // pour la même raison que `modifierUnEnfant`.
            client.from("parents")
                .update(
                    PreferencesAEcrire(
                        JsonObject(
                            mapOf(
                                "in_app" to JsonPrimitive(dansLApplication),
                                "email" to JsonPrimitive(false),
                            ),
                        ),
                    ),
                ) {
                    select(Columns.list("id"))
                    single()
                    filter { eq("id", parent) }
                }
                .decodeAs<LigneId>()
        }
    }

    @Serializable
    private data class PreferencesAEcrire(val notification_prefs: JsonObject)

    override suspend fun enregistrerLeConsentement(
        versionCgu: String,
        versionConfidentialite: String,
    ) {
        // Les deux versions sont RE-VÉRIFIÉES par la base : si un nouveau texte
        // est publié pendant que l'écran est ouvert, l'enregistrement est
        // refusé (OL005) au lieu de tracer un accord sur un texte que personne
        // n'a lu.
        fonction<String>(
            "record_consent",
            parametres(
                "p_terms_version" to versionCgu,
                "p_privacy_version" to versionConfidentialite,
            ),
        )
    }

    override suspend fun choisirLeCode(nouveau: String, actuel: String?): VerdictDuCode =
        statut(
            "set_parent_pin",
            parametres("p_new_pin" to nouveau, "p_current_pin" to actuel),
        )

    override suspend fun verifierLeCode(code: String): VerdictDuCode =
        statut("verify_parent_pin", parametres("p_pin" to code))

    override suspend fun reinitialiserLeCode(nouveau: String) {
        val statut = fonction<String>(
            "reset_parent_pin",
            parametres("p_new_pin" to nouveau),
        )
        // La fonction ne rend que 'ok' ; tout autre retour est une anomalie, et
        // se taire serait dire au parent que son code a changé alors que non.
        if (statut != "ok") {
            throw RefusDuServeur(ErrorKeys.GENERIC, "reset_parent_pin → « $statut »")
        }
    }

    @Serializable
    private data class NouvelEnfant(
        val parent_id: String,
        val first_name: String,
        val level_code: String,
    )

    @Serializable
    private data class EnfantModifie(val first_name: String, val level_code: String)

    @Serializable
    private data class LigneId(val id: String)

    override suspend fun creerUnEnfant(prenom: String, codeDeNiveau: String): String {
        val parent = client.auth.currentUserOrNull()?.id
            ?: throw RefusDuServeur(ErrorKeys.GENERIC, "creerUnEnfant → aucune session")
        return appel("children.insert") {
            // `parent_id` est écrit, et la politique `children_owner_insert` le
            // revérifie (`parent_id = auth.uid()`). LA LIMITE, elle, est un
            // trigger : l'application ne compte rien (OL002).
            client.from("children")
                .insert(NouvelEnfant(parent, prenom, codeDeNiveau)) { select(Columns.list("id")) }
                .decodeSingle<LigneId>().id
        }
    }

    override suspend fun modifierUnEnfant(id: String, prenom: String, codeDeNiveau: String) {
        appel("children.update") {
            // Aucune clause sur `parent_id` : c'est `children_owner_update` qui
            // la porte, et l'écrire ici laisserait croire que c'est elle qui
            // protège.
            //
            // ON RELIT LA LIGNE ÉCRITE, ET C'EST TOUT L'INTÉRÊT. PostgREST
            // répond 204 No Content à un UPDATE qui ne touche AUCUNE ligne :
            // pas d'erreur, pas de corps. Sans `select` ni `single`, l'appel
            // réussissait donc quand la politique avait caché la ligne, et
            // l'application affichait « Profil enregistré. » pour un refus —
            // le défaut qu'iOS a corrigé dans son lot D. Une écriture qui ne
            // lit pas son propre verdict est un mensonge en attente.
            //
            // `single()` transforme « zéro ligne » en PGRST116, qu'ErrorKeys
            // traduit par « cet élément n'est pas à vous ».
            client.from("children")
                .update({
                    set("first_name", prenom)
                    set("level_code", codeDeNiveau)
                }) {
                    select(Columns.list("id"))
                    single()
                    filter { eq("id", id) }
                }
                .decodeAs<LigneId>()
        }
    }

    override suspend fun supprimerUnEnfant(id: String, code: String): VerdictDuCode =
        // PAS de `delete from children` : le privilège DELETE a été retiré à
        // `authenticated` (ADR 0055), justement pour qu'il n'existe qu'un
        // chemin, et que ce chemin demande le code parental.
        statut("delete_child", parametres("p_child_id" to id, "p_pin" to code))

    override suspend fun modifierLeProfil(nomAffiche: String?, langue: String) {
        val parent = client.auth.currentUserOrNull()?.id
            ?: throw RefusDuServeur(ErrorKeys.GENERIC, "modifierLeProfil → aucune session")
        appel("parents.update") {
            // Les deux SEULES colonnes qu'un parent peut écrire : le privilège
            // UPDATE de `parents` est restreint à celles-là en base. Et on relit
            // la ligne, pour la même raison que `modifierUnEnfant`.
            client.from("parents")
                .update({
                    set("display_name", nomAffiche?.takeIf { it.isNotBlank() })
                    set("locale", langue)
                }) {
                    select(Columns.list("id"))
                    single()
                    filter { eq("id", parent) }
                }
                .decodeAs<LigneId>()
        }
    }

    override suspend fun supprimerLeCompte(
        motDeConfirmation: String,
        code: String,
    ): VerdictDuCode {
        val parent = client.auth.currentUserOrNull()?.id
            ?: throw RefusDuServeur(ErrorKeys.GENERIC, "supprimerLeCompte → aucune session")
        return statut(
            "delete_account",
            parametres(
                "p_parent_id" to parent,
                "p_confirmation" to motDeConfirmation,
                "p_pin" to code,
            ),
        )
    }

    private companion object {
        /** Comme la page des messages du web. */
        const val MESSAGES_AU_PLUS: Long = 50
    }
}

/**
 * UN APPEL À LA BASE, ET SON REFUS TRADUIT EN CLÉ — pour les deux passerelles.
 *
 * Le SQLSTATE devient la clé, et nos codes OL001…OL071 arrivent intacts. Cette
 * fonction est partagée par l'espace parent et le mode enfant : deux copies
 * auraient fini par diverger, et c'est le seul endroit du client qui décide ce
 * qu'un refus du serveur DEVIENT à l'écran.
 *
 * [CancellationException] N'EST PAS UNE ERREUR : c'est une coroutine qu'on
 * annule (l'écran quitté, par exemple). L'attraper et la traduire en message
 * afficherait « Quelque chose n'a pas fonctionné » à quelqu'un qui vient
 * simplement d'appuyer sur Retour — et casserait l'annulation, que Kotlin
 * propage par cette exception.
 */
internal suspend fun <T> executerOuRefuser(nom: String, bloc: suspend () -> T): T = try {
    bloc()
} catch (annulation: CancellationException) {
    throw annulation
} catch (refus: PostgrestRestException) {
    throw RefusDuServeur(
        cle = ErrorKeys.dbErrorKey(refus.code),
        diagnostic = "$nom → ${refus.code ?: "sans code"}",
    )
} catch (panne: Exception) {
    // Réseau coupé, transport, réponse illisible : ce n'est la faute de
    // personne et ce n'est pas un refus. Clé générique, détail au journal.
    throw RefusDuServeur(
        cle = ErrorKeys.GENERIC,
        diagnostic = "$nom → ${panne::class.simpleName}",
    )
}
