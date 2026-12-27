package fr.overlearn.app.admin

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.net.Uri
import androidx.compose.ui.graphics.toArgb
import androidx.test.platform.app.InstrumentationRegistry
import fr.overlearn.app.PasserelleMuette
import fr.overlearn.app.PortesDeLEquipe
import fr.overlearn.app.donnees.FichiersDeLAppareil
import fr.overlearn.app.donnees.PasserelleDImages
import fr.overlearn.app.donnees.PasserelleDuSite
import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.core.admin.CleDeSecurite
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.FormatDImage
import fr.overlearn.core.admin.InscriptionEnCours
import fr.overlearn.core.admin.PointDEntree
import fr.overlearn.core.admin.PorteDuSecondFacteur
import fr.overlearn.core.admin.RefusDuSecondFacteur
import fr.overlearn.core.admin.ReponseDuSite
import fr.overlearn.core.admin.RequeteDeListe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.designtokens.OverLearnTheme
import java.io.ByteArrayOutputStream
import java.time.Instant
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonNull
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.contentOrNull
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.longOrNull
import kotlinx.serialization.json.put

/**
 * L'ADMINISTRATION, REJOUÉE SANS SERVEUR : les octets que PostgREST rendrait.
 *
 * Des contenus inventés, en mémoire, les mêmes que ceux de l'iPhone (`TestBackend.swift`) :
 * les captures des deux applications se comparent côte à côte. Une écriture se relit,
 * comme en base, et aucune règle n'est vérifiée ici : c'est le travail de la base, et
 * pgTAP l'éprouve.
 */
internal class FausseEquipe(
    cles: Int = 1,
    private val simulationOuverte: Boolean = true,
) : PortesDeLEquipe {
    val base = FausseBase(simulationOuverte)
    val porte = FaussePorte(cles)

    override val passerelleEquipe: PasserelleEquipe get() = base
    override val porteDuSecondFacteur: PorteDuSecondFacteur get() = porte
    override val passerelleEnfant: PasserelleEnfant = PasserelleMuette()
    override val passerelleDImages: PasserelleDImages = FauxStockage(base)
    override val passerelleDuSite: PasserelleDuSite = FauxSite(base)
    override val fichiersDeLAppareil: FichiersDeLAppareil = FauxFichiers
    override val urlDuSite: String = "https://site.exemple.test"
    override fun membreConnecte(): String = MOI

    companion object {
        const val MOI = "00000000-0000-0000-0000-000000000001"
        const val AIDA = "00000000-0000-0000-0000-000000000002"
        const val BON_CODE = "123456"
        const val MAUVAIS_CODE = "000000"
    }
}

private typealias Ligne = Map<String, JsonElement>

private fun texte(valeur: JsonElement?): String =
    (valeur as? JsonPrimitive)?.contentOrNull.orEmpty()

private fun rang(ligne: Ligne): Long =
    (ligne["sort_order"] as? JsonPrimitive)?.longOrNull ?: 0

internal class FausseBase(private val simulationOuverte: Boolean) : PasserelleEquipe {
    private val tables: MutableMap<String, List<Ligne>> = InstrumentationRegistry
        .getInstrumentation().context.assets.open("equipe.json").bufferedReader()
        .use { Json.parseToJsonElement(it.readText()) }
        .jsonObject
        .mapValuesTo(mutableMapOf()) { (_, lignes) -> lignes.jsonArray.map { it.jsonObject } }

    private fun lignes(table: String): List<Ligne> = tables[table].orEmpty()

    fun ajouter(table: String, ligne: JsonObject) {
        tables[table] = lignes(table) + ligne
    }

    private fun changer(table: String, colonne: String, id: String, valeurs: Ligne) {
        tables[table] = lignes(table).map {
            if (texte(it[colonne]) == id) it + valeurs else it
        }
    }

    fun retirer(table: String, colonne: String, id: String) {
        tables[table] = lignes(table).filter { texte(it[colonne]) != id }
    }

    private fun ecrire(lignes: List<Ligne>): String =
        JsonArray(lignes.map { JsonObject(it) }).toString()

    override suspend fun lignes(requete: RequeteDeListe): String {
        val sens = if (requete.croissant) 1 else -1
        val ordre = Comparator<Ligne> { une, autre ->
            comparer(une[requete.ordre], autre[requete.ordre]) * sens
        }.thenComparator { une, autre ->
            requete.puis?.let { comparer(une[it], autre[it]) } ?: 0
        }
        val rendues = lignes(requete.table)
            .filter { ligne ->
                requete.filtres.all { (colonne, valeur) ->
                    ligne[colonne]?.let { texte(it) == valeur } ?: true
                } && (
                    requete.recherche?.let { recherche ->
                        recherche.colonnes.any {
                            texte(ligne[it]).contains(recherche.texte, ignoreCase = true)
                        }
                    } ?: true
                    )
            }
            .sortedWith(ordre)
            .drop(requete.depart)
            .take(requete.plafond)
        return ecrire(rendues)
    }

    private fun comparer(une: JsonElement?, autre: JsonElement?): Int {
        val (a, b) = texte(une) to texte(autre)
        val (n, m) = a.toLongOrNull() to b.toLongOrNull()
        return if (n != null && m != null) n.compareTo(m) else a.compareTo(b)
    }

    override suspend fun appeler(fonction: String, parametres: JsonObject): String {
        fun donne(nom: String): String = texte(parametres[nom])
        val lignesDImport = (parametres["p_rows"] as? JsonArray)?.size ?: 0
        val misesAJour = if (donne("p_update_existing") == "true") 1 else 0
        val refusee = """[{"line":${lignesDImport + 1},"ok":false,"errors":["le titre est vide"]}]"""
        return when (fonction) {
            "content_coverage", "staff_list", "children_count_by_level", "ui_strings_missing",
            "test_families",
            -> ecrire(lignes(fonction))

            "find_family" -> if (donne("p_email") == "parent@exemple.test") {
                JsonObject(lignes(fonction).first()).toString()
            } else {
                "null"
            }

            "simulation_state" ->
                """{"enabled":$simulationOuverte,"email_domains":"exemple.test, essai.test"}"""

            "test_child_view" -> JsonObject(lignes(fonction).first()).toString()

            "set_test_time_offset" -> {
                val secondes = donne("p_offset_seconds").toLong()
                changer(
                    "test_families", "parent_id", donne("p_parent_id"),
                    buildJsonObject {
                        put("offset_seconds", secondes)
                        put("simulated_now", AUJOURD_HUI.plusSeconds(secondes).toString())
                    },
                )
                "null"
            }

            "delete_demo_content" -> """{"exercises":24,"texts":3,"lessons":2,"badges":1}"""

            "revoke_staff_role" -> {
                retirer("staff_list", "user_id", donne("p_user_id"))
                "null"
            }

            "staff_exercise_answer" -> trouver("exercises", "id", donne("p_exercise_id"))
                ?.get("correct_choice_id").toString()

            "exercise_is_untouched" -> {
                val exercice = trouver("exercises", "id", donne("p_exercise_id"))
                (texte(exercice?.get("status")) == "draft").toString()
            }

            "content_publish_check" -> when {
                donne("p_entity") == "text" -> "\"l'image d'illustration est encore en brouillon\""
                donne("p_id") == "or" -> "\"il manque la condition\""
                else -> "null"
            }

            "content_delete_check" -> {
                val entite = entite(donne("p_entity"))
                val ligne = trouver(entite.table, entite.colonneId, donne("p_id"))
                if (texte(ligne?.get("status")) == "draft") "null" else "\"il a déjà été publié\""
            }

            "delete_content" -> {
                val entite = entite(donne("p_entity"))
                retirer(entite.table, entite.colonneId, donne("p_id"))
                "null"
            }

            "move_faq_item" -> {
                deplacer("faq_items", donne("p_id"), if (donne("p_direction") == "up") -1 else 1)
                "null"
            }

            "content_import_columns" -> COLONNES.getValue(donne("p_kind"))
            "staff_exercise_answers" -> """{"ex-1":2,"ex-2":1}"""

            // La dernière ligne est refusée, les autres passent.
            "validate_content_import" ->
                """{"total":$lignesDImport,"valid":${lignesDImport - 1},"rejected":1,
                    "published_updates":$misesAJour,"rows":$refusee}"""

            "import_content" ->
                """{"imported":${lignesDImport - 1},"created":${lignesDImport - 1 - misesAJour},
                    "updated":$misesAJour,"rejected":$refusee}"""

            "paginate_body" ->
                JsonArray(donne("p_body").split("\n\n").map { JsonPrimitive(it) }).toString()

            "restore_content_revision", "reset_test_family", "publish_legal_document" -> "null"
            else -> error("La fausse base ne connaît pas « $fonction ».")
        }
    }

    private fun entite(code: String): EntiteDeContenu =
        EntiteDeContenu.entries.first { it.code == code }

    private fun trouver(table: String, colonne: String, id: String): Ligne? =
        lignes(table).firstOrNull { texte(it[colonne]) == id }

    /** L'échange de rang de `move_faq_item` ; au bout de la liste, rien ne bouge. */
    private fun deplacer(table: String, id: String, pas: Int) {
        val rangees = lignes(table).sortedBy(::rang)
        val ici = rangees.indexOfFirst { texte(it["id"]) == id }
        val voisine = rangees.getOrNull(ici + pas) ?: return
        val celleCi = rangees[ici]
        changer(table, "id", id, mapOf("sort_order" to JsonPrimitive(rang(voisine))))
        changer(
            table, "id", texte(voisine["id"]),
            mapOf("sort_order" to JsonPrimitive(rang(celleCi))),
        )
    }

    override suspend fun compter(entite: EntiteDeContenu, statut: StatutDeContenu): Int =
        if (statut == StatutDeContenu.PUBLIE) 12 else 3

    override suspend fun modifier(
        table: String,
        valeurs: JsonObject,
        colonne: String,
        id: String,
    ) = changer(table, colonne, id, valeurs)

    override suspend fun creer(entite: EntiteDeContenu, valeurs: JsonObject): String {
        val id = "neuf-${entite.table}"
        // Les défauts de la table.
        val ligne: Ligne = mapOf(
            "id" to JsonPrimitive(id),
            "status" to JsonPrimitive("draft"),
            "updated_at" to JsonPrimitive("2026-12-06T10:00:00+00:00"),
            "created_at" to JsonPrimitive("2026-12-06T10:00:00+00:00"),
            "publish_at" to JsonNull,
            "media_id" to JsonNull,
        ) + valeurs
        tables[entite.table] = listOf(ligne) + lignes(entite.table)
        return texte(ligne[entite.colonneId]).ifEmpty { id }
    }

    override suspend fun poser(table: String, valeurs: JsonObject, cles: List<String>) {
        val rangee = lignes(table).firstOrNull { ligne ->
            cles.all { texte(ligne[it]) == texte(valeurs[it]) }
        }
        tables[table] = lignes(table) - setOfNotNull(rangee) + (rangee.orEmpty() + valeurs)
    }

    private companion object {
        /** Le 8 décembre 2026 à dix heures : la date réelle de ce montage. */
        val AUJOURD_HUI: Instant = Instant.parse("2026-12-08T10:00:00Z")
        val COLONNES = mapOf(
            "text" to """["slug","subject_code","level_code","theme_slug","title_fr","body_fr"]""",
            "exercise" to """["code","type","subject_code","level_code","text_slug","prompt_fr",
                "choice_1","choice_2","choice_3","choice_4","correct","explanation_fr"]""",
            "lesson" to """["slug","subject_code","level_code","title_fr","summary_fr",
                "section_heading_fr","section_body_fr","section_kind"]""",
        )
    }
}

/** Les réponses de GoTrue : une clé non confirmée ne compte pas, le bon code ouvre. */
internal class FaussePorte(nombre: Int) : PorteDuSecondFacteur {
    private var cles = List(nombre) { CleDeSecurite("cle-${it + 1}", confirmee = true) }
    private var presentee: String? = null

    val ouverte: Boolean get() = presentee != null

    override suspend fun cles(): List<CleDeSecurite> = cles
    override suspend fun sessionVerifiee(): Boolean = ouverte

    override suspend fun inscrire(nom: String): InscriptionEnCours {
        val id = "cle-${cles.size + 1}"
        cles = cles + CleDeSecurite(id, confirmee = false)
        return InscriptionEnCours(id, "CLE FICTIVE DU MONTAGE")
    }

    override suspend fun verifier(id: String, code: String) {
        if (code != FausseEquipe.BON_CODE) throw RefusDuSecondFacteur("mfa_verification_failed")
        cles = cles.map { if (it.id == id) it.copy(confirmee = true) else it }
        presentee = id
    }

    override suspend fun retirer(id: String) {
        cles = cles.filter { it.id != id }
        if (presentee == id) presentee = null
    }
}

/** Un chemin qui contient « absente » n'a pas de fichier, comme après une suppression. */
internal class FauxStockage(private val base: FausseBase) : PasserelleDImages {
    override suspend fun signer(chemins: List<String>): Map<String, String> =
        chemins.filter { "absente" !in it }.associateWith { "https://stockage.exemple.test/$it" }

    override suspend fun lire(adresse: String): ByteArray = FauxFichiers.dessin()
    override suspend fun envoyer(chemin: String, octets: ByteArray, format: FormatDImage) = Unit
    override suspend fun retirer(chemin: String) = Unit
    override suspend fun supprimerLaFiche(id: String) = base.retirer("media", "id", id)
}

/** Le site : ses réponses, et rien de ce qu'il a reçu. */
internal class FauxSite(private val base: FausseBase) : PasserelleDuSite {
    override suspend fun appeler(point: PointDEntree, corps: JsonObject): ReponseDuSite =
        when (point) {
            PointDEntree.INVITATION -> {
                base.ajouter(
                    "staff_list",
                    buildJsonObject {
                        put("user_id", "membre-neuf")
                        put("email", texte(corps["email"]))
                        put("role", texte(corps["role"]))
                        put("since", "2026-12-08T10:00:00+00:00")
                    },
                )
                ReponseDuSite.Faite("admin.team.invited")
            }

            PointDEntree.FAMILLE_DE_TEST -> ReponseDuSite.Faite("admin.simulation.created")
            PointDEntree.FORMULE -> ReponseDuSite.Faite("admin.plans.stripe.synced")
            PointDEntree.ETATS_DES_FORMULES -> ReponseDuSite.lire(
                200, """{"stripe":true,"plans":{"mensuel":"synced","annuel":"unsynced"}}""",
            )
        }
}

/** Ce que la personne aurait choisi dans les sélecteurs du système. */
internal object FauxFichiers : FichiersDeLAppareil {
    val IMAGE: Uri = Uri.parse("content://montage/etal.png")
    val CLASSEUR: Uri = Uri.parse("content://montage/textes.csv")

    override suspend fun lire(adresse: Uri, maximum: Int): ByteArray =
        if (adresse == IMAGE) dessin() else CSV.toByteArray()

    override suspend fun nom(adresse: Uri): String? = adresse.lastPathSegment
    override suspend fun ecrire(adresse: Uri, octets: ByteArray) = Unit
    override suspend fun retirerSiVide(adresse: Uri) = Unit

    /** Un dessin, dans les couleurs de la charte. */
    fun dessin(): ByteArray {
        val image = Bitmap.createBitmap(LARGEUR, LARGEUR / 2, Bitmap.Config.ARGB_8888)
        val toile = Canvas(image)
        toile.drawColor(OverLearnTheme.Light.surfaceBrandSubtle.toArgb())
        val pinceau = Paint().apply { color = OverLearnTheme.Light.surfaceAccentSubtle.toArgb() }
        toile.drawCircle(LARGEUR / 2f, LARGEUR / 4f, LARGEUR / 6f, pinceau)
        return ByteArrayOutputStream()
            .also { image.compress(Bitmap.CompressFormat.PNG, 100, it) }
            .toByteArray()
    }

    private const val LARGEUR = 480
    private val CSV = """
        slug;title_fr
        les-abeilles;Les abeilles
        au-marche;Au marché
        sans-titre;
    """.trimIndent()
}
