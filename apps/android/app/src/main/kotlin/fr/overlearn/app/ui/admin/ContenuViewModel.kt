package fr.overlearn.app.ui.admin

import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.viewModelScope
import androidx.lifecycle.viewmodel.CreationExtras
import fr.overlearn.app.donnees.PasserelleEnfant
import fr.overlearn.app.donnees.PasserelleEquipe
import fr.overlearn.app.donnees.RefusDuServeur
import fr.overlearn.app.donnees.bonneReponse
import fr.overlearn.app.donnees.changerLeStatut
import fr.overlearn.app.donnees.contenu
import fr.overlearn.app.donnees.contenus
import fr.overlearn.app.donnees.equipe
import fr.overlearn.app.donnees.exerciceIntact
import fr.overlearn.app.donnees.motifNonPubliable
import fr.overlearn.app.donnees.motifNonSupprimable
import fr.overlearn.app.donnees.pagesDuTexte
import fr.overlearn.app.donnees.references
import fr.overlearn.app.donnees.reglagesDePublication
import fr.overlearn.app.donnees.restaurer
import fr.overlearn.app.donnees.revisions
import fr.overlearn.app.donnees.supprimer
import fr.overlearn.app.ui.enfant.EtatDIllustration
import fr.overlearn.app.ui.enfant.RessourceOuverte
import fr.overlearn.core.admin.ApercuDeContenu
import fr.overlearn.core.admin.ChampsDeContenu
import fr.overlearn.core.admin.EntiteDeContenu
import fr.overlearn.core.admin.FicheDeContenu
import fr.overlearn.core.admin.FiltresDeContenu
import fr.overlearn.core.admin.FormulaireDEquipe
import fr.overlearn.core.admin.LangueDEdition
import fr.overlearn.core.admin.Redaction
import fr.overlearn.core.admin.RedactionDeContenu
import fr.overlearn.core.admin.ReferencesDeContenu
import fr.overlearn.core.admin.ReglagesDePublication
import fr.overlearn.core.admin.RevisionDeContenu
import fr.overlearn.core.admin.StatutDeContenu
import fr.overlearn.core.enfant.IllustrationDeRessource
import kotlinx.coroutines.Job
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

/** Ce qu'on vient faire : lister, lister par statut, ou créer. */
public data class DemandeDeContenu(
    val entite: EntiteDeContenu,
    val creation: Boolean = false,
    val statut: StatutDeContenu? = null,
)

public enum class EcranDeContenu { LISTE, FICHE, HISTORIQUE, APERCU }

public data class EtatDesContenus(
    val entite: EntiteDeContenu? = null,
    val ecran: EcranDeContenu = EcranDeContenu.LISTE,
    val filtres: FiltresDeContenu = FiltresDeContenu(),
    /** `null` : pas encore lu, ce qui n'est pas une liste vide. */
    val lignes: List<FicheDeContenu>? = null,
    val references: ReferencesDeContenu = ReferencesDeContenu(),
    val reglages: ReglagesDePublication = ReglagesDePublication(),

    /** Le contenu ouvert, ou `null` pendant une création. */
    val id: String? = null,
    val fiche: FicheDeContenu? = null,
    val langue: LangueDEdition = LangueDEdition.FRANCAIS,
    /** `null` : la fiche n'est pas encore lue. */
    val formulaire: FormulaireDEquipe? = null,
    val bonneReponse: String? = null,
    val typeModifiable: Boolean = false,
    val motifNonPubliable: String? = null,
    val motifNonSupprimable: String? = null,

    val revisions: List<RevisionDeContenu>? = null,
    /** Les adresses de l'équipe. Vide pour qui n'a pas le droit de les lire. */
    val auteurs: Map<String, String> = emptyMap(),

    /** Le texte ou la leçon ouverts dans le lecteur de l'enfant. */
    val apercu: RessourceOuverte? = null,

    val enLecture: Boolean = false,
    val enEcriture: Boolean = false,
    val cleDeSucces: String? = null,
    val cleDErreur: String? = null,
) {
    val enCours: Boolean get() = enLecture || enEcriture
    val estUneCreation: Boolean get() = id == null
}

/**
 * EXERCICES, TEXTES ET LEÇONS DE L'ÉQUIPE (lot A2).
 *
 * Un seul modèle pour les trois : ce qui les distingue vit dans
 * [RedactionDeContenu]. Aucune règle ici ; la base décide et l'écran montre sa
 * réponse.
 *
 * LES SAISIES RESTENT EN MÉMOIRE par contenu et par langue, le temps de la
 * visite : changer de langue, regarder l'aperçu ou revenir à la liste ne perd
 * rien. Aucun `SavedStateHandle` (ADR 0070).
 */
public class ContenuViewModel(
    private val passerelle: PasserelleEquipe,
    /** Pour l'illustration d'un aperçu ; elle ne sert à rien d'autre. */
    private val images: PasserelleEnfant?,
    /** Le fuseau du COMPTE. */
    private val fuseau: String?,
) : ViewModel() {

    private data class CleDeSaisie(
        val entite: EntiteDeContenu,
        val id: String?,
        val langue: LangueDEdition,
    )

    private val _etat = MutableStateFlow(EtatDesContenus())
    public val etat: StateFlow<EtatDesContenus> = _etat.asStateFlow()

    private val saisies = mutableMapOf<CleDeSaisie, FormulaireDEquipe>()
    private var lecture: Job? = null

    /** Change à chaque écran : une écriture qui finit tard ne ramène personne. */
    private var visite = 0

    // ------------------------------------------------------------ navigation

    public fun demander(demande: DemandeDeContenu) {
        if (demande.creation) {
            ouvrirUneCreation(demande.entite)
        } else {
            val filtres = FiltresDeContenu(statut = demande.statut)
            aller(EtatDesContenus(entite = demande.entite, filtres = filtres))
            chargerLaListe()
        }
    }

    /**
     * La liste de [entite], si rien n'est déjà ouvert pour elle. La question se
     * pose ICI et pas à l'écran : l'état qu'il affiche peut avoir une image de
     * retard, et une création demandée à l'instant serait remplacée par la liste.
     */
    public fun assurer(entite: EntiteDeContenu) {
        if (_etat.value.entite != entite) demander(DemandeDeContenu(entite))
    }

    public fun filtrer(filtres: FiltresDeContenu) {
        aller(_etat.value.copy(filtres = filtres, lignes = null))
        chargerLaListe()
    }

    public fun nouveau() {
        _etat.value.entite?.let(::ouvrirUneCreation)
    }

    private fun ouvrirUneCreation(entite: EntiteDeContenu) {
        ouvrirUneFiche(entite, id = null)
        chargerLaFiche()
    }

    public fun ouvrir(id: String) {
        val entite = _etat.value.entite ?: return
        ouvrirUneFiche(entite, id)
        chargerLaFiche()
    }

    public fun ouvrirLHistorique(id: String) {
        val entite = _etat.value.entite ?: return
        ouvrirUneFiche(entite, id, EcranDeContenu.HISTORIQUE)
        chargerLHistorique()
    }

    private fun ouvrirUneFiche(
        entite: EntiteDeContenu,
        id: String?,
        ecran: EcranDeContenu = EcranDeContenu.FICHE,
    ) {
        aller(
            EtatDesContenus(
                entite = entite,
                ecran = ecran,
                filtres = _etat.value.filtres.takeIf { _etat.value.entite == entite }
                    ?: FiltresDeContenu(),
                id = id,
            ),
        )
    }

    /** Un cran en arrière : aperçu ou historique, puis fiche, puis liste. */
    public fun retour() {
        val etat = _etat.value
        when (etat.ecran) {
            EcranDeContenu.LISTE -> Unit
            EcranDeContenu.FICHE -> versLaListe()
            EcranDeContenu.APERCU -> aller(etat.copy(ecran = EcranDeContenu.FICHE, apercu = null))
            // Relue : une restauration vient peut-être de la changer.
            EcranDeContenu.HISTORIQUE -> etat.id?.let(::ouvrir)
        }
    }

    private fun versLaListe(cleDeSucces: String? = null) {
        aller(EtatDesContenus(entite = _etat.value.entite, filtres = _etat.value.filtres))
        chargerLaListe(cleDeSucces)
    }

    private fun aller(suivant: EtatDesContenus) {
        visite++
        lecture?.cancel()
        _etat.update {
            suivant.copy(
                enLecture = false,
                enEcriture = it.enEcriture,
                cleDeSucces = null,
                cleDErreur = null,
            )
        }
    }

    /** Relit l'écran ouvert, sans effacer ce qu'il montre. */
    public fun actualiser() {
        when (_etat.value.ecran) {
            EcranDeContenu.LISTE -> chargerLaListe()
            EcranDeContenu.FICHE -> chargerLaFiche()
            EcranDeContenu.HISTORIQUE -> chargerLHistorique()
            EcranDeContenu.APERCU -> Unit
        }
    }

    // -------------------------------------------------------------- lectures

    /** Une lecture à la fois : la dernière demandée l'emporte, et annule l'autre. */
    private fun lire(cleDeSucces: String? = null, geste: suspend () -> Unit) {
        lecture?.cancel()
        _etat.update {
            it.copy(enLecture = true, cleDeSucces = cleDeSucces, cleDErreur = null)
        }
        lecture = viewModelScope.launch {
            try {
                geste()
                _etat.update { it.copy(enLecture = false) }
            } catch (refus: RefusDuServeur) {
                _etat.update { it.copy(enLecture = false, cleDErreur = refus.cle) }
            }
        }
    }

    private fun chargerLaListe(cleDeSucces: String? = null) {
        val entite = _etat.value.entite ?: return
        val filtres = _etat.value.filtres
        lire(cleDeSucces) {
            coroutineScope {
                val references = async { passerelle.references(entite, pourLeFormulaire = false) }
                val reglages = async { passerelle.reglagesDePublication() }
                val lignes = passerelle.contenus(entite, filtres)
                val listes = references.await()
                val circuit = reglages.await()
                _etat.update { it.copy(lignes = lignes, references = listes, reglages = circuit) }
            }
        }
    }

    /**
     * Une fiche et tout ce qui l'entoure. UN MOTIF NON LU N'EST PAS « PRÊT À
     * PUBLIER » : si une seule de ces lectures échoue, l'écran le dit et propose
     * de recommencer.
     */
    private fun chargerLaFiche(cleDeSucces: String? = null) {
        val entite = _etat.value.entite ?: return
        val id = _etat.value.id
        lire(cleDeSucces) {
            if (id == null) {
                val listes = passerelle.references(entite, pourLeFormulaire = true)
                _etat.update { it.copy(references = listes).avecSaisie() }
            } else {
                chargerLeContenu(entite, id)
            }
        }
    }

    private suspend fun chargerLeContenu(entite: EntiteDeContenu, id: String) = coroutineScope {
        val estUnExercice = entite == EntiteDeContenu.EXERCICE
        val references = async { passerelle.references(entite, pourLeFormulaire = true) }
        val reglages = async { passerelle.reglagesDePublication() }
        val nonPubliable = async { passerelle.motifNonPubliable(entite, id) }
        val nonSupprimable = async { passerelle.motifNonSupprimable(entite, id) }
        val reponse = async { if (estUnExercice) passerelle.bonneReponse(id) else null }
        val intact = async { estUnExercice && passerelle.exerciceIntact(id) }

        val lue = EtatDesContenus(
            fiche = passerelle.contenu(entite, id) ?: throw RefusDuServeur(INTROUVABLE),
            references = references.await(),
            reglages = reglages.await(),
            motifNonPubliable = nonPubliable.await(),
            motifNonSupprimable = nonSupprimable.await(),
            bonneReponse = reponse.await(),
            typeModifiable = intact.await(),
        )
        _etat.update {
            it.copy(
                fiche = lue.fiche,
                references = lue.references,
                reglages = lue.reglages,
                motifNonPubliable = lue.motifNonPubliable,
                motifNonSupprimable = lue.motifNonSupprimable,
                bonneReponse = lue.bonneReponse,
                typeModifiable = lue.typeModifiable,
            ).avecSaisie()
        }
    }

    private fun chargerLHistorique(cleDeSucces: String? = null) {
        val entite = _etat.value.entite ?: return
        val id = _etat.value.id ?: return
        lire(cleDeSucces) {
            val revisions = passerelle.revisions(entite, id)
            // Un nom qui manque laisse l'identifiant ; il ne cache pas les versions.
            val equipe = try {
                passerelle.equipe()
            } catch (_: RefusDuServeur) {
                emptyList()
            }
            val auteurs = equipe
                .mapNotNull { membre -> membre.adresse?.let { membre.id to it } }
                .toMap()
            _etat.update { it.copy(revisions = revisions, auteurs = auteurs) }
        }
    }

    // ---------------------------------------------------------------- saisie

    private fun EtatDesContenus.cleDeSaisie(): CleDeSaisie? =
        entite?.let { CleDeSaisie(it, id, langue) }

    /** Le formulaire de la fiche lue, et par-dessus ce qui était en cours. */
    private fun EtatDesContenus.avecSaisie(): EtatDesContenus {
        val entite = entite ?: return this
        val lu = when {
            id == null -> RedactionDeContenu.nouveau(entite, references)
            fiche == null -> return copy(formulaire = null)
            else -> RedactionDeContenu.modifier(
                entite, fiche, langue, typeModifiable, bonneReponse, fuseau,
            )
        }
        return copy(formulaire = saisies[cleDeSaisie()]?.let(lu::reprendre) ?: lu)
    }

    /** Rien ne se tape pendant qu'un enregistrement part : ce serait perdu. */
    public fun saisir(formulaire: FormulaireDEquipe) {
        if (_etat.value.enEcriture) return
        val cle = _etat.value.cleDeSaisie() ?: return
        if (formulaire.estModifie) saisies[cle] = formulaire else saisies.remove(cle)
        _etat.update { it.copy(formulaire = formulaire, cleDeSucces = null) }
    }

    /** Revenir à ce qui est enregistré. */
    public fun annulerLaSaisie() {
        _etat.value.formulaire?.let { saisir(it.annuler()) }
    }

    public fun changerDeLangue(langue: LangueDEdition) {
        if (_etat.value.enEcriture) return
        _etat.update {
            it.copy(langue = langue, cleDeSucces = null, cleDErreur = null).avecSaisie()
        }
    }

    // -------------------------------------------------------------- écritures

    /** Un champ mal rempli, trouvé avant d'écrire. */
    private class SaisieRefusee(val refus: Redaction.Refusee) : Exception(refus.cle)

    /**
     * UNE ÉCRITURE À LA FOIS.
     *
     * [suite] dit quoi montrer ensuite, et n'a lieu que si la personne est encore
     * là. Partie entre-temps, elle n'est pas ramenée : la liste, ou la fiche du
     * même contenu, se relit et l'annonce. Sans cela, une fiche rouverte pendant
     * une restauration garderait l'ancien texte et l'enregistrerait par-dessus.
     */
    private fun <T> ecrire(
        cleDeSucces: String,
        refuser: (EtatDesContenus, Redaction.Refusee) -> EtatDesContenus = { etat, refus ->
            etat.copy(cleDErreur = refus.cle)
        },
        suite: (T) -> Unit,
        geste: suspend () -> T,
    ) {
        if (_etat.value.enEcriture) return
        lecture?.cancel()
        val ici = visite
        val entite = _etat.value.entite
        val id = _etat.value.id
        _etat.update {
            it.copy(enLecture = false, enEcriture = true, cleDeSucces = null, cleDErreur = null)
        }

        fun echouer(refus: Redaction.Refusee) = _etat.update {
            val libre = it.copy(enEcriture = false)
            when {
                ici == visite -> refuser(libre, refus)
                libre.entite == entite -> libre.copy(cleDErreur = refus.cle)
                else -> libre
            }
        }

        viewModelScope.launch {
            try {
                val resultat = geste()
                _etat.update { it.copy(enEcriture = false) }
                val etat = _etat.value
                if (ici == visite) {
                    suite(resultat)
                } else if (etat.ecran == EcranDeContenu.LISTE && etat.entite == entite) {
                    chargerLaListe(cleDeSucces)
                } else if (
                    etat.ecran == EcranDeContenu.FICHE && etat.entite == entite &&
                    id != null && etat.id == id
                ) {
                    chargerLaFiche(cleDeSucces)
                }
            } catch (refus: RefusDuServeur) {
                echouer(Redaction.Refusee(refus.cle, emptyList()))
            } catch (saisie: SaisieRefusee) {
                echouer(saisie.refus)
            }
        }
    }

    public fun enregistrer() {
        val etat = _etat.value
        val entite = etat.entite ?: return
        val formulaire = etat.formulaire ?: return
        val cle = etat.cleDeSaisie() ?: return
        val succes = if (etat.estUneCreation) "admin.created" else "admin.saved"
        ecrire(
            cleDeSucces = succes,
            // Le message, et le même reproche sous chaque champ en cause. La
            // saisie, elle, ne bouge pas.
            refuser = { ici, refus ->
                val reproches = refus.champs.associateWith { refus.cle }
                ici.copy(formulaire = formulaire.refuser(refus.cle, reproches))
            },
            suite = { id: String ->
                // Une création devient une fiche : son écran se relit en entier.
                val accepte = if (etat.estUneCreation) null else formulaire.accepter()
                _etat.update { it.copy(id = id, formulaire = accepte) }
                chargerLaFiche(succes)
            },
        ) {
            val id = ecrireLeContenu(entite, etat.id, formulaire, etat.langue)
            saisies.remove(cle)
            if (entite == EntiteDeContenu.EXERCICE && etat.langue.exigee) {
                suivreLeTassement(cle, formulaire)
            }
            id
        }
    }

    private suspend fun ecrireLeContenu(
        entite: EntiteDeContenu,
        id: String?,
        formulaire: FormulaireDEquipe,
        langue: LangueDEdition,
    ): String {
        // LA LIGNE EST RELUE JUSTE AVANT : c'est d'elle que viennent les autres
        // langues, pas de l'écran ouvert il y a vingt minutes.
        val actuel = if (id == null) {
            null
        } else {
            passerelle.contenu(entite, id) ?: throw RefusDuServeur(INTROUVABLE)
        }
        return when (
            val redaction = RedactionDeContenu.rediger(entite, formulaire, langue, actuel, fuseau)
        ) {
            is Redaction.Refusee -> throw SaisieRefusee(redaction)
            is Redaction.Prete -> if (id == null) {
                passerelle.creer(entite.table, redaction.valeurs)
            } else {
                passerelle.modifier(entite.table, redaction.valeurs, entite.colonneId, id)
                id
            }
        }
    }

    /** Une traduction en cours suit les propositions que le français a déplacées. */
    private fun suivreLeTassement(francais: CleDeSaisie, formulaire: FormulaireDEquipe) {
        val places = RedactionDeContenu.tassement(formulaire)
        LangueDEdition.entries.filterNot { it.exigee }.forEach { langue ->
            val cle = francais.copy(langue = langue)
            saisies[cle]?.let { saisies[cle] = it.deplacer(places) }
        }
    }

    public fun changerLeStatut(id: String, vers: StatutDeContenu) {
        val entite = _etat.value.entite ?: return
        val succes = "admin.statusChanged"
        ecrire(
            cleDeSucces = succes,
            suite = { _: Unit ->
                if (_etat.value.ecran == EcranDeContenu.LISTE) {
                    chargerLaListe(succes)
                } else {
                    chargerLaFiche(succes)
                }
            },
        ) { passerelle.changerLeStatut(entite, id, vers) }
    }

    public fun supprimer() {
        val entite = _etat.value.entite ?: return
        val id = _etat.value.id ?: return
        ecrire(
            cleDeSucces = "admin.deleted",
            suite = { _: Unit -> versLaListe("admin.deleted") },
        ) {
            passerelle.supprimer(entite, id)
            oublierLesSaisies(entite, id)
        }
    }

    public fun restaurer(numero: Int) {
        val entite = _etat.value.entite ?: return
        val id = _etat.value.id ?: return
        ecrire(
            cleDeSucces = "admin.history.restored",
            suite = { _: Unit -> chargerLHistorique("admin.history.restored") },
        ) {
            passerelle.restaurer(entite, id, numero)
            // Une saisie d'avant se reposerait sur la version restaurée.
            oublierLesSaisies(entite, id)
        }
    }

    private fun oublierLesSaisies(entite: EntiteDeContenu, id: String) {
        saisies.keys.filter { it.entite == entite && it.id == id }.forEach { saisies.remove(it) }
    }

    // ---------------------------------------------------------------- aperçu

    /**
     * L'APERÇU DE CE QUI EST TAPÉ, enregistré ou non.
     *
     * Rien ne s'écrit : ni réponse, ni page lue, ni confort. Un texte est découpé
     * par la fonction de la base qui le découpe pour l'enfant ; une leçon l'est
     * déjà, par ses sections ; un exercice n'a besoin de rien.
     */
    public fun ouvrirLApercu() {
        val etat = _etat.value
        val entite = etat.entite ?: return
        val formulaire = etat.formulaire ?: return
        if (entite == EntiteDeContenu.EXERCICE) {
            aller(etat.copy(ecran = EcranDeContenu.APERCU))
            return
        }
        aller(etat)
        lire {
            val pages = if (entite == EntiteDeContenu.LECON) {
                ApercuDeContenu.pagesDeLaLecon(formulaire, etat.langue)
            } else {
                ApercuDeContenu.pagesDuTexte(
                    passerelle.pagesDuTexte(formulaire[ChampsDeContenu.CORPS].trim()),
                    etat.langue,
                )
            }
            val ouverte = RessourceOuverte(
                entree = ApercuDeContenu.ressource(
                    entite, formulaire, etat.langue, etat.fiche?.matiere.orEmpty(),
                ),
                pages = pages,
                page = 1,
            )
            val illustration = etat.illustration(formulaire)
            _etat.update {
                it.copy(
                    ecran = EcranDeContenu.APERCU,
                    apercu = ouverte.copy(
                        illustration = illustration,
                        image = if (illustration == null) {
                            EtatDIllustration.Aucune
                        } else {
                            EtatDIllustration.Chargement
                        },
                    ),
                )
            }
            if (illustration != null) chargerLImage(illustration)
        }
    }

    /** L'image choisie, ou celle de la fiche dans une traduction. */
    private fun EtatDesContenus.illustration(
        formulaire: FormulaireDEquipe,
    ): IllustrationDeRessource? {
        val choisie = formulaire.valeurs[ChampsDeContenu.IMAGE] ?: fiche?.image
        val image = references.images.firstOrNull { it.valeur == choisie } ?: return null
        val chemin = image.path ?: return null
        return IllustrationDeRessource(chemin, image.libelle(langue.code))
    }

    /** L'image ne retient pas la lecture, et son échec la fait seulement disparaître. */
    private fun chargerLImage(annoncee: IllustrationDeRessource) {
        viewModelScope.launch {
            val image = try {
                images?.octetsDIllustration(annoncee.chemin)
                    ?.let { EtatDIllustration.Affichee(it) }
                    ?: EtatDIllustration.Echec
            } catch (_: RefusDuServeur) {
                EtatDIllustration.Echec
            }
            _etat.update { etat ->
                val ouverte = etat.apercu?.takeIf { it.illustration == annoncee }
                if (ouverte == null) etat else etat.copy(apercu = ouverte.copy(image = image))
            }
        }
    }

    public companion object {
        /** « Élément ou version introuvable. » */
        private const val INTROUVABLE = "error.OL034"

        public fun fabrique(
            passerelle: PasserelleEquipe?,
            images: PasserelleEnfant?,
            fuseau: String?,
        ): ViewModelProvider.Factory = object : ViewModelProvider.Factory {
            override fun <T : ViewModel> create(modelClass: Class<T>, extras: CreationExtras): T {
                requireNotNull(passerelle) { "L'administration demande sa passerelle." }
                @Suppress("UNCHECKED_CAST")
                return ContenuViewModel(passerelle, images, fuseau) as T
            }
        }
    }
}
