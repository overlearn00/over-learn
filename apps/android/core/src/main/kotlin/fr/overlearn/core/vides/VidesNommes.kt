package fr.overlearn.core.vides

/**
 * LES VIDES QUI SE NOMMENT — l'inventaire, en Kotlin, et non en commentaires.
 *
 * Un écran sans contenu n'est jamais une page blanche : il dit POURQUOI il est
 * vide et CE QUI VA SE PASSER. Ce fichier tient la liste de ces phrases, pour
 * trois raisons qu'un commentaire ne tiendrait pas :
 *
 * 1. **Trois états, pas deux.** Un vide n'est ni un chargement ni un échec, et
 *    les trois doivent se distinguer à l'écran. `etatDuContenu` est la seule
 *    fonction qui tranche, et elle ne peut PAS annoncer un vide avant que la
 *    réponse soit arrivée — c'est une propriété, prouvée en JVM, pas une
 *    intention écrite au-dessus d'un `if`.
 * 2. **Un vide, une phrase.** Trois vides différents — rien n'est publié, rien
 *    n'est encore commencé, il n'y a rien à faire ici — ne se disent pas
 *    pareil. Déclarer les phrases ensemble rend leur DOUBLON visible : une
 *    épreuve refuse deux zones qui partageraient le même texte.
 * 3. **Aucune phrase n'est une erreur.** Les clés d'erreur du produit sont
 *    préfixées `error.` ; une épreuve refuse qu'un vide en emprunte une, et la
 *    barrière `scripts/check-android-vides.mjs` refuse qu'un vide passe par
 *    `Encart`, l'encart de retour qui porte la couleur d'échec.
 *
 * AUCUNE DÉCISION MÉTIER ICI. « Vide » n'est jamais deviné : c'est la base qui
 * rend une liste sans ligne, et `lu` dit seulement si la réponse est arrivée.
 * Rien ne se calcule, rien ne se borne, rien ne s'invente.
 *
 * AUCUNE PHRASE NEUVE NON PLUS. Les neuf clés ci-dessous existent toutes dans
 * `ui_strings`, donc dans le repli français, et ce sont celles que le web et
 * iOS emploient déjà aux mêmes endroits. Deux clés pour la même phrase finissent
 * par diverger : le jour où Aïda change « Aucun badge publié pour l'instant »,
 * elle le change pour les trois clients.
 */

/** Les trois états d'une zone qui peut n'avoir rien à montrer. */
public enum class EtatDuContenu {
    /** La réponse n'est pas arrivée. Un voyant, et rien d'autre. */
    CHARGEMENT,

    /** La réponse est arrivée, et elle est vide. La phrase qui le nomme. */
    VIDE,

    /** Il y a quelque chose à montrer. */
    GARNI,
}

/**
 * L'ÉTAT D'UNE ZONE, ET L'ORDRE DES DEUX QUESTIONS COMPTE.
 *
 * `lu` d'abord : tant que la lecture n'a pas répondu, une liste vide est
 * l'absence de réponse, pas l'absence de contenu. L'inverse — regarder la
 * liste d'abord — est le défaut que ce lot corrige : la galerie de badges
 * annonçait « Aucun badge pour l'instant. Le premier arrive vite. » pendant le
 * chargement, à un enfant qui en avait peut-être cinq.
 *
 * @param lu la lecture a répondu (même par une liste sans ligne)
 * @param garni il y a au moins une chose à montrer
 */
public fun etatDuContenu(lu: Boolean, garni: Boolean): EtatDuContenu = when {
    !lu -> EtatDuContenu.CHARGEMENT
    !garni -> EtatDuContenu.VIDE
    else -> EtatDuContenu.GARNI
}

/**
 * POURQUOI C'EST VIDE — et les trois raisons ne se disent pas de la même façon.
 *
 * Elles ne changent rien à l'écran : elles sont là pour qu'un lot suivant qui
 * ajoute un vide se demande DUQUEL il s'agit avant de recopier la phrase du
 * voisin.
 */
public enum class FamilleDeVide {
    /** Aïda n'a encore rien publié pour ce niveau. L'enfant n'y est pour rien. */
    RIEN_DE_PUBLIE,

    /** Il y a du contenu, l'enfant ne l'a pas encore touché. Ça viendra. */
    PAS_ENCORE_COMMENCE,

    /** Le compte n'a pas encore ce qu'il faut pour que l'écran ait un sens. */
    RIEN_A_METTRE_ENCORE,
}

/**
 * UN VIDE NOMMÉ : sa phrase, son titre quand il en a un, et sa famille.
 *
 * LE TITRE N'EST PAS TOUJOURS LÀ, et c'est le choix du web et d'iOS repris
 * tel quel : une zone À L'INTÉRIEUR d'un écran garni (le rail des badges, la
 * bande « Reprendre ») n'a qu'une phrase, parce que l'écran a déjà son titre.
 * Un ÉCRAN entier qui n'a rien à montrer en a deux : un titre qui nomme la
 * situation, une phrase qui dit quoi faire.
 *
 * `fichier` est le chemin de la composition qui porte ce vide, et il est là
 * pour la barrière : `scripts/check-android-vides.mjs` vérifie que CE fichier
 * mentionne bien `VideNomme.<NOM>`. Déplacer ou supprimer un vide sans mettre
 * l'inventaire à jour fait donc échouer la CI — c'est ce qui empêche
 * l'inventaire de devenir une liste de souhaits.
 */
public enum class VideNomme(
    public val cleDuTitre: String?,
    public val cleDuTexte: String,
    public val famille: FamilleDeVide,
    public val fichier: String,
) {
    // ------------------------------------------------- côté enfant

    /**
     * LE RAIL DES BADGES DE L'ACCUEIL, quand la base ne publie AUCUN badge.
     * Posé par ce lot (A11) : le rail s'effaçait, et avec lui le chemin vers la
     * galerie. Mêmes mots qu'iOS (`ChildHomeView.badgeRail`).
     */
    BADGES_RAIL(
        cleDuTitre = null,
        cleDuTexte = "badges.rail.none",
        famille = FamilleDeVide.RIEN_DE_PUBLIE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/AccueilEnfantEcran.kt",
    ),

    /**
     * LA GALERIE DES BADGES. La phrase est plus longue que celle du rail parce
     * que l'écran entier est vide : elle dit aussi que ça vient.
     */
    BADGES_GALERIE(
        cleDuTitre = null,
        cleDuTexte = "badges.empty",
        famille = FamilleDeVide.RIEN_DE_PUBLIE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/BadgesEcran.kt",
    ),

    /** L'ONGLET « COURS » avant qu'Aïda ait publié pour ce niveau. */
    COURS_BIBLIOTHEQUE(
        cleDuTitre = null,
        cleDuTexte = "courses.empty",
        famille = FamilleDeVide.RIEN_DE_PUBLIE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/CoursEcran.kt",
    ),

    /** UNE MATIÈRE SANS EXERCICE MONTRABLE au niveau de l'enfant. */
    MATIERE_SANS_EXERCICE(
        cleDuTitre = null,
        cleDuTexte = "practice.empty",
        famille = FamilleDeVide.RIEN_DE_PUBLIE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/ChoixEtMurEcrans.kt",
    ),

    /** LA BANDE « REPRENDRE » : il y a des cours, l'enfant n'en a ouvert aucun. */
    ACCUEIL_REPRENDRE(
        cleDuTitre = null,
        cleDuTexte = "child.home.resume.empty",
        famille = FamilleDeVide.PAS_ENCORE_COMMENCE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/AccueilEnfantEcran.kt",
    ),

    /** LA SÉRIE DU JOUR DÉJÀ FAITE : un vide « pour aujourd'hui », pas un manque. */
    ACCUEIL_DU_JOUR(
        cleDuTitre = null,
        cleDuTexte = "child.home.daily.empty",
        famille = FamilleDeVide.PAS_ENCORE_COMMENCE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/AccueilEnfantEcran.kt",
    ),

    /** « MES PROGRÈS » avant la première question répondue. */
    PROGRES(
        cleDuTitre = null,
        cleDuTexte = "progress.empty",
        famille = FamilleDeVide.PAS_ENCORE_COMMENCE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/enfant/ProgresEcran.kt",
    ),

    // ------------------------------------------------- côté parent

    /**
     * L'ESPACE PARENT SANS PROFIL. Titre et phrase, comme le web
     * (`/espace-parent`, `EmptyState`) : la phrase dit quoi faire, et le bouton
     * corail « Ajouter un profil enfant » est juste en dessous.
     */
    ESPACE_PARENT_SANS_ENFANT(
        cleDuTitre = "parent.overview.noChildren.title",
        cleDuTexte = "parent.overview.noChildren",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/parent/EnfantsEcrans.kt",
    ),

    /**
     * « QUI JOUE ? » SANS PROFIL. Même titre, AUTRE phrase — c'est le couple
     * d'iOS (`ChildrenViews`) : ici l'adulte n'ajoute pas depuis cet écran, donc
     * la phrase constate au lieu de demander.
     */
    QUI_JOUE_SANS_ENFANT(
        cleDuTitre = "parent.overview.noChildren.title",
        cleDuTexte = "children.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/parent/EnfantsEcrans.kt",
    ),

    /** LA PROGRESSION D'UN ENFANT, vue par le parent, avant le premier exercice. */
    PROGRES_DU_PARENT(
        cleDuTitre = "progress.parent.empty.title",
        cleDuTexte = "progress.parent.empty",
        famille = FamilleDeVide.PAS_ENCORE_COMMENCE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/parent/ProgresDeLEnfantEcran.kt",
    ),

    /** LES MESSAGES AU PARENT : aucun n'est encore parti. */
    MESSAGES_DU_PARENT(
        cleDuTitre = "notifications.empty.title",
        cleDuTexte = "notifications.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/parent/MessagesEcran.kt",
    ),

    // ------------------------------------------------- côté équipe

    /** LE JOURNAL DU TABLEAU DE BORD, avant la première action de l'équipe. */
    ADMIN_ACTIVITE(
        cleDuTitre = null,
        cleDuTexte = "admin.home.activity.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/TableauDeBordEcran.kt",
    ),

    /** LA LISTE DES EXERCICES, quand aucun ne répond au filtre. */
    ADMIN_EXERCICES(
        cleDuTitre = null,
        cleDuTexte = "admin.exercises.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/ListeDeContenuEcran.kt",
    ),

    /** LA LISTE DES TEXTES, quand aucun ne répond au filtre. */
    ADMIN_TEXTES(
        cleDuTitre = null,
        cleDuTexte = "admin.texts.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/ListeDeContenuEcran.kt",
    ),

    /** LA LISTE DES LEÇONS, quand aucune ne répond au filtre. */
    ADMIN_LECONS(
        cleDuTitre = null,
        cleDuTexte = "admin.lessons.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/ListeDeContenuEcran.kt",
    ),

    /** L'HISTORIQUE d'un contenu que personne n'a modifié. */
    ADMIN_HISTORIQUE(
        cleDuTitre = null,
        cleDuTexte = "admin.history.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/HistoriqueDeContenuEcran.kt",
    ),

    /** LES THÈMES, avant le premier. */
    ADMIN_THEMES(
        cleDuTitre = null,
        cleDuTexte = "admin.themes.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/ReferentielsEcran.kt",
    ),

    /** LES PIÈCES D'AVATAR, avant la première. */
    ADMIN_AVATAR(
        cleDuTitre = null,
        cleDuTexte = "admin.avatar.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/ReferentielsEcran.kt",
    ),

    /** LES QUESTIONS FRÉQUENTES : sans elles, le site n'en montre pas la section. */
    ADMIN_QUESTIONS(
        cleDuTitre = null,
        cleDuTexte = "admin.faq.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/ReferentielsEcran.kt",
    ),

    /** LES IMAGES : la médiathèque avant le premier envoi. */
    ADMIN_IMAGES(
        cleDuTitre = null,
        cleDuTexte = "admin.media.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/MediasEcran.kt",
    ),

    /** LES TEXTES D'INTERFACE, quand aucun ne répond à la recherche. */
    ADMIN_LIBELLES(
        cleDuTitre = null,
        cleDuTexte = "admin.strings.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/LibellesEcran.kt",
    ),

    /** LES TRADUCTIONS MANQUANTES, quand il n'en manque pas. */
    ADMIN_TRADUCTIONS(
        cleDuTitre = null,
        cleDuTexte = "admin.strings.missing.none",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/LibellesEcran.kt",
    ),

    /** L'HISTORIQUE d'un texte que personne n'a modifié. */
    ADMIN_VERSIONS(
        cleDuTitre = null,
        cleDuTexte = "admin.strings.history.none",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/LibellesEcran.kt",
    ),

    /** LE JOURNAL ENTIER, avant la première action. */
    ADMIN_JOURNAL(
        cleDuTitre = null,
        cleDuTexte = "admin.journal.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/JournalEcran.kt",
    ),

    /** UNE FAMILLE SANS PROFIL ENFANT, vue par l'assistance. */
    ADMIN_ENFANTS(
        cleDuTitre = null,
        cleDuTexte = "admin.families.children.none",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/FamillesEcran.kt",
    ),

    /** LES FORMULES D'ABONNEMENT, avant la première. */
    ADMIN_FORMULES(
        cleDuTitre = null,
        cleDuTexte = "admin.plans.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/FormulesEcran.kt",
    ),

    /** LES TEXTES LÉGAUX, avant la première version. */
    ADMIN_TEXTES_LEGAUX(
        cleDuTitre = null,
        cleDuTexte = "admin.legal.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/TextesLegauxEcran.kt",
    ),

    /** L'ÉQUIPE, quand la liste ne rend personne. */
    ADMIN_EQUIPE(
        cleDuTitre = null,
        cleDuTexte = "admin.team.empty",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/MembresEcran.kt",
    ),

    /** LES FAMILLES DE TEST, avant la première. */
    ADMIN_FAMILLES_DE_TEST(
        cleDuTitre = null,
        cleDuTexte = "admin.simulation.none",
        famille = FamilleDeVide.RIEN_A_METTRE_ENCORE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/SimulationEcran.kt",
    ),

    /** LES BADGES D'UN ENFANT DE TEST qui n'en a gagné aucun. */
    ADMIN_BADGES_DE_L_ENFANT(
        cleDuTitre = null,
        cleDuTexte = "admin.simulation.child.noBadge",
        famille = FamilleDeVide.PAS_ENCORE_COMMENCE,
        fichier = "apps/android/app/src/main/kotlin/fr/overlearn/app/ui/admin/VueDeLEnfantEcran.kt",
    ),
    ;

    public companion object {
        /** Le préfixe des clés d'erreur du produit : un vide n'en emprunte aucune. */
        public const val PREFIXE_DERREUR: String = "error."
    }
}
