package fr.overlearn.app.ui.admin

import androidx.activity.compose.BackHandler
import androidx.compose.foundation.lazy.items
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.key
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.admin.ChampsDeTexteLegal
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.VersionLegale
import fr.overlearn.core.i18n.Dates
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.core.visiteur.TypeDeTexteLegal

internal class GestesDesTextesLegaux(
    val assurer: () -> Unit,
    val actualiser: () -> Unit,
    val nouvelle: () -> Unit,
    val ouvrir: (String) -> Unit,
    val retour: () -> Unit,
    val saisir: (FormulaireDEquipe) -> Unit,
    val annulerLaSaisie: () -> Unit,
    val enregistrer: () -> Unit,
    val publier: () -> Unit,
) {
    constructor(modele: TextesLegauxViewModel) : this(
        assurer = modele::assurer,
        actualiser = modele::actualiser,
        nouvelle = modele::nouvelle,
        ouvrir = modele::ouvrir,
        retour = modele::retour,
        saisir = modele::saisir,
        annulerLaSaisie = modele::annulerLaSaisie,
        enregistrer = modele::enregistrer,
        publier = modele::publier,
    )
}

/** CONDITIONS ET CONFIDENTIALITÉ — port de `app/admin/mentions/page.tsx`. */
@Composable
internal fun TextesLegauxEcran(
    etat: EtatDesTextesLegaux,
    langue: String,
    fuseau: String?,
    gestes: GestesDesTextesLegaux,
) {
    LaunchedEffect(Unit) { gestes.assurer() }
    BackHandler(enabled = etat.estUneFiche) { gestes.retour() }
    key(etat.ouvert, etat.estUneCreation) {
        if (etat.estUneFiche) {
            FicheLegale(etat, langue, fuseau, gestes)
        } else {
            ListeLegale(etat, langue, fuseau, gestes)
        }
    }
}

@Composable
private fun ListeLegale(
    etat: EtatDesTextesLegaux,
    langue: String,
    fuseau: String?,
    gestes: GestesDesTextesLegaux,
) {
    val versions = etat.versions
    CadreDeListe(
        titre = texte("admin.legal.title"),
        etiquette = EtiquettesAdmin.TEXTES_LEGAUX,
        messages = { MessagesDeContenu(etat.suivi.cleDeSucces, etat.suivi.cleDErreur) },
    ) {
        item(key = "intro") { Avis(texte("admin.legal.intro")) }
        item(key = "nouvelle") {
            BoutonPrincipal(
                libelle = texte("admin.legal.new"),
                onClick = gestes.nouvelle,
                etiquetteDeTest = EtiquettesAdmin.NOUVEAU,
            )
        }
        when {
            versions == null -> item(key = "attente") {
                if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
            }
            versions.isEmpty() -> item(key = "vide") {
                EtatVide(VideNomme.ADMIN_TEXTES_LEGAUX, EtiquettesAdmin.VIDE)
            }
            else -> items(versions, key = { "ligne-${it.id}" }) { version ->
                CarteDAdministration(Modifier.testTag(EtiquettesAdmin.ligne(version.id))) {
                    TitreDeCarte(texte(version.cleDuType))
                    Rappel(version, langue, fuseau)
                    if (!version.estPubliee) {
                        LienNomme(
                            geste = texte("admin.action.edit"),
                            sujet = "${texte(version.cleDuType)}, ${version.version}",
                            onClick = { gestes.ouvrir(version.id) },
                            etiquetteDeTest = EtiquettesAdmin.modifier(version.id),
                        )
                    }
                }
            }
        }
        item(key = "pied") { Actualiser(etat.suivi.enCours, gestes.actualiser) }
    }
}

/** Quelle version, et si elle est en ligne. Publiée, elle est figée : ni champ, ni bouton. */
@Composable
private fun Rappel(version: VersionLegale, langue: String, fuseau: String?) {
    val palette = LocalPalette.current
    TexteDAppoint(version.version)
    if (version.estPubliee) {
        val date = Dates.jourLong(version.publieeLe, OverlearnLocale.resolve(langue), fuseau)
        PastilleDAdministration(
            texte = texte("admin.legal.published", mapOf("date" to date)),
            couleur = palette.feedbackSuccessFg,
            fond = palette.feedbackSuccessBg,
        )
        TexteDAppoint(LangueDEdition.FRANCAIS.lire(version.title))
        TexteDAppoint(texte("admin.legal.published.frozen"))
    } else {
        PastilleDAdministration(
            texte = texte("admin.legal.draft"),
            couleur = palette.feedbackInfoFg,
            fond = palette.feedbackInfoBg,
        )
    }
}

@Composable
private fun FicheLegale(
    etat: EtatDesTextesLegaux,
    langue: String,
    fuseau: String?,
    gestes: GestesDesTextesLegaux,
) {
    val version = etat.version
    val formulaire = etat.formulaire
    CadreDEcran(
        titre = texte(version?.cleDuType ?: "admin.legal.new"),
        etiquette = EtiquettesAdmin.FICHE,
        action = {
            PiedDeFormulaire(
                formulaire, etat.suivi, gestes.actualiser, gestes.annulerLaSaisie,
                gestes.enregistrer,
            )
        },
    ) {
        LienSecondaire(texte("common.back"), gestes.retour, EtiquettesAdmin.RETOUR)
        version?.let { Rappel(it, langue, fuseau) }
        if (formulaire == null) {
            if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
        } else {
            Champs(formulaire, gestes.saisir)
            if (version != null) Publication(version, formulaire, etat.suivi, gestes.publier)
        }
    }
}

@Composable
private fun Champs(formulaire: FormulaireDEquipe, onChange: (FormulaireDEquipe) -> Unit) {
    if (ChampsDeTexteLegal.TYPE in formulaire.valeurs) {
        ChampDeListe(
            champ = ChampsDeTexteLegal.TYPE,
            libelle = texte("admin.strings.key"),
            options = TypeDeTexteLegal.entries.map { it.code to texte(VersionLegale.cleDe(it.code)) },
            formulaire = formulaire,
            onChange = onChange,
        )
        ChampDeTexteLong(
            champ = ChampsDeTexteLegal.VERSION,
            libelle = texte("admin.legal.version"),
            formulaire = formulaire,
            onChange = onChange,
            aide = texte("admin.legal.version.hint"),
        )
    }
    ChampDeTexteLong(
        ChampsDeTexteLegal.TITRE, texte("admin.text.heading"), formulaire, onChange,
    )
    ChampDeTexteLong(
        champ = ChampsDeTexteLegal.CORPS,
        libelle = texte("admin.text.body"),
        formulaire = formulaire,
        onChange = onChange,
        lignes = LIGNES_DU_CORPS,
    )
}

private const val LIGNES_DU_CORPS = 10

/**
 * PUBLIER EST IRRÉVERSIBLE. Le bouton reste fermé tant que l'écran porte une correction
 * non enregistrée : c'est la version en base qui partirait, pas celle qu'on lit.
 */
@Composable
private fun Publication(
    version: VersionLegale,
    formulaire: FormulaireDEquipe,
    suivi: SuiviDEcran,
    onPublier: () -> Unit,
) {
    val avertissement = texte("admin.legal.publish.warning")
    CarteDAdministration {
        TexteDAppoint(avertissement)
        if (formulaire.estModifie) {
            TexteDAppoint(
                texte("admin.legal.publish.unsaved"), Modifier.testTag(EtiquettesAdmin.MOTIF),
            )
        }
        GesteAConfirmer(
            geste = texte("admin.legal.publish"),
            sujet = "${texte(version.cleDuType)}, ${version.version}",
            message = avertissement,
            onConfirmer = onPublier,
            etiquetteDeTest = EtiquettesAdmin.PUBLIER,
            actif = !suivi.enCours && !formulaire.estModifie,
        )
    }
}
