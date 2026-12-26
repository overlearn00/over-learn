package fr.overlearn.app.ui.admin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.input.KeyboardType
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.CaseACocher
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.admin.ChampsDeReferentiel
import fr.overlearn.core.admin.FicheDeReferentiel
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.GenreDeRegle
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.Referentiel
import fr.overlearn.core.admin.estCoche
import fr.overlearn.designtokens.OverLearnSpace

/**
 * CRÉER OU MODIFIER UNE LIGNE D'UNE LISTE DE RÉFÉRENCE. L'écran montre les champs
 * que le formulaire porte, et eux seuls.
 */
@Composable
internal fun FicheDeReferentielEcran(
    referentiel: Referentiel,
    etat: EtatDesReferentiels,
    langue: String,
    gestes: GestesDeReferentiel,
) {
    val fiche = etat.fiche
    val formulaire = etat.formulaire
    val mots = MotsDeReferentiel.pour(referentiel)
    CadreDEcran(
        titre = fiche?.titre(langue) ?: texte(mots.nouveau ?: mots.titre),
        etiquette = EtiquettesAdmin.FICHE,
        action = {
            PiedDeFormulaire(
                formulaire, etat.suivi, gestes.actualiser, gestes.annulerLaSaisie,
                gestes.enregistrer,
            )
        },
    ) {
        LienSecondaire(texte("common.back"), gestes.retour, EtiquettesAdmin.RETOUR)
        if (fiche != null) Rappel(referentiel, fiche, etat, langue)
        if (formulaire == null) {
            if (etat.suivi.enLecture) TexteDAppoint(texte("common.loading"))
        } else {
            Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackMd)) {
                Champs(referentiel, etat, formulaire, langue, gestes.saisir)
            }
            if (fiche != null && referentiel == Referentiel.QUESTION) {
                SuppressionDeQuestion(fiche, etat, gestes)
            }
        }
    }
}

/**
 * Le message, « Annuler » et « Enregistrer », sous le formulaire et toujours
 * visibles. Après une erreur, relire l'écran reste offert.
 */
@Composable
internal fun PiedDeFormulaire(
    formulaire: FormulaireDEquipe?,
    suivi: SuiviDEcran,
    onActualiser: () -> Unit,
    onAnnuler: () -> Unit,
    onEnregistrer: () -> Unit,
    cleDuBouton: String = "common.save",
) {
    MessagesDeContenu(suivi.cleDeSucces, formulaire?.cleDuMessage ?: suivi.cleDErreur)
    if (suivi.cleDErreur != null) Actualiser(suivi.enCours, onActualiser)
    if (formulaire == null) return
    if (formulaire.estModifie) {
        LienSecondaire(
            libelle = texte("common.cancel"),
            onClick = onAnnuler,
            etiquetteDeTest = EtiquettesAdmin.ANNULER_LA_SAISIE,
            actif = !suivi.enEcriture,
        )
    }
    BoutonPrincipal(
        libelle = texte(if (suivi.enEcriture) "common.loading" else cleDuBouton),
        onClick = onEnregistrer,
        actif = !suivi.enCours,
        etiquetteDeTest = EtiquettesAdmin.ENREGISTRER,
    )
}

/** Ce qu'il faut savoir avant de changer : code, publication, enfants inscrits. */
@Composable
private fun Rappel(
    referentiel: Referentiel,
    fiche: FicheDeReferentiel,
    etat: EtatDesReferentiels,
    langue: String,
) {
    if (referentiel != Referentiel.QUESTION) TexteDAppoint(fiche.cle)
    if (referentiel.ditPourquoiPublier && fiche.cle in etat.motifs) {
        val motif = etat.motifs[fiche.cle]
        if (motif == null) {
            TexteDAppoint(
                texte("admin.publishable"), Modifier.testTag(EtiquettesAdmin.PUBLIABLE),
            )
        } else {
            TexteDAppoint(
                texte("admin.blocked", mapOf("reason" to motif)),
                Modifier.testTag(EtiquettesAdmin.MOTIF),
            )
        }
    }
    if (referentiel == Referentiel.BADGE) {
        regleEnMots(fiche.rule, etat.citees, langue)?.let {
            TexteDAppoint(texte("admin.badge.rule.current", mapOf("rule" to it)))
        }
    }
    if (referentiel == Referentiel.NIVEAU) {
        // Répété ici : c'est l'écran où l'on ferme.
        Text(
            text = enfantsEnMots(etat.comptes.enfants(fiche.cle)),
            style = MaterialTheme.typography.bodyLarge,
            modifier = Modifier.testTag(EtiquettesAdmin.ENFANTS),
        )
    }
}

// ------------------------------------------------------------------- champs

@Composable
private fun Champs(
    referentiel: Referentiel,
    etat: EtatDesReferentiels,
    formulaire: FormulaireDEquipe,
    langue: String,
    onChange: (FormulaireDEquipe) -> Unit,
) {
    if (ChampsDeReferentiel.IDENTIFIANT in formulaire.valeurs) {
        val theme = referentiel == Referentiel.THEME
        ChampDeTexteLong(
            champ = ChampsDeReferentiel.IDENTIFIANT,
            libelle = texte(if (theme) "admin.theme.slug" else "admin.badge.code"),
            formulaire = formulaire,
            onChange = onChange,
        )
    }
    when (referentiel) {
        Referentiel.MATIERE -> Matiere(formulaire, onChange)
        Referentiel.NIVEAU -> ChampACocher(
            champ = ChampsDeReferentiel.PROPOSE,
            libelle = texte("admin.level.active"),
            formulaire = formulaire,
            onChange = onChange,
            aide = texte("admin.level.active.hint"),
        )
        Referentiel.THEME -> Theme(formulaire, onChange)
        Referentiel.BADGE -> Badge(etat, formulaire, langue, onChange)
        Referentiel.QUESTION -> Question(formulaire, onChange)
        Referentiel.AVATAR -> Unit
    }
}

@Composable
private fun Matiere(formulaire: FormulaireDEquipe, onChange: (FormulaireDEquipe) -> Unit) {
    ChampDeTexteLong(
        ChampsDeReferentiel.LIBELLE, texte("admin.subject.label"), formulaire, onChange,
    )
    ChampDeTexteLong(
        champ = ChampsDeReferentiel.LIBELLE_COURT,
        libelle = texte("admin.subject.shortLabel"),
        formulaire = formulaire,
        onChange = onChange,
        aide = texte("admin.subject.shortLabel.hint"),
    )
    ChampDeNombre(
        ChampsDeReferentiel.RANG, texte("admin.subject.order"), formulaire, onChange,
    )
    ChampACocher(
        ChampsDeReferentiel.PROPOSE, texte("admin.subject.active"), formulaire, onChange,
    )
}

@Composable
private fun Theme(formulaire: FormulaireDEquipe, onChange: (FormulaireDEquipe) -> Unit) {
    ChampDeTexteLong(
        ChampsDeReferentiel.LIBELLE, texte("admin.theme.label"), formulaire, onChange,
    )
    ChampDeTexteLong(
        champ = ChampsDeReferentiel.DESCRIPTION,
        libelle = texte("admin.theme.description"),
        formulaire = formulaire,
        onChange = onChange,
        lignes = 2,
    )
    ChampDeNombre(ChampsDeReferentiel.RANG, texte("admin.theme.order"), formulaire, onChange)
    if (ChampsDeReferentiel.PROPOSE in formulaire.valeurs) {
        ChampACocher(
            ChampsDeReferentiel.PROPOSE, texte("admin.theme.active"), formulaire, onChange,
        )
    }
}

@Composable
private fun Badge(
    etat: EtatDesReferentiels,
    formulaire: FormulaireDEquipe,
    langue: String,
    onChange: (FormulaireDEquipe) -> Unit,
) {
    ChampDeTexteLong(
        ChampsDeReferentiel.LIBELLE, texte("admin.badge.label"), formulaire, onChange,
    )
    ChampDeTexteLong(
        champ = ChampsDeReferentiel.DESCRIPTION,
        libelle = texte("admin.badge.description"),
        formulaire = formulaire,
        onChange = onChange,
        lignes = 2,
    )
    ChampDeTexteLong(
        champ = ChampsDeReferentiel.ICONE,
        libelle = texte("admin.badge.icon"),
        formulaire = formulaire,
        onChange = onChange,
        aide = texte("admin.badge.icon.hint"),
    )
    ChampDeNombre(ChampsDeReferentiel.RANG, texte("admin.theme.order"), formulaire, onChange)
    Condition(etat, formulaire, langue, onChange)
}

/** La condition d'un badge : son genre, puis les seuls champs que ce genre emploie. */
@Composable
private fun Condition(
    etat: EtatDesReferentiels,
    formulaire: FormulaireDEquipe,
    langue: String,
    onChange: (FormulaireDEquipe) -> Unit,
) {
    val matieres = etat.citees.filter { it.estPropose }.map { it.cle to it.titre(langue) }
    ChampDeListe(
        champ = ChampsDeReferentiel.GENRE,
        libelle = texte("admin.badge.rule"),
        options = GenreDeRegle.entries.map { it.code to texte(it.cle) },
        formulaire = formulaire,
        onChange = onChange,
    )
    when (GenreDeRegle.depuis(formulaire[ChampsDeReferentiel.GENRE])) {
        GenreDeRegle.JOURS_D_AFFILEE -> Combien(formulaire, onChange)

        GenreDeRegle.BONNES_REPONSES -> {
            Combien(formulaire, onChange)
            ChampACocher(
                champ = ChampsDeReferentiel.SANS_INDICE,
                libelle = texte("admin.badge.rule.withoutHints"),
                formulaire = formulaire,
                onChange = onChange,
            )
            ChampDeListe(
                champ = ChampsDeReferentiel.MATIERE,
                libelle = texte("admin.badge.rule.subject"),
                options = listOf("" to texte("admin.badge.rule.subject.any")) + matieres,
                formulaire = formulaire,
                onChange = onChange,
            )
        }

        GenreDeRegle.MAITRISE -> {
            ChampDeListe(
                champ = ChampsDeReferentiel.MATIERE,
                libelle = texte("admin.badge.rule.subject"),
                options = matieres,
                formulaire = formulaire,
                onChange = onChange,
            )
            ChampDeNombre(
                champ = ChampsDeReferentiel.TAUX,
                libelle = texte("admin.badge.rule.threshold"),
                formulaire = formulaire,
                onChange = onChange,
            )
            ChampDeNombre(
                champ = ChampsDeReferentiel.MINIMUM,
                libelle = texte("admin.badge.rule.minAnswers"),
                formulaire = formulaire,
                onChange = onChange,
                aide = texte("admin.badge.rule.minAnswers.hint"),
            )
        }

        // Aucune condition que l'écran sache dire : elle reste telle quelle.
        null -> Unit
    }
}

@Composable
private fun Combien(formulaire: FormulaireDEquipe, onChange: (FormulaireDEquipe) -> Unit) {
    ChampDeNombre(
        ChampsDeReferentiel.COMBIEN, texte("admin.badge.rule.count"), formulaire, onChange,
    )
}

@Composable
private fun Question(formulaire: FormulaireDEquipe, onChange: (FormulaireDEquipe) -> Unit) {
    TexteDAppoint(texte("admin.faq.lang.hint"))
    LangueDEdition.entries.forEach { langue ->
        val nom = texte(langue.cle)
        ChampDeTexteLong(
            champ = ChampsDeReferentiel.question(langue),
            libelle = "${texte("admin.faq.question")} · $nom",
            formulaire = formulaire,
            onChange = onChange,
        )
        ChampDeTexteLong(
            champ = ChampsDeReferentiel.reponse(langue),
            libelle = "${texte("admin.faq.answer")} · $nom",
            formulaire = formulaire,
            onChange = onChange,
            lignes = 4,
        )
    }
}

@Composable
internal fun ChampDeNombre(
    champ: String,
    libelle: String,
    formulaire: FormulaireDEquipe,
    onChange: (FormulaireDEquipe) -> Unit,
    aide: String? = null,
) {
    ChampDeTexteLong(
        champ, libelle, formulaire, onChange, aide, clavier = KeyboardType.Number,
    )
}

@Composable
internal fun ChampACocher(
    champ: String,
    libelle: String,
    formulaire: FormulaireDEquipe,
    onChange: (FormulaireDEquipe) -> Unit,
    aide: String? = null,
) {
    AutourDuChamp(champ, formulaire, aide) {
        CaseACocher(
            cochee = formulaire.estCoche(champ),
            onChange = { onChange(formulaire.avec(champ, ChampsDeReferentiel.coche(it))) },
            libelle = libelle,
            etiquette = EtiquettesAdmin.champ(champ),
        )
    }
}
