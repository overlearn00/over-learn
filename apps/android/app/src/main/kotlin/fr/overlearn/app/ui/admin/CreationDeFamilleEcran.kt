package fr.overlearn.app.ui.admin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.text.input.KeyboardType
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.admin.ChampsDeFamilleDeTest
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.i18n.Lists
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.designtokens.OverLearnSpace

/**
 * CRÉER UNE FAMILLE DE TEST.
 *
 * LE MOT DE PASSE ET LE CODE PARENTAL NE VIVENT QUE DANS CETTE COMPOSITION. `remember` et
 * non `rememberSaveable` : un état sauvegardé s'écrit sur le disque. Ils s'effacent dès
 * que la demande part, quelle que soit la réponse, et l'écran ne se capture pas.
 */
@Composable
internal fun CreationDeFamilleEcran(
    etat: EtatDesSimulations,
    formulaire: FormulaireDEquipe,
    langue: String,
    gestes: GestesDeSimulation,
) {
    var motDePasse by remember { mutableStateOf("") }
    var code by remember { mutableStateOf("") }
    EcranSansCapture()

    CadreDEcran(
        titre = texte("admin.simulation.create.title"),
        etiquette = EtiquettesAdmin.FICHE,
        intro = texte("admin.simulation.create.intro"),
        action = {
            MessagesDeContenu(null, formulaire.cleDuMessage ?: etat.suivi.cleDErreur)
            BoutonPrincipal(
                libelle = texte(
                    if (etat.suivi.enEcriture) "common.loading" else "admin.simulation.create.submit",
                ),
                onClick = {
                    if (gestes.creer(motDePasse, code)) {
                        motDePasse = ""
                        code = ""
                    }
                },
                actif = !etat.suivi.enCours,
                etiquetteDeTest = EtiquettesAdmin.ENREGISTRER,
            )
        },
    ) {
        LienSecondaire(
            libelle = texte("common.back"),
            onClick = gestes.retour,
            etiquetteDeTest = EtiquettesAdmin.RETOUR,
            actif = !etat.suivi.enEcriture,
        )
        Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackMd)) {
            ChampDeTexteLong(
                ChampsDeFamilleDeTest.NOM, texte("admin.simulation.create.name"), formulaire,
                gestes.saisirLaFamille,
            )
            val domaines = Lists.choix(
                etat.outils?.domaines.orEmpty(), OverlearnLocale.resolve(langue),
            )
            ChampDeTexteLong(
                champ = ChampsDeFamilleDeTest.ADRESSE,
                libelle = texte("admin.simulation.create.email"),
                formulaire = formulaire,
                onChange = gestes.saisirLaFamille,
                aide = texte("admin.simulation.domains", mapOf("domains" to domaines)),
                clavier = KeyboardType.Email,
            )
            ChampSecret(
                champ = ChampsDeFamilleDeTest.MOT_DE_PASSE,
                libelle = texte("admin.simulation.create.password"),
                valeur = motDePasse,
                formulaire = formulaire,
                onChange = { motDePasse = it },
                aide = texte("admin.simulation.create.password.hint"),
                clavier = KeyboardType.Password,
            )
            ChampSecret(
                champ = ChampsDeFamilleDeTest.CODE_PARENTAL,
                libelle = texte("admin.simulation.create.pin"),
                valeur = code,
                formulaire = formulaire,
                onChange = { code = it },
                aide = texte("admin.simulation.create.pin.hint"),
                clavier = KeyboardType.NumberPassword,
            )
            for (rang in 1..etat.lignes) Enfant(rang, etat, formulaire, langue, gestes)
        }
    }
}

@Composable
private fun Enfant(
    rang: Int,
    etat: EtatDesSimulations,
    formulaire: FormulaireDEquipe,
    langue: String,
    gestes: GestesDeSimulation,
) {
    // En texte : c'est un rang, pas une quantité.
    val numero = mapOf("n" to rang.toString())
    ChampDeTexteLong(
        champ = ChampsDeFamilleDeTest.prenom(rang),
        libelle = texte("admin.simulation.create.childName", numero),
        formulaire = formulaire,
        onChange = gestes.saisirLaFamille,
        aide = if (rang == 1) null else texte("admin.simulation.create.childHint"),
    )
    ChampDeListe(
        champ = ChampsDeFamilleDeTest.niveau(rang),
        libelle = texte("admin.simulation.create.childLevel", numero),
        options = etat.niveaux.map { it.cle to nomDuNiveau(it.cle, etat.niveaux, langue) },
        formulaire = formulaire,
        onChange = gestes.saisirLaFamille,
    )
}
