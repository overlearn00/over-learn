package fr.overlearn.app.donnees

import fr.overlearn.core.admin.ContenuDeDemoRetire
import fr.overlearn.core.admin.DossierDeFamille
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EtatDeSimulation
import fr.overlearn.core.admin.FamilleDeTest
import fr.overlearn.core.admin.FormuleDAbonnement
import fr.overlearn.core.admin.LigneDeReglageDEquipe
import fr.overlearn.core.admin.RedactionDeFamilleDeTest
import fr.overlearn.core.admin.ReglageDuProduit
import fr.overlearn.core.admin.VersionLegale
import fr.overlearn.core.admin.VueDeLEnfant
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive

/**
 * LES LECTURES ET LES GESTES DU LOT A5 : familles, réglages, textes légaux, formules,
 * équipe et simulation. Voir `LecturesDeReferentiel` : l'interface ne bouge pas.
 */

private val SANS_PARAMETRE = JsonObject(emptyMap())

/**
 * L'état d'un compte, par adresse exacte. `null` : aucun compte. CHAQUE APPEL EST TRACÉ
 * en base : il ne part que lorsqu'une personne le demande.
 */
public suspend fun PasserelleEquipe.famille(adresse: String): DossierDeFamille? =
    decoder(appeler("find_family", parametres("p_email" to adresse)))

// ----------------------------------------------------------------- réglages

public suspend fun PasserelleEquipe.reglagesDuProduit(): List<ReglageDuProduit> =
    decoder(lignes(ReglageDuProduit.LISTE))

public suspend fun PasserelleEquipe.reglageDuProduit(cle: String): ReglageDuProduit? =
    decoder<List<ReglageDuProduit>>(lignes(ReglageDuProduit.un(cle))).firstOrNull()

// ------------------------------------------------------------- textes légaux

public suspend fun PasserelleEquipe.textesLegaux(): List<VersionLegale> =
    VersionLegale.ranger(decoder(lignes(VersionLegale.LISTE)))

public suspend fun PasserelleEquipe.texteLegal(id: String): VersionLegale? =
    decoder<List<VersionLegale>>(lignes(VersionLegale.une(id))).firstOrNull()

public suspend fun PasserelleEquipe.publierLeTexteLegal(id: String) {
    appeler("publish_legal_document", parametres("p_id" to id))
}

// ------------------------------------------------------------------ formules

public suspend fun PasserelleEquipe.formules(): List<FormuleDAbonnement> =
    decoder(lignes(FormuleDAbonnement.LISTE))

public suspend fun PasserelleEquipe.formule(id: String): FormuleDAbonnement? =
    decoder<List<FormuleDAbonnement>>(lignes(FormuleDAbonnement.une(id))).firstOrNull()

public suspend fun PasserelleEquipe.modifierLaFormule(id: String, valeurs: JsonObject) {
    modifier(EntiteDeContenu.FORMULE.table, valeurs, EntiteDeContenu.FORMULE.colonneId, id)
}

// -------------------------------------------------------------------- équipe

public suspend fun PasserelleEquipe.retirerLeRole(membre: String) {
    appeler("revoke_staff_role", parametres("p_user_id" to membre))
}

// ---------------------------------------------------------------- simulation

public suspend fun PasserelleEquipe.etatDeSimulation(): EtatDeSimulation =
    decoder(appeler("simulation_state", SANS_PARAMETRE))

public suspend fun PasserelleEquipe.famillesDeTest(): List<FamilleDeTest> =
    decoder(appeler("test_families", SANS_PARAMETRE))

/** `null` : l'enfant n'existe plus. */
public suspend fun PasserelleEquipe.vueDeLEnfant(enfant: String): VueDeLEnfant? =
    decoder(appeler("test_child_view", parametres("p_child_id" to enfant)))

/** Autant de lignes d'enfant que l'offre en permet. */
public suspend fun PasserelleEquipe.lignesDEnfant(): Int = RedactionDeFamilleDeTest.lignes(
    reglageDuProduit("max_children_per_account")
        ?.let { LigneDeReglageDEquipe(it.key, it.value).nombre },
)

public suspend fun PasserelleEquipe.deplacerLHeure(famille: String, secondes: Int) {
    appeler(
        "set_test_time_offset",
        JsonObject(
            mapOf(
                "p_parent_id" to JsonPrimitive(famille),
                "p_offset_seconds" to JsonPrimitive(secondes),
            ),
        ),
    )
}

public suspend fun PasserelleEquipe.remettreAZero(famille: String) {
    appeler("reset_test_family", parametres("p_parent_id" to famille))
}

public suspend fun PasserelleEquipe.supprimerLaDemonstration(): ContenuDeDemoRetire =
    decoder(appeler("delete_demo_content", SANS_PARAMETRE))
