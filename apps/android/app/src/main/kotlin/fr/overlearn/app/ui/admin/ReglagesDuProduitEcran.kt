package fr.overlearn.app.ui.admin

import androidx.compose.foundation.lazy.items
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.input.KeyboardType
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CaseACocher
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.GenreDeReglage
import fr.overlearn.core.admin.ReglageDuProduit
import fr.overlearn.core.admin.estCoche

internal class GestesDesReglages(
    val assurer: () -> Unit,
    val actualiser: () -> Unit,
    val saisir: (FormulaireDEquipe) -> Unit,
    val enregistrer: (String) -> Unit,
) {
    constructor(modele: ReglagesDuProduitViewModel) : this(
        assurer = modele::assurer,
        actualiser = modele::actualiser,
        saisir = modele::saisir,
        enregistrer = modele::enregistrer,
    )
}

/**
 * LES RÉGLAGES — port de `app/admin/reglages/page.tsx`. L'écran ne connaît aucune clé et
 * aucune borne : la base décrit chaque champ, et refuse une valeur hors borne.
 */
@Composable
internal fun ReglagesDuProduitEcran(
    etat: EtatDesReglages,
    gestes: GestesDesReglages,
    onEntree: (EntreeDAdministration) -> Unit,
) {
    LaunchedEffect(Unit) { gestes.assurer() }
    val reglages = etat.reglages
    CadreDeListe(
        titre = texte("admin.settings.title"),
        etiquette = EtiquettesAdmin.REGLAGES,
        messages = {
            MessagesDeContenu(
                etat.suivi.cleDeSucces, etat.formulaire.cleDuMessage ?: etat.suivi.cleDErreur,
            )
        },
    ) {
        item(key = "intro") { TexteDAppoint(texte("admin.settings.intro")) }
        if (reglages == null) {
            item(key = "attente") {
                if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
            }
        } else {
            ReglageDuProduit.parGroupe(reglages).forEach { (groupe, siens) ->
                item(key = "groupe-$groupe") {
                    TitreDeSection(texte("admin.settings.group.$groupe").ifEmpty { groupe })
                }
                items(siens, key = { "reglage-${it.key}" }) { Reglage(it, etat, gestes, onEntree) }
            }
        }
        item(key = "pied") { Actualiser(etat.suivi.enCours, gestes.actualiser) }
    }
}

@Composable
private fun Reglage(
    reglage: ReglageDuProduit,
    etat: EtatDesReglages,
    gestes: GestesDesReglages,
    onEntree: (EntreeDAdministration) -> Unit,
) {
    CarteDAdministration(Modifier.testTag(EtiquettesAdmin.ligne(reglage.key))) {
        TitreDeCarte(reglage.key)
        reglage.description?.takeIf { it.isNotBlank() }?.let { TexteDAppoint(it) }
        when {
            reglage.genre == GenreDeReglage.IMAGE -> {
                Valeur(reglage.texte.ifEmpty { texte("admin.site.hero.none") })
                LienDEntree(
                    libelle = texte("admin.nav.site"),
                    entree = EntreeDAdministration.SITE,
                    etiquetteDeTest = EtiquettesAdmin.lien(EntreeDAdministration.SITE),
                    onOuvrir = onEntree,
                )
            }

            reglage.lectureSeule -> {
                Valeur(reglage.texte)
                TexteDAppoint(texte("admin.settings.readonly"))
            }

            // Une nature que cette version ne connaît pas : la valeur, sans champ.
            !reglage.seModifie -> Valeur(reglage.texte)

            else -> {
                ChampDeReglage(reglage, etat.formulaire, gestes.saisir)
                LienNomme(
                    geste = texte("common.save"),
                    sujet = reglage.key,
                    onClick = { gestes.enregistrer(reglage.key) },
                    etiquetteDeTest = EtiquettesAdmin.enregistrer(reglage.key),
                    actif = !etat.suivi.enCours && etat.formulaire.estModifie(reglage.key),
                )
            }
        }
    }
}

@Composable
private fun Valeur(valeur: String) {
    Text(text = valeur, style = MaterialTheme.typography.bodyLarge)
}

@Composable
private fun ChampDeReglage(
    reglage: ReglageDuProduit,
    formulaire: FormulaireDEquipe,
    onChange: (FormulaireDEquipe) -> Unit,
) {
    val cle = reglage.key
    val libelle = texte("admin.strings.value")
    when (reglage.genre) {
        GenreDeReglage.BOOLEEN -> ChampACocher(
            champ = cle,
            libelle = texte(
                if (formulaire.estCoche(cle)) "admin.settings.bool.on" else "admin.settings.bool.off",
            ),
            formulaire = formulaire,
            onChange = onChange,
        )

        GenreDeReglage.CHOIX -> ChampDeListe(
            champ = cle,
            libelle = libelle,
            options = reglage.options.map { it to it },
            formulaire = formulaire,
            onChange = onChange,
        )

        GenreDeReglage.ROLES -> Roles(reglage, formulaire, onChange)

        GenreDeReglage.ADRESSE -> ChampDeTexteLong(
            champ = cle,
            libelle = texte("common.email"),
            formulaire = formulaire,
            onChange = onChange,
            aide = texte("admin.settings.email.hint"),
            clavier = KeyboardType.Email,
        )

        else -> {
            val minimum = reglage.minimum
            val maximum = reglage.maximum
            ChampDeTexteLong(
                champ = cle,
                libelle = libelle,
                formulaire = formulaire,
                onChange = onChange,
                aide = if (minimum != null && maximum != null) {
                    texte("admin.settings.bounds", mapOf("min" to minimum, "max" to maximum))
                } else {
                    null
                },
                clavier = if (reglage.genre == GenreDeReglage.ENTIER) {
                    KeyboardType.Number
                } else {
                    KeyboardType.Text
                },
            )
        }
    }
}

/** L'administration n'est pas une case : la base l'exige dans chaque liste de rôles. */
@Composable
private fun Roles(
    reglage: ReglageDuProduit,
    formulaire: FormulaireDEquipe,
    onChange: (FormulaireDEquipe) -> Unit,
) {
    val cle = reglage.key
    val choisis = ReglageDuProduit.roles(formulaire[cle])
    AutourDuChamp(cle, formulaire, aide = texte("admin.settings.role.adminLocked")) {
        reglage.rolesProposes.forEach { role ->
            CaseACocher(
                cochee = role in choisis,
                onChange = { oui ->
                    onChange(
                        formulaire.avec(cle, ReglageDuProduit.avecRole(formulaire[cle], role, oui)),
                    )
                },
                libelle = texte("admin.settings.role.$role").ifEmpty { texte("admin.role.$role") },
                etiquette = EtiquettesAdmin.champ("$cle.$role"),
            )
        }
    }
}
