package fr.overlearn.app.donnees

import fr.overlearn.core.admin.DemandeDImport
import fr.overlearn.core.admin.Export
import fr.overlearn.core.admin.GenreDeFichier
import fr.overlearn.core.admin.LigneAExporter
import fr.overlearn.core.admin.LignesDExport
import fr.overlearn.core.admin.RapportDImport
import fr.overlearn.core.admin.ResultatDImport
import fr.overlearn.core.admin.toutesLesLignes
import kotlinx.serialization.json.JsonObject

/** LES LECTURES ET LES GESTES DE L'IMPORT ET DE L'EXPORT (lot A4). */

/** Les colonnes du modèle : la base est seule à les connaître. */
public suspend fun PasserelleEquipe.colonnesDeFichier(genre: GenreDeFichier): List<String> =
    decoder<List<String>?>(appeler("content_import_columns", parametres("p_kind" to genre.code)))
        ?: throw RefusDuServeur("error.OL035")

public suspend fun PasserelleEquipe.verifierUnImport(demande: DemandeDImport): RapportDImport =
    decoder(appeler("validate_content_import", demande.parametres))

public suspend fun PasserelleEquipe.importer(demande: DemandeDImport): ResultatDImport =
    decoder(appeler("import_content", demande.parametres))

/**
 * TOUT OU RIEN. Une page en erreur, ou des bonnes réponses illisibles, lèvent : un
 * fichier partiel aurait l'air complet, et serait réimporté comme tel.
 */
public suspend fun PasserelleEquipe.lignesDExport(genre: GenreDeFichier): LignesDExport {
    val lues = toutesLesLignes(genre.lecture) { decoder<List<LigneAExporter>>(lignes(it)) }
    // APRÈS les exercices : aucun de ceux qu'on a lus ne peut y manquer.
    val reponses: Map<String, Int> = if (genre == GenreDeFichier.EXERCICE) {
        decoder(appeler("staff_exercise_answers", JsonObject(emptyMap())))
    } else {
        emptyMap()
    }
    return Export.lignes(genre, lues, reponses)
}
