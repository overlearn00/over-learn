package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Card
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilterChip
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.enfant.EntreeDeBibliotheque
import fr.overlearn.core.vides.EtatDuContenu
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.core.vides.etatDuContenu
import fr.overlearn.core.enfant.TypeDeRessource
import fr.overlearn.designtokens.OverLearnComponent
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * L'ONGLET « COURS » : la bibliothèque de l'enfant.
 *
 * ELLE NE TRIE NI NE FILTRE RIEN. Les deux filtres — le type et la matière —
 * partent à `child_library`, qui compose la liste des deux tables, la trie et
 * joint l'avancement. Garder la liste entière pour en cacher une partie
 * reviendrait à filtrer deux fois, une fois bien et une fois autrement.
 *
 * LE VIDE NE S'ANNONCE QU'UNE FOIS LA LISTE LUE : tant que `bibliothequeLue`
 * est faux, l'écran attend. Dire « rien pour ton niveau » pendant un chargement
 * serait mentir à un enfant une seconde sur deux.
 *
 * UN SEUL ACCENT : aucune carte n'est corail ici — c'est une liste, rien n'y
 * fait avancer plus qu'autre chose. Le corail attend le bouton « Page
 * suivante » du lecteur.
 */
@Composable
public fun CoursEcran(
    etat: EtatDeLecture,
    nomDeMatiere: (String?) -> String,
    matieres: List<String>,
    onFiltrer: (TypeDeRessource?, String?) -> Unit,
    onOuvrir: (EntreeDeBibliotheque) -> Unit,
    onFermer: () -> Unit,
) {
    CadreDEcran(
        titre = texte("courses.title"),
        intro = texte("courses.intro"),
        etiquette = EtiquettesEnfant.COURS,
        action = {
            LienSecondaire(
                libelle = texte("common.back"),
                onClick = onFermer,
                etiquetteDeTest = EtiquettesEnfant.COURS_FERMER,
            )
        },
    ) {
        etat.cleDErreur?.let {
            Encart(texte(it), etiquetteDeTest = EtiquettesEnfant.ERREUR)
        }

        FiltreDeType(etat.filtreDeType, etat.filtreDeMatiere, onFiltrer)
        if (matieres.isNotEmpty()) {
            FiltreDeMatiere(etat, matieres, nomDeMatiere, onFiltrer)
        }

        /*
          « REPRENDRE » N'EST PAS ICI : ELLE EST SUR L'ACCUEIL.

          La bande montrait les lectures commencées JUSTE AU-DESSUS de la
          bibliothèque, qui contient les mêmes ressources : l'enfant voyait
          deux fois la même carte, à deux endroits de l'écran, et rien ne
          disait laquelle il venait d'ouvrir. Relevé en recette A5.

          Le web (`apps/web/app/enfant/page.tsx`) et iOS (`ChildHomeView`) la
          posent tous deux sur l'accueil, sous l'exercice du jour, et la clé
          de son titre le disait depuis le début : `child.home.resume`.

        */
        when (etatDuContenu(lu = etat.bibliothequeLue, garni = etat.entrees.isNotEmpty())) {
            // `bibliothequeLue` existe depuis A4 : annoncer le vide pendant un
            // chargement, c'est mentir à un enfant.
            EtatDuContenu.CHARGEMENT -> CircularProgressIndicator(
                modifier = Modifier.testTag(EtiquettesEnfant.CHARGEMENT),
            )

            // RIEN DE PUBLIÉ POUR SON NIVEAU, et la phrase dit que ça arrive :
            // ce n'est pas l'enfant qui a mal fait.
            EtatDuContenu.VIDE -> EtatVide(
                vide = VideNomme.COURS_BIBLIOTHEQUE,
                etiquetteDeTest = EtiquettesEnfant.COURS_VIDE,
            )

            EtatDuContenu.GARNI -> etat.entrees.forEach { entree ->
                CarteDeRessource(entree, nomDeMatiere, onOuvrir)
            }
        }
    }
}

/**
 * LES TROIS CHOIX DE TYPE : tout, les textes, les leçons.
 *
 * « Tout » est un CHOIX et non l'absence de choix : sans lui, un enfant qui a
 * touché « Leçons » n'aurait aucun moyen de revenir à la liste entière.
 */
@Composable
private fun FiltreDeType(
    choisi: TypeDeRessource?,
    matiere: String?,
    onFiltrer: (TypeDeRessource?, String?) -> Unit,
) {
    Text(text = texte("courses.filter.type"), style = MaterialTheme.typography.labelLarge)
    Row(
        modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
    ) {
        PastilleDeFiltre(
            libelle = texte("courses.filter.all"),
            choisie = choisi == null,
            etiquetteDeTest = EtiquettesEnfant.COURS_FILTRE_TOUT,
            onClick = { onFiltrer(null, matiere) },
        )
        PastilleDeFiltre(
            libelle = texte("courses.filter.texts"),
            choisie = choisi == TypeDeRessource.TEXTE,
            etiquetteDeTest = EtiquettesEnfant.COURS_FILTRE_TEXTES,
            onClick = { onFiltrer(TypeDeRessource.TEXTE, matiere) },
        )
        PastilleDeFiltre(
            libelle = texte("courses.filter.lessons"),
            choisie = choisi == TypeDeRessource.LECON,
            etiquetteDeTest = EtiquettesEnfant.COURS_FILTRE_LECONS,
            onClick = { onFiltrer(TypeDeRessource.LECON, matiere) },
        )
    }
}

/** Les matières de l'enfant, plus « Tout ». Les codes viennent de la base. */
@Composable
private fun FiltreDeMatiere(
    etat: EtatDeLecture,
    matieres: List<String>,
    nomDeMatiere: (String?) -> String,
    onFiltrer: (TypeDeRessource?, String?) -> Unit,
) {
    Text(text = texte("courses.filter.subject"), style = MaterialTheme.typography.labelLarge)
    Row(
        modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
    ) {
        PastilleDeFiltre(
            libelle = texte("courses.filter.all"),
            choisie = etat.filtreDeMatiere == null,
            etiquetteDeTest = EtiquettesEnfant.COURS_MATIERE_TOUT,
            onClick = { onFiltrer(etat.filtreDeType, null) },
        )
        matieres.forEach { code ->
            PastilleDeFiltre(
                libelle = nomDeMatiere(code),
                choisie = etat.filtreDeMatiere == code,
                etiquetteDeTest = EtiquettesEnfant.coursMatiere(code),
                onClick = { onFiltrer(etat.filtreDeType, code) },
            )
        }
    }
}

@Composable
private fun PastilleDeFiltre(
    libelle: String,
    choisie: Boolean,
    etiquetteDeTest: String,
    onClick: () -> Unit,
) {
    FilterChip(
        selected = choisie,
        onClick = onClick,
        label = { Text(text = libelle, style = MaterialTheme.typography.labelLarge) },
        modifier = Modifier
            .heightIn(min = OverLearnSize.touchTarget)
            .testTag(etiquetteDeTest),
    )
}

/**
 * UNE RESSOURCE, AVEC SON AVANCEMENT — COMPTÉ PAR LA BASE.
 *
 * `pagesLues` et `pagesEnTout` viennent de `child_library`. L'écran ne compte
 * rien : il met en forme un chiffre déjà rendu, avec le pluriel de la langue
 * (`courses.progress`).
 *
 * CE QUI MANQUE ICI, ÉCRIT PLUTÔT QUE SUBI : l'illustration de la ressource.
 * Le web la joint vers `media` en TypeScript ; l'écrire ici serait la troisième
 * écriture de la même jointure, et une PR la déplacera en SQL
 * (`docs/ios/logique-a-deplacer.md`). La carte s'affiche donc sans image.
 */
@Composable
internal fun CarteDeRessource(
    entree: EntreeDeBibliotheque,
    nomDeMatiere: (String?) -> String,
    onOuvrir: (EntreeDeBibliotheque) -> Unit,
) {
    Card(
        onClick = { onOuvrir(entree) },
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = OverLearnSize.touchTarget)
            .testTag(EtiquettesEnfant.ressource(entree.id)),
    ) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
        ) {
            Text(text = entree.titre, style = MaterialTheme.typography.titleMedium)
            Text(
                text = texte(
                    "resource.meta",
                    mapOf(
                        "subject" to nomDeMatiere(entree.codeDeMatiere),
                        "type" to texte(entree.type.cleDuNom),
                    ),
                ),
                style = MaterialTheme.typography.labelLarge,
            )
            if (entree.resume.isNotBlank()) {
                Text(text = entree.resume, style = MaterialTheme.typography.bodyMedium)
            }
            Avancement(entree)
        }
    }
}

/**
 * L'AVANCEMENT EN TROIS PHRASES POSSIBLES, et chacune dit vrai.
 *
 * Terminé, commencé, pas commencé. « 0 page lue sur 3 » serait exact et
 * décourageant ; `courses.progress.none` existe pour cela.
 */
@Composable
private fun Avancement(entree: EntreeDeBibliotheque) {
    val texteDAvancement = when {
        entree.terminee -> texte("courses.completed")
        entree.pagesLues <= 0 -> texte("courses.progress.none")
        else -> texte(
            "courses.progress",
            mapOf("read" to entree.pagesLues, "total" to entree.pagesEnTout),
        )
    }
    Text(
        text = texteDAvancement,
        style = MaterialTheme.typography.bodyMedium,
        modifier = Modifier.testTag(EtiquettesEnfant.COURS_AVANCEMENT),
    )
    if (entree.pagesEnTout > 0 && entree.pagesLues > 0) {
        LinearProgressIndicator(
            progress = {
                (entree.pagesLues.toFloat() / entree.pagesEnTout.toFloat()).coerceIn(0f, 1f)
            },
            // Même règle que l'écran de progression : la piste a ses propres
            // tokens, et le corail reste au bouton qui fait avancer.
            modifier = Modifier.fillMaxWidth(),
            color = LocalPalette.current.pisteRemplissage,
            trackColor = LocalPalette.current.pisteFond,
        )
    }
}
