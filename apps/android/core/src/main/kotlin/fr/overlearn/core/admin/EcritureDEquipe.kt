package fr.overlearn.core.admin

import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.contentOrNull

/**
 * LA PREUVE QU'UNE ÉCRITURE A EU LIEU.
 *
 * Quand la RLS cache une ligne, PostgREST la modifie zéro fois et ne rend AUCUNE
 * erreur : l'écran annonçait « Modifications enregistrées. » sans que rien n'ait
 * changé. Chaque écriture redemande donc l'identifiant de la ligne, et rien
 * d'autre : une ligne d'exercice entière serait refusée, la bonne réponse n'étant
 * lisible par aucun client.
 */
public object EcritureDEquipe {
    /** L'identifiant de la ligne écrite. `null` : aucune ne l'a été, c'est un refus. */
    public fun identifiant(rendues: List<JsonObject>, colonne: String): String? =
        (rendues.firstOrNull()?.get(colonne) as? JsonPrimitive)?.contentOrNull
}
