package fr.overlearn.app.ui.admin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.runtime.Composable
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.admin.ChampsDeFormule
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.FormuleDAbonnement
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.PeriodeDeFormule
import fr.overlearn.designtokens.OverLearnSpace

/** Créer ou modifier une formule. */
@Composable
internal fun FicheDeFormuleEcran(
    etat: EtatDesFormules,
    avecSite: Boolean,
    gestes: GestesDesFormules,
) {
    val formulaire = etat.formulaire
    CadreDEcran(
        titre = etat.formule?.let { texte("admin.plans.edit", mapOf("name" to it.nom)) }
            ?: texte("admin.plans.new"),
        etiquette = EtiquettesAdmin.FICHE,
        action = {
            PiedDeFormulaire(
                formulaire, etat.suivi, gestes.actualiser, gestes.annulerLaSaisie,
                gestes.enregistrer, cleDuBouton = "admin.plans.save",
            )
        },
    ) {
        LienSecondaire(texte("common.back"), gestes.retour, EtiquettesAdmin.RETOUR)
        if (!avecSite) AdresseDuSiteAbsente()
        if (formulaire == null) {
            if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
        } else {
            Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackMd)) {
                Noms(formulaire, gestes.saisir)
                Prix(formulaire, gestes.saisir)
            }
        }
    }
}

@Composable
private fun Noms(formulaire: FormulaireDEquipe, onChange: (FormulaireDEquipe) -> Unit) {
    ChampDeTexteLong(
        champ = ChampsDeFormule.CODE,
        libelle = texte("admin.plans.field.code"),
        formulaire = formulaire,
        onChange = onChange,
        aide = texte("admin.plans.field.code.hint"),
    )
    LangueDEdition.entries.forEach { langue ->
        ChampDeTexteLong(
            champ = ChampsDeFormule.nom(langue),
            libelle = texte("admin.plans.field.name.${langue.code}"),
            formulaire = formulaire,
            onChange = onChange,
        )
    }
    LangueDEdition.entries.forEach { langue ->
        ChampDeTexteLong(
            champ = ChampsDeFormule.contenu(langue),
            libelle = texte("admin.plans.field.features.${langue.code}"),
            formulaire = formulaire,
            onChange = onChange,
            aide = texte("admin.plans.field.features.hint"),
            lignes = LIGNES_DU_CONTENU,
        )
    }
}

private const val LIGNES_DU_CONTENU = 4

@Composable
private fun Prix(formulaire: FormulaireDEquipe, onChange: (FormulaireDEquipe) -> Unit) {
    // Le clavier entier : celui des nombres ne propose pas toujours la virgule.
    ChampDeTexteLong(
        champ = ChampsDeFormule.MONTANT,
        libelle = texte("admin.plans.field.amount"),
        formulaire = formulaire,
        onChange = onChange,
        aide = texte("admin.plans.field.amount.hint"),
    )
    ChampDeListe(
        champ = ChampsDeFormule.DEVISE,
        libelle = texte("admin.plans.field.currency"),
        options = listOf(FormuleDAbonnement.DEVISE to FormuleDAbonnement.DEVISE),
        formulaire = formulaire,
        onChange = onChange,
    )
    ChampDeListe(
        champ = ChampsDeFormule.PERIODE,
        libelle = texte("admin.plans.field.interval"),
        options = PeriodeDeFormule.entries.map { it.code to texte(it.cle) },
        formulaire = formulaire,
        onChange = onChange,
    )
    ChampDeNombre(
        champ = ChampsDeFormule.ESSAI,
        libelle = texte("admin.plans.field.trial"),
        formulaire = formulaire,
        onChange = onChange,
        aide = texte("admin.plans.field.trial.hint"),
    )
    ChampDeTexteLong(
        champ = ChampsDeFormule.CLE_STRIPE,
        libelle = texte("admin.plans.field.lookup"),
        formulaire = formulaire,
        onChange = onChange,
        aide = texte("admin.plans.field.lookup.hint"),
    )
    ChampACocher(
        ChampsDeFormule.EN_VENTE, texte("admin.plans.field.active"), formulaire, onChange,
    )
}
