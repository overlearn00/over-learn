package fr.overlearn.app.ui.admin

import android.net.Uri
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import fr.overlearn.app.donnees.FichiersDeLAppareil
import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.colonnesDeFichier
import fr.overlearn.app.donnees.importer
import fr.overlearn.app.donnees.lignesDExport
import fr.overlearn.app.donnees.verifierUnImport
import fr.overlearn.core.admin.EtatDImport
import fr.overlearn.core.admin.Export
import fr.overlearn.core.admin.FichierCsv
import fr.overlearn.core.admin.FormatDExport
import fr.overlearn.core.admin.GenreDeFichier
import fr.overlearn.core.admin.ModeleDImport
import fr.overlearn.core.api.ErrorKeys
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Un fichier entier, en mémoire, qui attend que la personne dise où le mettre. */
public class FichierPret(
    public val nom: String,
    public val format: FormatDExport,
    public val octets: ByteArray,
)

/** Où en est la remise d'un modèle ou d'un export. */
public data class EtatDeRemise(
    val enCours: Boolean = false,
    val pret: FichierPret? = null,
    /** Les exercices absents du fichier. Au-dessus de zéro, on le dit d'abord. */
    val laisses: Int = 0,
    /** Le sélecteur du système reste à ouvrir. Une fois, même si l'écran tourne. */
    val aPlacer: Boolean = false,
    val cleDeSucces: String? = null,
    val cleDErreur: String? = null,
)

public data class EtatDesImports(
    val imports: Map<GenreDeFichier, EtatDImport> =
        GenreDeFichier.entries.associateWith { EtatDImport(it) },
    val remise: EtatDeRemise = EtatDeRemise(),
) {
    public fun pour(genre: GenreDeFichier): EtatDImport = imports.getValue(genre)
}

/**
 * L'IMPORT ET L'EXPORT (lot A4). La base vérifie et écrit ; ici on lit un fichier, on
 * l'envoie, et on montre sa réponse. Les étapes, et ce qui part à chacune, sont dans
 * [EtatDImport].
 */
public class ImportViewModel(
    private val passerelle: PasserelleEquipe,
    private val fichiers: FichiersDeLAppareil,
) : ViewModel() {

    private val _etat = MutableStateFlow(EtatDesImports())
    public val etat: StateFlow<EtatDesImports> = _etat.asStateFlow()

    /** L'écran depuis son début. Ce qui tourne encore garde sa place et son résultat. */
    public fun arriver() {
        _etat.update { avant ->
            EtatDesImports(
                imports = avant.imports.mapValues { (genre, ici) ->
                    if (ici.enCours) ici else EtatDImport(genre)
                },
                remise = if (avant.remise.enCours) avant.remise else EtatDeRemise(),
            )
        }
    }

    // ---------------------------------------------------------------- import

    private fun changer(genre: GenreDeFichier, geste: (EtatDImport) -> EtatDImport) {
        _etat.update { it.copy(imports = it.imports + (genre to geste(it.pour(genre)))) }
    }

    /** Un geste à la fois par genre : aucune réponse ne peut arriver après une autre. */
    private fun lancer(genre: GenreDeFichier, geste: suspend () -> Unit) {
        viewModelScope.launch {
            try {
                geste()
            } catch (refus: RefusDuServeur) {
                changer(genre) { it.echouer(refus.cle) }
            }
        }
    }

    /** Choisir un fichier le fait vérifier aussitôt, comme sur le site. */
    public fun choisir(genre: GenreDeFichier, adresse: Uri) {
        if (_etat.value.pour(genre).enCours) return
        changer(genre) { it.choisir() }
        lancer(genre) {
            val octets = fichiers.lire(adresse, FichierCsv.POIDS_MAXIMUM)
                ?: throw RefusDuServeur(TROP_LONG)
            val lu = withContext(Dispatchers.Default) {
                _etat.value.pour(genre).lire(octets)
            }
            changer(genre) { lu }
            verifier(genre)
        }
    }

    public fun changerLOption(genre: GenreDeFichier, coche: Boolean) {
        changer(genre) { it.changerLOption(coche) }
        lancer(genre) { verifier(genre) }
    }

    private suspend fun verifier(genre: GenreDeFichier) {
        val demande = _etat.value.pour(genre).aVerifier ?: return
        val rapport = withContext(Dispatchers.Default) { passerelle.verifierUnImport(demande) }
        changer(genre) { it.verifier(demande, rapport) }
    }

    public fun confirmer(genre: GenreDeFichier) {
        val (suivant, demande) = _etat.value.pour(genre).confirmer() ?: return
        changer(genre) { suivant }
        lancer(genre) {
            val resultat = withContext(Dispatchers.Default) { passerelle.importer(demande) }
            changer(genre) { it.reussir(resultat) }
        }
    }

    // ------------------------------------------------------ modèles et export

    private fun remettre(geste: (EtatDeRemise) -> EtatDeRemise) {
        _etat.update { it.copy(remise = geste(it.remise)) }
    }

    /** Le fichier se fabrique en entier avant qu'on demande où le mettre. */
    private fun preparer(fabriquer: suspend () -> Pair<FichierPret, Int>) {
        if (_etat.value.remise.enCours) return
        remettre { EtatDeRemise(enCours = true) }
        viewModelScope.launch {
            try {
                val (fichier, laisses) = withContext(Dispatchers.Default) { fabriquer() }
                remettre {
                    EtatDeRemise(pret = fichier, laisses = laisses, aPlacer = laisses == 0)
                }
            } catch (refus: RefusDuServeur) {
                remettre { EtatDeRemise(cleDErreur = refus.cle) }
            }
        }
    }

    public fun demanderUnModele(genre: GenreDeFichier) {
        preparer {
            val modele = ModeleDImport.ecrire(genre, passerelle.colonnesDeFichier(genre))
            FichierPret(genre.nomDuModele, FormatDExport.CSV, modele.toByteArray()) to 0
        }
    }

    /** [texte] : les en-têtes du classeur sont dans la langue de l'écran. */
    public fun exporter(
        genre: GenreDeFichier,
        format: FormatDExport,
        texte: (cle: String, variables: Map<String, Any>) -> String,
    ) {
        preparer {
            val colonnes = passerelle.colonnesDeFichier(genre)
            val export = passerelle.lignesDExport(genre)
            val octets = when (format) {
                FormatDExport.CLASSEUR -> Export.classeur(genre, colonnes, export.lignes, texte)
                FormatDExport.CSV -> Export.csv(colonnes, export.lignes).toByteArray()
            }
            FichierPret(format.nom(genre), format, octets) to export.laisses
        }
    }

    /** Prévenue, la personne veut quand même le fichier des autres exercices. */
    public fun exporterSansEux() {
        remettre { it.copy(laisses = 0, aPlacer = it.pret != null) }
    }

    /** Le sélecteur s'ouvre : l'écran peut être redessiné sans le rouvrir. */
    public fun placementOuvert() {
        remettre { it.copy(aPlacer = false) }
    }

    /** [adresse] : l'emplacement choisi, ou `null` si la personne a renoncé. */
    public fun placer(adresse: Uri?) {
        val fichier = _etat.value.remise.pret
        if (adresse == null) {
            abandonner()
            return
        }
        remettre { EtatDeRemise(enCours = true) }
        viewModelScope.launch {
            try {
                if (fichier == null) {
                    // Le système a fermé l'application pendant le choix : l'export est
                    // perdu, et le document vide n'a plus de raison d'être.
                    fichiers.retirerSiVide(adresse)
                    throw RefusDuServeur(ErrorKeys.GENERIC)
                }
                fichiers.ecrire(adresse, fichier.octets)
                remettre { EtatDeRemise(cleDeSucces = "admin.saved") }
            } catch (refus: RefusDuServeur) {
                remettre { EtatDeRemise(cleDErreur = refus.cle) }
            }
        }
    }

    public fun abandonner() {
        remettre { if (it.enCours) it else EtatDeRemise() }
    }

    /** Aucune application de cet appareil ne sait enregistrer un fichier. */
    public fun emplacementImpossible() {
        remettre { EtatDeRemise(cleDErreur = ErrorKeys.GENERIC) }
    }

    private companion object {
        /** « Le fichier contient trop de lignes. » : ce que la base répondrait. */
        const val TROP_LONG = "error.OL051"
    }
}
