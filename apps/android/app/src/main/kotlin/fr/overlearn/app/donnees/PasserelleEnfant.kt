package fr.overlearn.app.donnees

import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.enfant.ConfortDeLecture
import fr.overlearn.core.enfant.EntreeDeBibliotheque
import fr.overlearn.core.enfant.ExerciceDuJour
import fr.overlearn.core.enfant.LigneDExercice
import fr.overlearn.core.enfant.LigneDeBibliotheque
import fr.overlearn.core.enfant.LigneDeConfort
import fr.overlearn.core.enfant.LigneDePage
import fr.overlearn.core.enfant.LigneDeProfilDeLecture
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.enfant.PageDeRessource
import fr.overlearn.core.enfant.ResultatDeTentative
import fr.overlearn.core.enfant.SerieDEntrainement
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.core.enfant.TypeDeRessource
import fr.overlearn.core.enfant.VueDeSerie
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.parent.EtatDAcces
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.postgrest.from
import io.github.jan.supabase.postgrest.postgrest
import io.github.jan.supabase.postgrest.query.Columns
import io.github.jan.supabase.postgrest.query.Order
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * CE QUE LE MODE ENFANT DEMANDE À LA BASE — et rien de plus.
 *
 * Elle lit : le droit d'accès, les matières, l'exercice du jour, de quoi savoir
 * ce qui est jouable au niveau de l'enfant, et LA SÉRIE EN COURS. Elle écrit
 * trois choses, et aucune ne décide : ouvrir une série, enregistrer une
 * réponse, clore une série.
 *
 * CE QU'ELLE NE FAIT PAS, parce que la base le fait : elle ne choisit pas les
 * types de questions d'après le genre de la série, elle ne conclut pas qu'une
 * question est réglée, elle ne cherche pas la question en cours, et elle
 * n'envoie jamais « j'ai bon » — elle envoie le choix coché, et lit ce que
 * `record_attempt` répond.
 */
public interface PasserelleEnfant {
    public suspend fun etatDAcces(): EtatDAcces
    public suspend fun matieres(): List<Matiere>
    public suspend fun exerciceDuJour(idDeLEnfant: String): ExerciceDuJour

    /**
     * Combien de questions MONTRABLES pour ce niveau, cette matière et ces
     * types. Voir l'implémentation pour la raison du mot « montrables ».
     */
    public suspend fun compterLesQuestions(
        codeDeNiveau: String,
        codeDeMatiere: String?,
        types: List<TypeDExercice>,
        langue: String,
    ): Int

    /** La série en entier : ses questions publiées, leur état, celle en cours. */
    public suspend fun serie(idDeLaSerie: String, locale: OverlearnLocale): SerieDEntrainement

    /** Ouvrir une série, et rendre son identifiant. */
    public suspend fun ouvrirUneSerie(
        idDeLEnfant: String,
        genre: String,
        codeDeMatiere: String?,
    ): String

    /** Enregistrer une réponse. Le retour dit ce que la base a décidé. */
    public suspend fun repondre(
        idDeLaSerie: String,
        idDeLaQuestion: String,
        idDuChoix: String,
        millisecondes: Int?,
    ): ResultatDeTentative

    /** La bonne réponse d'une question DÉJÀ réglée, ou `null`. */
    public suspend fun bonneReponse(idDeLaSerie: String, idDeLaQuestion: String): String?

    /** Les chiffres de la fin, comptés par la base. */
    public suspend fun chiffres(idDeLEnfant: String, idDeLaSerie: String?): ChiffresDeLEnfant

    /** Clore la série. La date de fin est posée par la base, sur l'heure
     *  applicative. */
    public suspend fun cloreLaSerie(idDeLaSerie: String)

    // ----------------------------------------------------------- la lecture

    /**
     * La bibliothèque de l'enfant : la liste, filtrée PAR LA BASE, avec
     * l'avancement déjà joint.
     */
    public suspend fun bibliotheque(
        idDeLEnfant: String,
        type: TypeDeRessource?,
        codeDeMatiere: String?,
        locale: OverlearnLocale,
    ): List<EntreeDeBibliotheque>

    /** Les lectures à reprendre, dans l'ordre que la base décide. */
    public suspend fun reprendreLaLecture(
        idDeLEnfant: String,
        locale: OverlearnLocale,
    ): List<EntreeDeBibliotheque>

    /** Les pages d'une ressource, DÉCOUPÉES PAR LA BASE. */
    public suspend fun pages(
        type: TypeDeRessource,
        idDeLaRessource: String,
        locale: OverlearnLocale,
    ): List<PageDeRessource>

    /** Le confort de lecture enregistré sur le profil de l'enfant. */
    public suspend fun confortDeLecture(idDeLEnfant: String): ConfortDeLecture

    /**
     * Enregistrer le confort demandé, et rendre CE QUE LA BASE A RETENU — ou
     * `null` quand elle n'a touché aucune ligne.
     */
    public suspend fun enregistrerLeConfort(
        idDeLEnfant: String,
        confort: ConfortDeLecture,
    ): ConfortDeLecture?

    /** Noter la page atteinte. */
    public suspend fun noterLaPage(
        idDeLEnfant: String,
        type: TypeDeRessource,
        idDeLaRessource: String,
        page: Int,
        locale: OverlearnLocale,
    )
}

public class PasserelleEnfantSupabase(
    private val client: SupabaseClient,
) : PasserelleEnfant {

    private suspend fun <T> appel(nom: String, bloc: suspend () -> T): T =
        executerOuRefuser(nom, bloc)

    override suspend fun etatDAcces(): EtatDAcces = appel("access_state") {
        client.postgrest.rpc("access_state").decodeAs()
    }

    override suspend fun matieres(): List<Matiere> = appel("subjects") {
        client.from("subjects").select(Columns.list("code", "label", "short_label")) {
            filter { eq("is_active", true) }
            order("sort_order", Order.ASCENDING)
        }.decodeList()
    }

    override suspend fun exerciceDuJour(idDeLEnfant: String): ExerciceDuJour =
        appel("daily_exercise") {
            client.postgrest.rpc(
                "daily_exercise",
                JsonObject(mapOf("p_child_id" to JsonPrimitive(idDeLEnfant))),
            ).decodeAs()
        }

    /**
     * POURQUOI ON LIT LES LIGNES AU LIEU DE DEMANDER UN COMPTE AU SERVEUR.
     *
     * PostgREST sait compter (`count=exact`), et ce serait moins d'octets. Mais
     * il compterait des LIGNES, quand l'écran annonce des QUESTIONS : une
     * question publiée dont le contenu n'a ni consigne ni réponses dans aucune
     * langue existe en base et n'est affichable nulle part. Le web et iOS la
     * écartent à la lecture ; un compte serveur l'inclurait, et l'écran
     * promettrait « 5 questions » pour une série qui en montrerait 4.
     *
     * On ne lit donc que `id` et `content` — ni jointure, ni explication, ni
     * texte rattaché — et on compte ce qui est montrable dans la langue de
     * l'affichage.
     *
     * LES TROIS FILTRES VIENNENT DU SERVEUR ET NE SONT PAS REFAITS ICI : statut
     * publié, fenêtre de publication, niveau. La fenêtre emploie `now()` et non
     * `app_now()`, mot pour mot comme le web : le décalage d'un compte de test
     * sert à simuler des jours pour les séries et les badges, pas à sortir un
     * contenu avant l'heure décidée par Aïda.
     */
    override suspend fun compterLesQuestions(
        codeDeNiveau: String,
        codeDeMatiere: String?,
        types: List<TypeDExercice>,
        langue: String,
    ): Int = appel("exercises") {
        client.from("exercises").select(Columns.list("id", "content")) {
            filter {
                eq("status", "published")
                or {
                    exact("publish_at", null)
                    lte("publish_at", "now")
                }
                eq("level_code", codeDeNiveau)
                if (!codeDeMatiere.isNullOrEmpty()) eq("subject_code", codeDeMatiere)
                if (types.isNotEmpty()) isIn("type", types.map { it.code })
            }
        }.decodeList<LigneDExercice>().count { it.montrable(langue) }
    }

    // -------------------------------------------------------------- la série

    /**
     * UNE SEULE LECTURE POUR TOUT L'ÉCRAN DE SÉRIE.
     *
     * `practice_session_view` rend la ligne de la série, ses questions
     * publiées, leur état et celle qui est en cours. C'étaient trois lectures
     * et trois conclusions tirées côté client ; les conclusions sont parties en
     * SQL (migration `20261209120000`). La langue est le SEUL choix qui reste
     * ici.
     */
    override suspend fun serie(
        idDeLaSerie: String,
        locale: OverlearnLocale,
    ): SerieDEntrainement = appel("practice_session_view") {
        client.postgrest.rpc(
            "practice_session_view",
            JsonObject(mapOf("p_session_id" to JsonPrimitive(idDeLaSerie))),
        ).decodeAs<VueDeSerie>().dansLaLangue(locale)
    }

    /**
     * PAS DE `p_level_code` : depuis la migration
     * `20261129110000_skip_unpublished_and_level_from_child.sql`, le niveau
     * vient de `children.level_code`, et un niveau annoncé différent est refusé
     * (OL069). L'annoncer serait rendre à la base ce qu'elle sait déjà, et une
     * valeur que le client POURRAIT forger — or le niveau de la série choisit
     * les questions posées.
     */
    override suspend fun ouvrirUneSerie(
        idDeLEnfant: String,
        genre: String,
        codeDeMatiere: String?,
    ): String = appel("start_attempt_session") {
        client.postgrest.rpc(
            "start_attempt_session",
            JsonObject(
                mapOf(
                    "p_child_id" to JsonPrimitive(idDeLEnfant),
                    "p_kind" to JsonPrimitive(genre),
                    "p_subject_code" to
                        (codeDeMatiere?.takeIf { it.isNotEmpty() }?.let { JsonPrimitive(it) }
                            ?: JsonNull),
                ),
            ),
        ).decodeAs()
    }

    /**
     * RÉPONDRE — et la règle du saut reste en base.
     *
     * Le web reconnaissait OL012 et rappelait `record_attempt` avec
     * `p_outcome = 'skipped'` : une règle de produit écrite en TypeScript, donc
     * à réécrire en Swift puis en Kotlin, avec la reconnaissance du code
     * d'erreur — et un enfant qui perd sa série entière le jour où l'un des
     * trois l'oublie. `p_skip_if_unpublished` porte la règle en base : un
     * appel, une transaction, et un retour qui dit `outcome = 'skipped'`.
     *
     * Le temps annoncé sert au confort de lecture du parent, jamais à accorder
     * quoi que ce soit : une valeur absurde est bornée en base.
     */
    override suspend fun repondre(
        idDeLaSerie: String,
        idDeLaQuestion: String,
        idDuChoix: String,
        millisecondes: Int?,
    ): ResultatDeTentative = appel("record_attempt") {
        client.postgrest.rpc(
            "record_attempt",
            JsonObject(
                mapOf(
                    "p_session_id" to JsonPrimitive(idDeLaSerie),
                    "p_exercise_id" to JsonPrimitive(idDeLaQuestion),
                    "p_choice_id" to JsonPrimitive(idDuChoix),
                    "p_item_index" to JsonPrimitive(0),
                    "p_hints_used" to JsonPrimitive(0),
                    "p_client_elapsed_ms" to
                        (millisecondes?.let { JsonPrimitive(it) } ?: JsonNull),
                    "p_outcome" to JsonPrimitive("answered"),
                    "p_skip_if_unpublished" to JsonPrimitive(true),
                ),
            ),
        ).decodeAs()
    }

    /**
     * LA BONNE RÉPONSE NE SE LIT PAS DANS UNE COLONNE.
     *
     * `correct_choice_id` n'est lisible par aucun client, et
     * `practice_session_view` ne le rend pas davantage.
     * `settled_exercise_answer` ne répond que sur une question DÉJÀ réglée dans
     * CETTE série : un `null` est donc un cas normal — la base a refusé de
     * dire, et l'écran n'a rien à afficher.
     */
    override suspend fun bonneReponse(
        idDeLaSerie: String,
        idDeLaQuestion: String,
    ): String? = appel("settled_exercise_answer") {
        client.postgrest.rpc(
            "settled_exercise_answer",
            JsonObject(
                mapOf(
                    "p_session_id" to JsonPrimitive(idDeLaSerie),
                    "p_exercise_id" to JsonPrimitive(idDeLaQuestion),
                ),
            ),
        ).decodeAs<String?>()
    }

    override suspend fun chiffres(
        idDeLEnfant: String,
        idDeLaSerie: String?,
    ): ChiffresDeLEnfant = appel("child_metrics") {
        client.postgrest.rpc(
            "child_metrics",
            JsonObject(
                mapOf(
                    "p_child_id" to JsonPrimitive(idDeLEnfant),
                    "p_session_id" to
                        (idDeLaSerie?.let { JsonPrimitive(it) } ?: JsonNull),
                ),
            ),
        ).decodeAs()
    }

    /**
     * `end_attempt_session(p_session_id, p_result jsonb)` : un objet vide,
     * comme le web. Rien n'est calculé par le client pour y entrer, et la
     * fonction ne rend rien qui nous serve.
     */
    override suspend fun cloreLaSerie(idDeLaSerie: String) {
        appel("end_attempt_session") {
            client.postgrest.rpc(
                "end_attempt_session",
                JsonObject(
                    mapOf(
                        "p_session_id" to JsonPrimitive(idDeLaSerie),
                        "p_result" to JsonObject(emptyMap()),
                    ),
                ),
            )
        }
    }

    // ------------------------------------------------------------- la lecture

    /**
     * LES FILTRES PARTENT EN ARGUMENTS, ET LA BASE FILTRE.
     *
     * `child_library` compose la liste des deux tables, la trie et joint
     * l'avancement. Filtrer après coup sur l'appareil reviendrait à transporter
     * la bibliothèque entière pour en jeter la moitié, et à trier deux fois —
     * une fois bien, une fois autrement.
     */
    override suspend fun bibliotheque(
        idDeLEnfant: String,
        type: TypeDeRessource?,
        codeDeMatiere: String?,
        locale: OverlearnLocale,
    ): List<EntreeDeBibliotheque> = appel("child_library") {
        client.postgrest.rpc(
            "child_library",
            JsonObject(
                mapOf(
                    "p_child_id" to JsonPrimitive(idDeLEnfant),
                    "p_subject_code" to (codeDeMatiere?.let(::JsonPrimitive) ?: JsonNull),
                    "p_resource_type" to (type?.code?.let(::JsonPrimitive) ?: JsonNull),
                    "p_lang" to JsonPrimitive(locale.code),
                ),
            ),
        ).decodeList<LigneDeBibliotheque>().mapNotNull { it.localisee(locale) }
    }

    /**
     * `resume_reading` rend MOINS de colonnes que `child_library` : ni résumé,
     * ni niveau, ni « terminé ». Les champs absents prennent donc leur défaut à
     * la lecture — ils ne sont pas devinés : la bande « Reprendre » n'affiche
     * que le titre et l'avancement, et le reste vient de la bibliothèque quand
     * l'enfant y revient.
     */
    override suspend fun reprendreLaLecture(
        idDeLEnfant: String,
        locale: OverlearnLocale,
    ): List<EntreeDeBibliotheque> = appel("resume_reading") {
        client.postgrest.rpc(
            "resume_reading",
            JsonObject(mapOf("p_child_id" to JsonPrimitive(idDeLEnfant))),
        ).decodeList<LigneDeBibliotheque>().mapNotNull { it.localisee(locale) }
    }

    /**
     * LE DÉCOUPAGE EN PAGES EST CELUI DE LA BASE, et le numéro de page aussi :
     * c'est la condition pour que « page 2 sur 3 » désigne le même passage sur
     * le web, sur iOS et ici. Aucun texte n'est coupé dans ce fichier.
     */
    override suspend fun pages(
        type: TypeDeRessource,
        idDeLaRessource: String,
        locale: OverlearnLocale,
    ): List<PageDeRessource> = appel("resource_pages") {
        client.postgrest.rpc(
            "resource_pages",
            JsonObject(
                mapOf(
                    "p_resource_type" to JsonPrimitive(type.code),
                    "p_resource_id" to JsonPrimitive(idDeLaRessource),
                    "p_lang" to JsonPrimitive(locale.code),
                ),
            ),
        ).decodeList<LigneDePage>().map { it.localisee(locale) }
    }

    /**
     * UNE COLONNE, ET RIEN D'AUTRE : cet écran n'a pas besoin du prénom ni du
     * niveau, et ne doit donc pas les rapporter. La RLS vérifie la filiation ;
     * une ligne absente laisse le confort par défaut, parce qu'un enfant qui
     * n'a jamais rien réglé doit quand même pouvoir lire.
     */
    override suspend fun confortDeLecture(idDeLEnfant: String): ConfortDeLecture =
        appel("children.reading_preferences") {
            client.from("children").select(Columns.list("reading_preferences")) {
                filter { eq("id", idDeLEnfant) }
                limit(1)
            }.decodeList<LigneDeProfilDeLecture>()
                .firstOrNull()?.confort?.confort() ?: ConfortDeLecture.DEFAUT
        }

    /**
     * ON ENVOIE LA VALEUR DEMANDÉE, ET ON AFFICHE CELLE QUI REVIENT.
     *
     * `set_reading_preferences` ramène un nombre hors bornes et refuse une
     * police hors liste (ADR 0059), puis rend la ligne telle qu'elle est
     * désormais stockée. Lire ce retour, c'est la seule façon de montrer à
     * l'enfant ce qui a VRAIMENT été retenu sans réécrire les bornes ici — ce
     * serait la troisième écriture de la même règle, après le web et iOS.
     *
     * LE THÈME N'EST PAS TRANSMIS, comme sur iOS : un argument absent laisse sa
     * clé où elle est, et l'apparence ne doit pas changer au milieu d'une
     * lecture.
     *
     * Un `null` n'est pas une erreur : la fonction rend `null` quand elle n'a
     * touché aucune ligne — enfant d'un autre compte, identifiant inventé —
     * sans dire lequel des deux, et le client n'a alors rien à afficher de
     * nouveau.
     */
    override suspend fun enregistrerLeConfort(
        idDeLEnfant: String,
        confort: ConfortDeLecture,
    ): ConfortDeLecture? = appel("set_reading_preferences") {
        client.postgrest.rpc(
            "set_reading_preferences",
            JsonObject(
                mapOf(
                    "p_child_id" to JsonPrimitive(idDeLEnfant),
                    "p_size" to JsonPrimitive(confort.taille),
                    "p_line" to JsonPrimitive(confort.interligne),
                    "p_letter" to JsonPrimitive(confort.lettres),
                    "p_rate" to JsonPrimitive(confort.vitesse),
                    "p_font" to JsonPrimitive(confort.police.code),
                ),
            ),
        ).decodeAs<LigneDeConfort?>()?.confort()
    }

    /**
     * NOTER LA PAGE ATTEINTE. Tout le travail est en base : elle vérifie la
     * filiation, borne la page sur la ressource et tient le compte des pages
     * vues. Le client ne compte rien.
     */
    override suspend fun noterLaPage(
        idDeLEnfant: String,
        type: TypeDeRessource,
        idDeLaRessource: String,
        page: Int,
        locale: OverlearnLocale,
    ) {
        appel("record_reading_progress") {
            client.postgrest.rpc(
                "record_reading_progress",
                JsonObject(
                    mapOf(
                        "p_child_id" to JsonPrimitive(idDeLEnfant),
                        "p_resource_type" to JsonPrimitive(type.code),
                        "p_resource_id" to JsonPrimitive(idDeLaRessource),
                        "p_page" to JsonPrimitive(maxOf(1, page)),
                        "p_lang" to JsonPrimitive(locale.code),
                    ),
                ),
            )
        }
    }
}
