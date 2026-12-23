package fr.overlearn.app.ui.parent

/**
 * LES NOMS PAR LESQUELS LES TESTS TROUVENT LES ÉLÉMENTS.
 *
 * Jamais par leur texte : une phrase vient de `ui_strings`, et Aïda a le droit
 * de la changer depuis l'administration sans prévenir personne. Un test qui
 * cherche « Se connecter » casse ce jour-là, et le défaut sera cherché dans le
 * code pendant une heure.
 *
 * Ces étiquettes sont exposées à UiAutomator en DEBUG seulement
 * (`testTagsAsResourceId` dans `MainActivity`), ce qui permet au script de
 * recette de taper dans l'application comme un parent, sans coordonnées.
 */
public object EtiquettesParent {
    // Consentement
    public const val CONSENTEMENT: String = "parent.consentement"
    public const val CONSENTEMENT_CGU: String = "parent.consentement.cgu"
    public const val CONSENTEMENT_CONFIDENTIALITE: String = "parent.consentement.confidentialite"
    public const val CONSENTEMENT_ENVOYER: String = "parent.consentement.envoyer"

    // Code parental
    public const val CODE_CHOISIR: String = "parent.code.choisir"
    public const val CODE_NOUVEAU: String = "parent.code.nouveau"
    public const val CODE_CONFIRMATION: String = "parent.code.confirmation"
    public const val CODE_ACTUEL: String = "parent.code.actuel"
    public const val CODE_ENVOYER: String = "parent.code.envoyer"

    // Verrou
    public const val VERROU: String = "parent.verrou"
    public const val VERROU_CHAMP: String = "parent.verrou.champ"
    public const val VERROU_ENVOYER: String = "parent.verrou.envoyer"
    public const val VERROU_OUBLIE: String = "parent.verrou.oublie"
    public const val VERROU_RECONNEXION: String = "parent.verrou.reconnexion"

    // Enfants
    public const val ENFANT_FORMULAIRE: String = "parent.enfant.formulaire"
    public const val ENFANT_PRENOM: String = "parent.enfant.prenom"
    public const val ENFANT_ENVOYER: String = "parent.enfant.envoyer"
    public const val ENFANTS_AJOUTER: String = "parent.enfants.ajouter"
    public const val QUI_JOUE: String = "parent.quiJoue"

    /**
     * LES DEUX VIDES DU CÔTÉ PARENT (lot A11), et ils sont DEUX.
     *
     * Le même titre, deux phrases : l'espace parent demande d'ajouter un
     * profil parce que son bouton est juste dessous ; « Qui joue ? » constate,
     * parce qu'on n'y ajoute rien. Une étiquette par vide, pour que la recette
     * ne confonde pas deux écrans qui se ressemblent.
     */
    public const val ESPACE_SANS_ENFANT: String = "parent.espace.sansEnfant"
    public const val QUI_JOUE_SANS_ENFANT: String = "parent.quiJoue.sansEnfant"
    public const val ESPACE_PARENT: String = "parent.espace"
    public const val ESPACE_OUVRIR: String = "parent.espace.ouvrir"
    public fun niveau(code: String): String = "parent.niveau.$code"
    public fun enfant(id: String): String = "parent.enfant.$id"

    /**
     * LA CARTE D'UN ENFANT DANS L'ESPACE PARENT.
     *
     * Elle n'est pas touchable — les deux liens le sont — donc elle n'avait
     * besoin d'aucun nom jusqu'ici. Le lot M lui en donne un pour que la
     * recette sache sur QUEL RECTANGLE recadrer une capture avant d'y compter
     * les couleurs : sans bornes lues à l'écran, un script compterait les
     * couleurs d'un rectangle calculé à partir de marges écrites en dur, qui
     * mentirait au premier changement de charte.
     *
     * Le nom diffère de [enfant], qui désigne la carte TOUCHABLE de
     * « Qui joue ? » : deux écrans, deux rectangles, et la recette doit pouvoir
     * dire lequel elle a mesuré.
     */
    public fun carteDeLEnfant(id: String): String = "parent.carte.$id"

    /**
     * L'AVATAR D'UN ENFANT SUR UNE CARTE — l'étiquette qui rend le dessin
     * EXIGIBLE par un test.
     *
     * Un `Canvas` n'a aucun texte à chercher et il est muet pour TalkBack : un
     * test d'interface ne pouvait donc rien exiger de lui, et c'est exactement
     * ainsi qu'une capture montrant une roue de chargement sur fond vide a été
     * livrée et revue sur ce dépôt. Les tests instrumentés capturent ce
     * rectangle et comptent ses couleurs distinctes.
     *
     * Elle est posée sur une enveloppe `hideFromAccessibility` : un nœud sans
     * texte ni rôle n'est annoncé par rien, et le sous-arbre est sauté.
     */
    public fun avatarDeLEnfant(id: String): String = "parent.avatar.$id"
    public fun modifierLEnfant(id: String): String = "parent.enfant.modifier.$id"
    public fun supprimerLEnfant(id: String): String = "parent.enfant.supprimer.$id"

    // Réglages et abonnement
    public const val REGLAGES: String = "parent.reglages"
    public const val REGLAGES_OUVRIR: String = "parent.reglages.ouvrir"
    public const val REGLAGES_NOM: String = "parent.reglages.nom"
    public const val REGLAGES_ENREGISTRER: String = "parent.reglages.enregistrer"
    public const val REGLAGES_ADRESSE: String = "parent.reglages.adresse"
    public const val REGLAGES_CODE: String = "parent.reglages.code"
    public const val THEME_TITRE: String = "parent.theme.titre"
    public const val DECONNEXION: String = "parent.deconnexion"

    // Les licences des polices embarquées (OFL), affichées dans l'application.
    public const val LICENCES_OUVRIR: String = "parent.licences.ouvrir"
    public const val LICENCES: String = "parent.licences"

    /** Un texte de licence, par le nom de sa famille, normalisé pour UiAutomator. */
    public fun licence(famille: String): String =
        "parent.licence." + famille.lowercase().replace(" ", "")
    public fun theme(mode: fr.overlearn.app.donnees.ModeDeTheme): String =
        "parent.theme.${mode.cle}"
    public const val ABONNEMENT: String = "parent.abonnement"
    public const val ABONNEMENT_STATUT: String = "parent.abonnement.statut"

    // Suppression du compte
    public const val SUPPRESSION_OUVRIR: String = "parent.suppression.ouvrir"
    public const val SUPPRESSION: String = "parent.suppression"
    public const val SUPPRESSION_COMPRIS: String = "parent.suppression.compris"
    public const val SUPPRESSION_MOT: String = "parent.suppression.mot"
    public const val SUPPRESSION_CODE: String = "parent.suppression.code"
    public const val SUPPRESSION_ANNULER: String = "parent.suppression.annuler"
    public const val SUPPRESSION_ENVOYER: String = "parent.suppression.envoyer"
    public const val SUPPRESSION_CONFIRMER: String = "parent.suppression.confirmer"

    // Messages
    public const val ERREUR: String = "parent.erreur"
    public const val SUCCES: String = "parent.succes"
    public const val EQUIPE_SANS_FACTEUR: String = "parent.equipe"
    public const val CHARGEMENT: String = "parent.chargement"
}
