package fr.overlearn.app.donnees

import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.FicheDeContenu
import fr.overlearn.core.admin.FiltresDeContenu
import fr.overlearn.core.admin.LigneDeReglageDEquipe
import fr.overlearn.core.admin.ReferenceDeContenu
import fr.overlearn.core.admin.ReferencesDeContenu
import fr.overlearn.core.admin.RequeteDeListe
import fr.overlearn.core.admin.RequetesDeContenu
import fr.overlearn.core.admin.RevisionDeContenu
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

/**
 * LES LECTURES ET LES GESTES DES CONTENUS (lot A2), en extensions de
 * [PasserelleEquipe] : exercices, textes et leçons.
 */

public suspend fun PasserelleEquipe.contenus(
    entite: EntiteDeContenu,
    filtres: FiltresDeContenu,
): List<FicheDeContenu> = decoder(lignes(RequetesDeContenu.liste(entite, filtres)))

/** `null` : la ligne n'existe pas, ou plus. */
public suspend fun PasserelleEquipe.contenu(entite: EntiteDeContenu, id: String): FicheDeContenu? =
    decoder<List<FicheDeContenu>>(lignes(RequetesDeContenu.fiche(entite, id))).firstOrNull()

/**
 * La bonne réponse d'un exercice. LE SEUL CHEMIN : la colonne n'est lisible par
 * aucun client, et cette fonction vérifie le rôle avant de répondre.
 */
public suspend fun PasserelleEquipe.bonneReponse(id: String): String? =
    decoder(appeler("staff_exercise_answer", parametres("p_exercise_id" to id)))

/**
 * Jamais publié, jamais tenté : le type peut encore changer. La base répond oui
 * ou non sans montrer les réponses d'aucun enfant.
 */
public suspend fun PasserelleEquipe.exerciceIntact(id: String): Boolean =
    decoder<Boolean?>(appeler("exercise_is_untouched", parametres("p_exercise_id" to id))) == true

public suspend fun PasserelleEquipe.revisions(
    entite: EntiteDeContenu,
    id: String,
): List<RevisionDeContenu> = decoder(lignes(RequetesDeContenu.revisions(entite, id)))

public suspend fun PasserelleEquipe.restaurer(entite: EntiteDeContenu, id: String, numero: Int) {
    appeler(
        "restore_content_revision",
        JsonObject(
            mapOf(
                "p_entity_type" to JsonPrimitive(entite.code),
                "p_entity_id" to JsonPrimitive(id),
                "p_revision" to JsonPrimitive(numero),
            ),
        ),
    )
}

/**
 * Les listes déroulantes, chacune seulement là où elle sert : les thèmes pour un
 * texte et, [pourLeFormulaire], les images d'un texte ou les textes qu'un exercice
 * peut citer.
 */
public suspend fun PasserelleEquipe.references(
    entite: EntiteDeContenu,
    pourLeFormulaire: Boolean,
): ReferencesDeContenu =
    coroutineScope {
        val matieres = async {
            references("subjects", listOf("code", "label"), mapOf("is_active" to "true"))
        }
        // Les niveaux fermés aussi : on prépare la rentrée avant de l'ouvrir.
        val niveaux = async { references("school_levels", listOf("code", "label", "is_active")) }
        val themes = async {
            if (entite != EntiteDeContenu.TEXTE) return@async emptyList<ReferenceDeContenu>()
            references("themes", listOf("slug", "label"))
        }
        val images = async {
            if (entite != EntiteDeContenu.TEXTE || !pourLeFormulaire) {
                return@async emptyList<ReferenceDeContenu>()
            }
            decoder<List<ReferenceDeContenu>>(
                lignes(
                    RequeteDeListe(
                        table = "media",
                        colonnes = listOf("id", "path", "alt"),
                        ordre = "created_at",
                    ),
                ),
            )
        }
        val textes = async {
            if (entite != EntiteDeContenu.EXERCICE || !pourLeFormulaire) {
                return@async emptyList<FicheDeContenu>()
            }
            contenus(EntiteDeContenu.TEXTE, FiltresDeContenu())
        }
        ReferencesDeContenu(
            matieres = matieres.await(),
            niveaux = niveaux.await(),
            themes = themes.await(),
            images = images.await(),
            textes = textes.await(),
        )
    }

private suspend fun PasserelleEquipe.references(
    table: String,
    colonnes: List<String>,
    filtres: Map<String, String> = emptyMap(),
): List<ReferenceDeContenu> = decoder(
    lignes(
        RequeteDeListe(
            table = table,
            colonnes = colonnes,
            filtres = filtres,
            ordre = "sort_order",
            croissant = true,
        ),
    ),
)

/**
 * UN TEXTE PAS ENCORE ENREGISTRÉ, DÉCOUPÉ PAR LA BASE.
 *
 * `paginate_body` est la fonction que `resource_pages` appelle pour l'enfant, et
 * `reading_page_chars` le réglage qu'elle lit : « page 2 sur 3 » tombe donc au
 * même endroit dans l'aperçu et dans l'application. Rien n'est écrit.
 */
public suspend fun PasserelleEquipe.pagesDuTexte(corps: String): List<String> {
    val taille = decoder<List<LigneDeReglageDEquipe>>(
        lignes(
            RequeteDeListe(
                table = "app_settings",
                colonnes = listOf("key", "value"),
                filtres = mapOf("key" to "reading_page_chars"),
                ordre = "key",
                plafond = 1,
            ),
        ),
    ).firstOrNull()?.valeur as? JsonPrimitive
    return decoder(
        appeler(
            "paginate_body",
            JsonObject(
                mapOf(
                    "p_body" to JsonPrimitive(corps),
                    "p_chars" to JsonPrimitive(taille?.contentOrNull?.toIntOrNull() ?: PAGE),
                ),
            ),
        ),
    )
}

/** Le repli de la fonction SQL, quand le réglage n'est pas lisible. */
private const val PAGE = 900
