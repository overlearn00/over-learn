package fr.overlearn.app.ui.admin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.enfant.CarteDeRessource
import fr.overlearn.core.admin.ApercuDeContenu
import fr.overlearn.core.admin.ChampsDeContenu
import fr.overlearn.core.admin.ContenuDExercice
import fr.overlearn.core.admin.ContenuDeLecon
import fr.overlearn.core.admin.DateDeMiseEnLigne
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.EntreeDAdministration
import fr.overlearn.core.admin.FicheDeContenu
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.RedactionDeContenu
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.enfant.TypeDExercice
import fr.overlearn.designtokens.OverLearnSpace

/**
 * CRÉER OU MODIFIER UN EXERCICE, UN TEXTE OU UNE LEÇON — port de
 * `exercise-form.tsx`, `text-form.tsx`, `lesson-form.tsx` et de leurs pages.
 *
 * L'écran montre les champs que le formulaire porte, et eux seuls : c'est
 * `RedactionDeContenu` qui sait qu'une traduction n'a ni image ni date.
 */
@Composable
internal fun FicheDeContenuEcran(
    entite: EntiteDeContenu,
    etat: EtatDesContenus,
    role: RoleDEquipe,
    langue: String,
    fuseau: String?,
    gestes: GestesDeContenu,
    onEntree: (EntreeDAdministration) -> Unit,
) {
    val mots = MotsDeContenu.pour(entite)
    val formulaire = etat.formulaire
    CadreDEcran(
        titre = texte(if (etat.estUneCreation) mots.creation else mots.modification),
        etiquette = EtiquettesAdmin.FICHE,
        action = {
            // Sous le formulaire, et toujours visible : le message d'un refus ne
            // demande pas de remonter dix écrans.
            MessagesDeContenu(etat.cleDeSucces, formulaire?.cleDuMessage ?: etat.cleDErreur)
            // Un formulaire resté à l'écran après une relecture ratée montre un
            // statut et un motif d'avant : le geste de relire reste offert.
            if (etat.cleDErreur != null) Actualiser(etat.enCours, gestes.actualiser)
            if (formulaire != null) {
                if (formulaire.estModifie) {
                    LienSecondaire(
                        libelle = texte("common.cancel"),
                        onClick = gestes.annulerLaSaisie,
                        etiquetteDeTest = EtiquettesAdmin.ANNULER_LA_SAISIE,
                        actif = !etat.enEcriture,
                    )
                }
                BoutonPrincipal(
                    libelle = texte(if (etat.enEcriture) "common.loading" else "common.save"),
                    onClick = gestes.enregistrer,
                    actif = !etat.enCours,
                    etiquetteDeTest = EtiquettesAdmin.ENREGISTRER,
                )
            }
        },
    ) {
        LienSecondaire(texte("common.back"), gestes.retour, EtiquettesAdmin.RETOUR)
        if (formulaire == null) {
            if (etat.enLecture) TexteDAppoint(texte("common.loading"))
        } else {
            etat.fiche?.let { fiche ->
                Circuit(entite, fiche, etat, role, langue, gestes)
                ChoixDeLangueDEdition(
                    choisie = etat.langue,
                    vide = fiche.estVide(etat.langue),
                    onChoisir = gestes.changerDeLangue,
                )
            }
            Champs(entite, etat, formulaire, langue, fuseau, gestes, onEntree)
            Apercu(entite, etat, formulaire, langue, gestes)
        }
    }
}

/** Le statut, ce qui empêche de publier, l'historique et la suppression. */
@Composable
private fun Circuit(
    entite: EntiteDeContenu,
    fiche: FicheDeContenu,
    etat: EtatDesContenus,
    role: RoleDEquipe,
    langue: String,
    gestes: GestesDeContenu,
) {
    var aConfirmer by rememberSaveable { mutableStateOf(false) }
    val motif = etat.motifNonPubliable
    val statut = fiche.statut
    CarteDAdministration {
        if (entite == EntiteDeContenu.EXERCICE) TitreDeSection(texte("admin.type.${fiche.type}"))
        statut?.let { EtiquetteDeStatut(it) }
        if (motif == null) {
            TexteDAppoint(
                texte("admin.publishable"), Modifier.testTag(EtiquettesAdmin.PUBLIABLE),
            )
        } else if (
            statut == null || StatutDeContenu.PUBLIE !in etat.reglages.transitions(statut, role)
        ) {
            // Sinon `BoutonsDeStatut` l'écrit lui-même, sous « Publier ».
            TexteDAppoint(
                texte("admin.blocked", mapOf("reason" to motif)),
                Modifier.testTag(EtiquettesAdmin.MOTIF),
            )
        }
        statut?.let {
            BoutonsDeStatut(
                statut = it,
                role = role,
                reglages = etat.reglages,
                motif = motif,
                enCours = etat.enCours,
                onChanger = { vers -> gestes.changerLeStatut(fiche.id, vers) },
            )
        }
        LienSecondaire(
            libelle = texte("admin.action.history"),
            onClick = { gestes.ouvrirLHistorique(fiche.id) },
            etiquetteDeTest = EtiquettesAdmin.HISTORIQUE,
        )
        BoutonDeRetrait(
            libelle = texte("admin.action.delete"),
            onClick = { aConfirmer = true },
            etiquetteDeTest = EtiquettesAdmin.SUPPRIMER,
            actif = etat.motifNonSupprimable == null && !etat.enCours,
        )
        etat.motifNonSupprimable?.let {
            TexteDAppoint(
                texte("admin.delete.blocked", mapOf("reason" to it)),
                Modifier.testTag(EtiquettesAdmin.MOTIF_DE_SUPPRESSION),
            )
        }
    }
    if (aConfirmer) {
        ConfirmationDeRetrait(
            geste = texte("admin.action.delete"),
            message = fiche.titre(langue),
            onConfirmer = {
                aConfirmer = false
                gestes.supprimer()
            },
            onAnnuler = { aConfirmer = false },
        )
    }
}

// ------------------------------------------------------------------- champs

@Composable
private fun Champs(
    entite: EntiteDeContenu,
    etat: EtatDesContenus,
    formulaire: FormulaireDEquipe,
    langue: String,
    fuseau: String?,
    gestes: GestesDeContenu,
    onEntree: (EntreeDAdministration) -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackMd)) {
        Rangement(entite, etat, formulaire, langue, gestes.saisir)
        when (entite) {
            EntiteDeContenu.EXERCICE -> Exercice(formulaire, gestes.saisir)
            EntiteDeContenu.TEXTE -> Texte(etat, formulaire, langue, gestes.saisir, onEntree)
            else -> Lecon(formulaire, gestes.saisir)
        }
        if (ChampsDeContenu.PUBLIER_LE in formulaire.valeurs) {
            ChampDeDate(
                champ = ChampsDeContenu.PUBLIER_LE,
                libelle = texte("admin.content.publishAt"),
                formulaire = formulaire,
                onChange = gestes.saisir,
                aide = texte(
                    "admin.content.publishAt.hint",
                    mapOf("zone" to DateDeMiseEnLigne.zone(fuseau).id),
                ),
                langue = langue,
                fuseau = fuseau,
            )
        }
    }
}

/** Slug, type, matière, niveau, thème et texte rattaché, quand ils se corrigent. */
@Composable
private fun Rangement(
    entite: EntiteDeContenu,
    etat: EtatDesContenus,
    formulaire: FormulaireDEquipe,
    langue: String,
    onChange: (FormulaireDEquipe) -> Unit,
) {
    val references = etat.references

    @Composable
    fun liste(
        champ: String,
        libelle: String,
        options: List<Pair<String, String>>,
        aide: String? = null,
    ) {
        if (champ in formulaire.valeurs) {
            ChampDeListe(champ, libelle, options, formulaire, onChange, aide)
        }
    }

    if (ChampsDeContenu.SLUG in formulaire.valeurs) {
        val lecon = entite == EntiteDeContenu.LECON
        ChampDeTexteLong(
            champ = ChampsDeContenu.SLUG,
            libelle = texte(if (lecon) "admin.lesson.slug" else "admin.text.slug"),
            formulaire = formulaire,
            onChange = onChange,
            aide = texte("admin.text.slug.hint"),
        )
    }
    liste(
        ChampsDeContenu.TYPE,
        texte("admin.exercise.type"),
        TypeDExercice.entries.map { it.code to texte("admin.type.${it.code}") },
    )
    liste(
        ChampsDeContenu.MATIERE, texte("admin.subject"), options(references.matieres, langue),
    )
    liste(ChampsDeContenu.NIVEAU, texte("admin.level"), options(references.niveaux, langue))
    liste(ChampsDeContenu.THEME, texte("admin.text.theme"), options(references.themes, langue))
    liste(
        champ = ChampsDeContenu.TEXTE_LIE,
        libelle = texte("admin.exercise.text"),
        options = listOf("" to texte("admin.exercise.text.none")) +
            references.textes.map { it.id to it.titre(langue) },
        aide = texte("admin.exercise.text.hint"),
    )
}

@Composable
private fun Exercice(formulaire: FormulaireDEquipe, onChange: (FormulaireDEquipe) -> Unit) {
    ChampDeTexteLong(
        champ = ChampsDeContenu.CONSIGNE,
        libelle = texte("admin.exercise.prompt"),
        formulaire = formulaire,
        onChange = onChange,
        lignes = 3,
    )
    TexteDAppoint(texte("admin.exercise.choice.hint"))
    val propositions = ContenuDExercice.IDENTIFIANTS.indices
        .filter { ChampsDeContenu.choix(it) in formulaire.valeurs }
    propositions.forEach { position ->
        ChampDeTexteLong(
            champ = ChampsDeContenu.choix(position),
            libelle = texte("admin.exercise.choice", mapOf("n" to position + 1)),
            formulaire = formulaire,
            onChange = onChange,
        )
    }
    if (ChampsDeContenu.BONNE_REPONSE in formulaire.valeurs) {
        ChampDeListe(
            champ = ChampsDeContenu.BONNE_REPONSE,
            libelle = texte("admin.exercise.correct"),
            options = propositions.map {
                ContenuDExercice.IDENTIFIANTS[it] to
                    texte("admin.exercise.choice", mapOf("n" to it + 1))
            },
            formulaire = formulaire,
            onChange = onChange,
            aide = texte("admin.exercise.correct.hint"),
        )
    }
    ChampDeTexteLong(
        champ = ChampsDeContenu.EXPLICATION,
        libelle = texte("admin.exercise.explanation"),
        formulaire = formulaire,
        onChange = onChange,
        aide = texte("admin.exercise.explanation.hint"),
        lignes = 3,
    )
}

@Composable
private fun Texte(
    etat: EtatDesContenus,
    formulaire: FormulaireDEquipe,
    langue: String,
    onChange: (FormulaireDEquipe) -> Unit,
    onEntree: (EntreeDAdministration) -> Unit,
) {
    if (ChampsDeContenu.IMAGE in formulaire.valeurs) {
        ChampDeListe(
            champ = ChampsDeContenu.IMAGE,
            libelle = texte("admin.text.media"),
            options = listOf("" to texte("admin.text.media.none")) +
                options(etat.references.images, langue),
            formulaire = formulaire,
            onChange = onChange,
            aide = texte("admin.text.media.hint"),
            vignette = vignettesDesChoix(
                etat.references.images.associate { it.valeur to it.path.orEmpty() },
            ),
        )
        LienDEntree(
            libelle = texte("admin.media.new"),
            entree = EntreeDAdministration.MEDIAS,
            etiquetteDeTest = EtiquettesAdmin.ENVOYER_UNE_IMAGE,
            onOuvrir = onEntree,
        )
    }
    ChampDeTexteLong(
        champ = ChampsDeContenu.TITRE,
        libelle = texte("admin.text.heading"),
        formulaire = formulaire,
        onChange = onChange,
    )
    ChampDeTexteLong(
        champ = ChampsDeContenu.CORPS,
        libelle = texte("admin.text.body"),
        formulaire = formulaire,
        onChange = onChange,
        lignes = 12,
    )
}

@Composable
private fun Lecon(formulaire: FormulaireDEquipe, onChange: (FormulaireDEquipe) -> Unit) {
    ChampDeTexteLong(
        champ = ChampsDeContenu.TITRE,
        libelle = texte("admin.lesson.heading"),
        formulaire = formulaire,
        onChange = onChange,
    )
    ChampDeTexteLong(
        champ = ChampsDeContenu.RESUME,
        libelle = texte("admin.lesson.summary"),
        formulaire = formulaire,
        onChange = onChange,
        aide = texte("admin.lesson.summary.hint"),
        lignes = 3,
    )

    val sections = RedactionDeContenu.sections(formulaire)
    val genres = listOf("" to texte("admin.lesson.section.kind.none")) +
        ContenuDeLecon.GENRES.map { it to texte("lesson.kind.$it") }
    TitreDeSection(texte("admin.lesson.sections"))
    TexteDAppoint(texte("admin.lesson.sections.hint"))
    TexteDAppoint(
        texte(
            "admin.lesson.section.count",
            mapOf("count" to sections.count { it.estComplete }),
        ),
    )
    // Remplir une des dernières en fait apparaître une autre, jusqu'à vingt.
    for (numero in 1..ContenuDeLecon.emplacements(sections)) {
        val variables = mapOf("number" to numero)
        CarteDAdministration {
            ChampDeTexteLong(
                champ = ChampsDeContenu.titreDeSection(numero),
                libelle = texte("admin.lesson.section.heading", variables),
                formulaire = formulaire,
                onChange = onChange,
            )
            ChampDeTexteLong(
                champ = ChampsDeContenu.corpsDeSection(numero),
                libelle = texte("admin.lesson.section.body", variables),
                formulaire = formulaire,
                onChange = onChange,
                lignes = 5,
            )
            ChampDeListe(
                champ = ChampsDeContenu.genreDeSection(numero),
                libelle = texte("admin.lesson.section.kind", variables),
                options = genres,
                formulaire = formulaire,
                onChange = onChange,
            )
        }
    }
}

// ------------------------------------------------------------------- aperçu

/** L'entrée de l'aperçu : la carte de la bibliothèque, puis l'écran de l'enfant. */
@Composable
private fun Apercu(
    entite: EntiteDeContenu,
    etat: EtatDesContenus,
    formulaire: FormulaireDEquipe,
    langue: String,
    gestes: GestesDeContenu,
) {
    if (!ApercuDeContenu.estPossible(entite, formulaire)) return
    Text(
        text = texte("admin.preview.intro"),
        style = MaterialTheme.typography.bodyMedium,
    )
    if (entite != EntiteDeContenu.EXERCICE) {
        val matiere = formulaire[ChampsDeContenu.MATIERE]
            .ifEmpty { etat.fiche?.matiere.orEmpty() }
        val matieres = options(etat.references.matieres, langue).toMap()
        CarteDeRessource(
            entree = ApercuDeContenu.ressource(entite, formulaire, etat.langue, matiere),
            nomDeMatiere = { code -> matieres[code] ?: code.orEmpty() },
            onOuvrir = { if (!etat.enCours) gestes.ouvrirLApercu() },
        )
    }
    LienSecondaire(
        libelle = texte("admin.preview.title"),
        onClick = gestes.ouvrirLApercu,
        etiquetteDeTest = EtiquettesAdmin.OUVRIR_L_APERCU,
        actif = !etat.enCours,
    )
}
