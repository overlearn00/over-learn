package fr.overlearn.app.donnees

import fr.overlearn.core.admin.BandeauDuSite
import fr.overlearn.core.admin.ComptesDesNiveaux
import fr.overlearn.core.admin.EnfantsDuNiveau
import fr.overlearn.core.admin.FicheDeReferentiel
import fr.overlearn.core.admin.ImageDuSite
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.LibelleDInterface
import fr.overlearn.core.admin.LibelleManquant
import fr.overlearn.core.admin.LigneDeReglageDEquipe
import fr.overlearn.core.admin.Referentiel
import fr.overlearn.core.admin.RequeteDeListe
import fr.overlearn.core.admin.RequetesDeLibelles
import fr.overlearn.core.admin.VersionDeLibelle
import fr.overlearn.core.admin.toutesLesLignes
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

/**
 * LES LECTURES ET LES GESTES DU LOT A3, en extensions de [PasserelleEquipe] :
 * listes de référence, textes d'interface et site public.
 */

// ------------------------------------------------------- listes de référence

public suspend fun PasserelleEquipe.referentiel(
    referentiel: Referentiel,
): List<FicheDeReferentiel> = decoder(lignes(referentiel.liste))

/** `null` : la ligne n'existe pas, ou plus. */
public suspend fun PasserelleEquipe.ficheDeReferentiel(
    referentiel: Referentiel,
    cle: String,
): FicheDeReferentiel? =
    decoder<List<FicheDeReferentiel>>(lignes(referentiel.une(cle))).firstOrNull()

public suspend fun PasserelleEquipe.rangLePlusHaut(referentiel: Referentiel): Int? =
    decoder<List<FicheDeReferentiel>>(lignes(referentiel.derniere)).firstOrNull()?.rang

/** Un compte refusé ou en panne reste sans réponse, et ne cache pas la liste. */
public suspend fun PasserelleEquipe.comptesDesNiveaux(): ComptesDesNiveaux = coroutineScope {
    val couverture = async { sansReponseSiRefus { lignesDeCouverture(niveauxFermes = true) } }
    val enfants = async {
        sansReponseSiRefus {
            decoder<List<EnfantsDuNiveau>>(
                appeler("children_count_by_level", JsonObject(emptyMap())),
            )
        }
    }
    ComptesDesNiveaux.depuis(couverture.await(), enfants.await())
}

private suspend fun <T> sansReponseSiRefus(lire: suspend () -> T): T? = try {
    lire()
} catch (_: RefusDuServeur) {
    null
}

public suspend fun PasserelleEquipe.deplacerUneQuestion(id: String, versLeHaut: Boolean) {
    appeler(
        "move_faq_item",
        parametres("p_id" to id, "p_direction" to if (versLeHaut) "up" else "down"),
    )
}

// -------------------------------------------------------- textes d'interface

public suspend fun PasserelleEquipe.chercherDesLibelles(
    langue: LangueDEdition,
    texte: String,
): List<LibelleDInterface> = decoder(lignes(RequetesDeLibelles.recherche(langue, texte)))

/** Rien ne manque au français : c'est lui, la référence. */
public suspend fun PasserelleEquipe.libellesManquants(
    langue: LangueDEdition,
): List<LibelleManquant> = if (langue.exigee) {
    emptyList()
} else {
    decoder(appeler("ui_strings_missing", parametres("p_lang" to langue.code)))
}

/** `null` : ce texte n'existe pas encore dans cette langue. */
public suspend fun PasserelleEquipe.libelle(
    cle: String,
    langue: LangueDEdition,
): LibelleDInterface? =
    decoder<List<LibelleDInterface>>(lignes(RequetesDeLibelles.un(cle, langue))).firstOrNull()

public suspend fun PasserelleEquipe.versionsDuLibelle(
    cle: String,
    langue: LangueDEdition,
): List<VersionDeLibelle> = decoder(lignes(RequetesDeLibelles.versions(cle, langue)))

/** La base vérifie la syntaxe et les valeurs entre accolades (OL061 à OL063). */
public suspend fun PasserelleEquipe.enregistrerUnLibelle(
    cle: String,
    langue: LangueDEdition,
    texte: String,
): Unit = poser(
    RequetesDeLibelles.TABLE,
    parametres("key" to cle, "lang" to langue.code, "value" to texte),
    cles = listOf("key", "lang"),
)

public suspend fun PasserelleEquipe.tousLesLibelles(
    langue: LangueDEdition,
): List<LibelleDInterface> = toutesLesLignes(RequetesDeLibelles.tous(langue)) { tranche ->
    decoder<List<LibelleDInterface>>(lignes(tranche))
}

// --------------------------------------------------------------- site public

public suspend fun PasserelleEquipe.imagesDuSite(): List<ImageDuSite> = decoder(
    lignes(
        RequeteDeListe(
            table = "media",
            colonnes = listOf("id", "path", "alt", "status"),
            ordre = "created_at",
        ),
    ),
)

/** L'identifiant de l'image du bandeau. Vide : l'accueil réel de l'élève. */
public suspend fun PasserelleEquipe.imageDuBandeau(): String {
    val ligne = decoder<List<LigneDeReglageDEquipe>>(
        lignes(
            RequeteDeListe(
                table = "app_settings",
                colonnes = listOf("key", "value"),
                filtres = mapOf("key" to BandeauDuSite.REGLAGE),
                ordre = "key",
                plafond = 1,
            ),
        ),
    ).firstOrNull()
    return (ligne?.valeur as? JsonPrimitive)?.contentOrNull.orEmpty()
}

public suspend fun PasserelleEquipe.choisirLImageDuBandeau(id: String): Unit =
    modifier("app_settings", parametres("value" to id), "key", BandeauDuSite.REGLAGE)
