package fr.overlearn.core.admin

import fr.overlearn.core.admin.RoleDEquipe.ADMIN
import fr.overlearn.core.admin.RoleDEquipe.ASSISTANCE
import fr.overlearn.core.admin.RoleDEquipe.EDITEUR

private val REDACTION: Set<RoleDEquipe> = setOf(ADMIN, EDITEUR)
private val ADMIN_SEUL: Set<RoleDEquipe> = setOf(ADMIN)

/**
 * LE MENU DE L'ADMINISTRATION — port de `GROUPS`, `components/admin-shell.tsx`.
 * Le jumeau iOS est `AdminMenu.swift`.
 *
 * Six groupes, vingt-deux entrées, dans l'ordre du site, avec le même filtre de
 * rôle. `AdminTest` compte et compare : une entrée oubliée se voit.
 */
public enum class EntreeDAdministration(
    public val cle: String,
    public val roles: Set<RoleDEquipe>,
) {
    ACCUEIL("admin.nav.home", REDACTION),
    EXERCICES("admin.nav.exercises", REDACTION),
    TEXTES("admin.nav.texts", REDACTION),
    LECONS("admin.nav.lessons", REDACTION),
    MEDIAS("admin.nav.media", REDACTION),
    IMPORT("admin.nav.import", REDACTION),
    SITE("admin.nav.site", REDACTION),
    QUESTIONS("admin.nav.faq", REDACTION),
    MATIERES("admin.nav.subjects", REDACTION),
    NIVEAUX("admin.nav.levels", REDACTION),
    THEMES("admin.nav.themes", REDACTION),
    LIBELLES("admin.nav.strings", REDACTION),
    BADGES("admin.nav.badges", REDACTION),
    AVATAR("admin.nav.avatar", REDACTION),
    FAMILLES("admin.nav.families", setOf(ADMIN, ASSISTANCE)),
    JOURNAL("admin.nav.journal", ADMIN_SEUL),
    SIMULATION("admin.nav.simulation", ADMIN_SEUL),
    REGLAGES("admin.nav.settings", ADMIN_SEUL),
    FORMULES("admin.nav.plans", ADMIN_SEUL),
    TEXTES_LEGAUX("admin.nav.legal", ADMIN_SEUL),
    EQUIPE("admin.nav.team", ADMIN_SEUL),
    SECURITE("admin.nav.security", RoleDEquipe.entries.toSet()),
    ;

    public val estDisponible: Boolean get() = this in DISPONIBLES

    public fun estVisiblePour(role: RoleDEquipe): Boolean = role in roles

    /** Le contenu que cette entrée liste et modifie (lot A2). */
    public val contenu: EntiteDeContenu?
        get() = when (this) {
            EXERCICES -> EntiteDeContenu.EXERCICE
            TEXTES -> EntiteDeContenu.TEXTE
            LECONS -> EntiteDeContenu.LECON
            else -> null
        }

    /** La liste de référence que cette entrée montre et modifie (lot A3). */
    public val referentiel: Referentiel?
        get() = Referentiel.entries.firstOrNull { it.entree == this }

    /** Les huit entrées du lot A3 : ces listes, les textes d'interface et le site. */
    public val estUneReference: Boolean
        get() = referentiel != null || this == LIBELLES || this == SITE

    /** Une entrée qui montre son écran depuis le début à chaque ouverture (lots A3, A4). */
    public val repartDuDebut: Boolean
        get() = estUneReference || this == MEDIAS || this == IMPORT

    public companion object {
        /**
         * LA SEULE LISTE À TOUCHER QUAND UN LOT LIVRE UN ÉCRAN.
         *
         * Une entrée absente d'ici s'affiche avec « Pas encore dans
         * l'application » et ne se touche pas. L'y ajouter, avec son écran dans
         * `AdministrationEcran`, suffit : le menu et les raccourcis du tableau
         * de bord suivent tous les deux.
         */
        public val DISPONIBLES: Set<EntreeDAdministration> by lazy {
            setOf(
                ACCUEIL, EXERCICES, TEXTES, LECONS, MEDIAS, IMPORT, SITE, QUESTIONS,
                MATIERES, NIVEAUX, THEMES, LIBELLES, BADGES, AVATAR, SECURITE,
            )
        }

        /**
         * L'ÉCRAN D'ARRIVÉE : la première entrée visible ET construite.
         *
         * Le tableau de bord est réservé à l'administrateur et à l'éditeur. Un
         * compte d'assistance ou de tutorat arrive donc, dans ce lot, sur la
         * sécurité. La règle le mènera aux familles le jour où cette entrée sera
         * disponible, sans toucher à ce code.
         */
        public fun arrivee(role: RoleDEquipe): EntreeDAdministration =
            GroupeDuMenu.pour(role).flatMap { it.entrees }.firstOrNull { it.estDisponible }
                ?: SECURITE
    }
}

public data class GroupeDuMenu(val cle: String, val entrees: List<EntreeDAdministration>) {
    public companion object {
        public val TOUS: List<GroupeDuMenu> = listOf(
            GroupeDuMenu("admin.nav.group.overview", listOf(EntreeDAdministration.ACCUEIL)),
            GroupeDuMenu(
                "admin.nav.group.content",
                listOf(
                    EntreeDAdministration.EXERCICES,
                    EntreeDAdministration.TEXTES,
                    EntreeDAdministration.LECONS,
                    EntreeDAdministration.MEDIAS,
                    EntreeDAdministration.IMPORT,
                ),
            ),
            GroupeDuMenu(
                "admin.nav.group.site",
                listOf(EntreeDAdministration.SITE, EntreeDAdministration.QUESTIONS),
            ),
            GroupeDuMenu(
                "admin.nav.group.reference",
                listOf(
                    EntreeDAdministration.MATIERES,
                    EntreeDAdministration.NIVEAUX,
                    EntreeDAdministration.THEMES,
                    EntreeDAdministration.LIBELLES,
                    EntreeDAdministration.BADGES,
                    EntreeDAdministration.AVATAR,
                ),
            ),
            GroupeDuMenu(
                "admin.nav.group.watch",
                listOf(
                    EntreeDAdministration.FAMILLES,
                    EntreeDAdministration.JOURNAL,
                    EntreeDAdministration.SIMULATION,
                ),
            ),
            GroupeDuMenu(
                "admin.nav.group.system",
                listOf(
                    EntreeDAdministration.REGLAGES,
                    EntreeDAdministration.FORMULES,
                    EntreeDAdministration.TEXTES_LEGAUX,
                    EntreeDAdministration.EQUIPE,
                    EntreeDAdministration.SECURITE,
                ),
            ),
        )

        /** Le menu de ce rôle. Un groupe vide disparaît avec son intitulé. */
        public fun pour(role: RoleDEquipe): List<GroupeDuMenu> = TOUS
            .map { groupe -> groupe.copy(entrees = groupe.entrees.filter { it.estVisiblePour(role) }) }
            .filter { it.entrees.isNotEmpty() }
    }
}
