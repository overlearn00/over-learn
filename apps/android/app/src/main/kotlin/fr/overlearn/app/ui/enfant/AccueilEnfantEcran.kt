package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.rememberScrollState
import androidx.compose.material3.Card
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.core.enfant.ExerciceDuJour
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.enfant.Matiere
import fr.overlearn.core.vides.EtatDuContenu
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.core.vides.etatDuContenu
import fr.overlearn.designtokens.OverLearnComponent
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * L'ACCUEIL DE L'ÉLÈVE.
 *
 * L'EXERCICE DU JOUR EST EN PREMIER, et c'est une correction que le web a déjà
 * faite : sur un téléphone, l'avatar, la série et les badges occupaient le
 * premier écran, et « Exercice du jour » arrivait après — l'élève devait faire
 * défiler pour trouver la seule chose qu'il vient faire.
 *
 * UNE SEULE SALUTATION, celle qui porte le prénom. « Bonjour » puis « Salut
 * Lina » disaient deux fois la même chose, à deux tailles.
 *
 * UN SEUL ACCENT : le corail n'habille que le bouton qui commence. L'aide et la
 * sortie sont au contour — sur l'écran d'un enfant, rien ne doit attirer l'œil
 * vers la sortie, et l'aide doit être trouvable sans être criarde.
 */
@Composable
public fun AccueilEnfantEcran(
    prenom: String,
    niveau: String,
    etat: EtatModeEnfant,
    onEntrainement: (codeDeMatiere: String?) -> Unit,
    /**
     * COMMENCER LA SÉRIE DU JOUR, sans repasser par le choix de matière.
     *
     * La carte du jour dit déjà quelle matière, combien de questions et combien
     * de minutes : rouvrir un écran pour faire rechoisir ce qui est écrit
     * au-dessus serait un geste de plus pour rien. Les pastilles « Mes
     * matières », elles, mènent bien au choix : là, rien n'est encore décidé.
     */
    onCommencerLaSerie: (codeDeMatiere: String?) -> Unit,
    /** Ouvrir l'onglet « Cours » : la bibliothèque de textes et de leçons. */
    onCours: () -> Unit,
    /**
     * REPRENDRE UNE LECTURE COMMENCÉE, par son identifiant.
     *
     * L'accueil ne connaît pas le lecteur : il rend l'identifiant, et c'est le
     * mode enfant qui ouvre la bonne surface à la page que la base a gardée.
     */
    onReprendre: (String) -> Unit,
    /**
     * LA BANDE D'AVATAR, DÉJÀ LUE (A5).
     *
     * Elle vient d'un AUTRE modèle que le reste de l'accueil, et c'est voulu :
     * l'avatar, sa bulle, la série et les badges sont la colonne de côté —
     * chacun peut manquer sans que l'accueil manque, alors que sans l'exercice
     * du jour il n'y a plus d'accueil. L'écran, lui, ne lit rien : il reçoit.
     */
    recompenses: EtatDesRecompenses,
    /** « Mes progrès », « Mes badges », « Mon avatar » (A5). */
    onProgres: () -> Unit,
    onBadges: () -> Unit,
    onAvatar: () -> Unit,
    /**
     * « CONFORT DE LECTURE » (lot A10) : l'écran où l'enfant choisit les
     * couleurs de son écran et règle sa lecture AVANT d'ouvrir un texte.
     */
    onConfort: () -> Unit,
    onAide: () -> Unit,
    onSortir: () -> Unit,
    /**
     * Changer d'enfant : la porte du code d'abord, « Qui joue ? » ensuite,
     * comme sur le site. Cet écran ne fait que demander ; c'est l'appelant qui
     * tient la porte.
     */
    onChangerDEnfant: (() -> Unit)? = null,
) {
    CadreDEcran(
        titre = texte("child.home.greeting", mapOf("name" to prenom)),
        etiquette = EtiquettesEnfant.ACCUEIL,
        action = {
            // L'AIDE RESTE SUR L'ÉCRAN, hors de tout menu : une aide qu'il faut
            // d'abord trouver ne sert à personne. C'est le seul chemin dont on
            // peut avoir besoin dans l'urgence.
            LienSecondaire(
                libelle = texte("help.menu"),
                onClick = onAide,
                etiquetteDeTest = EtiquettesEnfant.AIDE_OUVRIR,
            )
            LienSecondaire(
                libelle = texte("child.home.exit"),
                onClick = onSortir,
                etiquetteDeTest = EtiquettesEnfant.SORTIR,
            )
        },
    ) {
        Text(
            text = texte("child.home.level", mapOf("level" to niveau)),
            style = MaterialTheme.typography.bodyLarge,
            modifier = Modifier.testTag(EtiquettesEnfant.SALUTATION),
        )

        etat.cleDErreur?.let {
            Encart(texte(it), etiquetteDeTest = EtiquettesEnfant.ERREUR)
        }

        CarteDuJour(
            duJour = etat.exerciceDuJour,
            nomDeMatiere = etat::nomDeMatiere,
            onCommencer = onCommencerLaSerie,
        )

        if (etat.matieres.isNotEmpty()) {
            Text(
                text = texte("child.home.subjects"),
                style = MaterialTheme.typography.titleMedium,
            )
            PastillesDeMatieres(
                matieres = etat.matieres,
                langue = etat.langue,
                onMatiere = onEntrainement,
            )
        }

        /*
          LA BANDE D'AVATAR VIENT APRÈS CE QU'UN ENFANT VIENT FAIRE.

          Même ordre qu'iOS (`ChildHomeView` : carte du jour, matières, puis
          l'avatar) : la série du jour et les matières sont le but de la
          visite, l'avatar est la récompense qu'on regarde ensuite. Mise en
          tête, elle repoussait le choix des matières sous le bas de l'écran —
          relevé en recette A5 le 2026-12-09, où le script ne les voyait plus.
        */
        BandeDAvatar(
            recompenses = recompenses,
            onAvatar = onAvatar,
            onBadges = onBadges,
        )

        /*
          « REPRENDRE » — les lectures commencées et non finies.

          Elle vient de `resume_reading` : ni la liste, ni son ordre, ni son
          nombre ne sont décidés ici. Elle était dans l'onglet « Cours », juste
          au-dessus de la bibliothèque qui contient les mêmes ressources ;
          l'enfant y voyait deux fois la même carte. Le web et iOS la posent
          sur l'accueil, et la clé de son titre le disait : `child.home.resume`.

          VIDE, ELLE LE DIT au lieu de disparaître : une section qui s'efface
          laisse croire qu'on a rêvé la lecture d'hier. C'est le choix d'iOS, et
          du web avant lui.
        */
        Text(
            text = texte("child.home.resume"),
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.testTag(EtiquettesEnfant.ACCUEIL_REPRENDRE),
        )
        if (etat.aReprendre.isEmpty()) {
            // UN VIDE « PAS ENCORE », et non « rien de publié » : les cours
            // existent, l'enfant n'en a simplement ouvert aucun. La phrase le
            // dit en tutoyant, et elle invite.
            EtatVide(
                vide = VideNomme.ACCUEIL_REPRENDRE,
                etiquetteDeTest = EtiquettesEnfant.ACCUEIL_REPRENDRE_VIDE,
            )
        } else {
            etat.aReprendre.forEach { entree ->
                CarteDeRessource(
                    entree = entree,
                    nomDeMatiere = etat::nomDeMatiere,
                    onOuvrir = { onReprendre(it.id) },
                )
            }
        }

        /*
          L'ENTRÉE DES COURS EST UNE CARTE, PAS UN BOUTON CORAIL.

          La charte ne tolère qu'un accent par écran, et sur l'accueil il
          habille déjà « Commencer » : c'est l'exercice du jour qui fait
          avancer. Lire un cours est une autre proposition, offerte et non
          poussée — une seconde carte corail aurait mis les deux à égalité et
          l'œil n'aurait plus su où aller.
        */
        Card(
            onClick = onCours,
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = OverLearnSize.touchTarget)
                .testTag(EtiquettesEnfant.COURS_OUVRIR),
        ) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
                verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
            ) {
                Text(
                    text = texte("courses.title"),
                    style = MaterialTheme.typography.titleMedium,
                )
                Text(
                    text = texte("courses.intro"),
                    style = MaterialTheme.typography.bodyMedium,
                )
            }
        }

        /*
          « CONFORT DE LECTURE » — JUSTE APRÈS LES COURS, et c'est sa place.

          Le réglage sert à LIRE : le poser à côté de la porte des cours, c'est
          le proposer au moment où l'enfant va s'en servir. Il était jusqu'ici
          DANS un texte ouvert, donc après coup — un enfant devait ouvrir une
          leçon, se débattre avec, puis régler. Pour un enfant dys, c'est
          l'ordre inverse de celui qu'il faudrait.

          UNE CARTE, PAS DE CORAIL : l'accent de l'accueil habille déjà
          « Commencer », et régler sa lecture n'est pas ce qui fait avancer.
        */
        Card(
            onClick = onConfort,
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = OverLearnSize.touchTarget)
                .testTag(EtiquettesEnfant.CONFORT_OUVRIR),
        ) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
                verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
            ) {
                Text(
                    text = texte("child.settings.menu"),
                    style = MaterialTheme.typography.titleMedium,
                )
            }
        }

        /*
          « MES PROGRÈS » EST UNE CARTE, et elle vient après l'exercice du jour
          et les cours : elle regarde en arrière, et ce n'est pas ce qu'un
          enfant vient faire. Pas de corail non plus — un seul accent, et il est
          sur « Commencer ».
        */
        Card(
            onClick = onProgres,
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = OverLearnSize.touchTarget)
                .testTag(EtiquettesEnfant.PROGRES_OUVRIR),
        ) {
            Column(
                modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
                verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
            ) {
                Text(
                    text = texte("child.menu.progress"),
                    style = MaterialTheme.typography.titleMedium,
                )
                Text(
                    text = texte("progress.see"),
                    style = MaterialTheme.typography.bodyMedium,
                )
            }
        }

        onChangerDEnfant?.let {
            LienSecondaire(
                libelle = texte("child.switch"),
                onClick = it,
                etiquetteDeTest = EtiquettesEnfant.CHANGER_D_ENFANT,
            )
        }
    }
}

/**
 * L'EXERCICE DU JOUR — trois états, et ils ne disent pas la même chose.
 *
 * Il y a une série à faire, elle est déjà faite (on en propose une autre), ou
 * rien n'est publié pour ce niveau. L'état « fait » existe parce qu'il
 * manquait : l'accueil reproposait « Commencer » comme si la série du jour
 * n'avait pas eu lieu, et l'élève qui venait de finir n'avait aucun retour.
 *
 * Les trois états viennent de `daily_exercise` — `available` et `done_today` —,
 * jamais d'un calcul local : « aujourd'hui » est le jour de la FAMILLE, dans
 * son fuseau et sur l'heure applicative.
 */
@Composable
private fun CarteDuJour(
    duJour: ExerciceDuJour?,
    nomDeMatiere: (String?) -> String,
    onCommencer: (String?) -> Unit,
) {
    Card(modifier = Modifier.fillMaxWidth().testTag(EtiquettesEnfant.CARTE_DU_JOUR)) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
        ) {
            Text(
                text = texte("child.home.daily"),
                style = MaterialTheme.typography.labelLarge,
            )

            when {
                duJour == null -> Unit

                /*
                  RIEN DE PUBLIÉ POUR CE NIVEAU AUJOURD'HUI — et ce n'est pas
                  le même vide que « tu as déjà fait ta série » juste en
                  dessous. L'un dit qu'Aïda n'a pas encore publié, l'autre que
                  l'enfant a fini pour aujourd'hui. Deux vides, deux phrases.
                */
                !duJour.disponible -> EtatVide(
                    vide = VideNomme.ACCUEIL_DU_JOUR,
                    etiquetteDeTest = EtiquettesEnfant.CARTE_DU_JOUR_VIDE,
                )

                duJour.faitAujourdHui -> {
                    Text(
                        text = texte("child.home.daily.done"),
                        style = MaterialTheme.typography.labelLarge,
                        modifier = Modifier.testTag(EtiquettesEnfant.FAIT_AUJOURD_HUI),
                    )
                    Text(
                        text = texte("child.home.daily.another"),
                        style = MaterialTheme.typography.titleMedium,
                    )
                    Text(
                        text = texte(
                            "child.home.daily.another.meta",
                            mapOf("subject" to nomDeMatiere(duJour.codeDeMatiere)),
                        ),
                        style = MaterialTheme.typography.bodyMedium,
                    )
                    BoutonDuJour(duJour, onCommencer)
                }

                else -> {
                    Text(
                        text = texte(
                            "child.home.daily.title",
                            mapOf("subject" to nomDeMatiere(duJour.codeDeMatiere)),
                        ),
                        style = MaterialTheme.typography.titleMedium,
                    )
                    // LE COMPTE ET LA DURÉE NE SONT ÉCRITS QUE S'ILS EXISTENT :
                    // `daily_exercise` ne les rend pas quand rien n'est publié,
                    // et un zéro inventé donnerait « 0 question · environ
                    // 0 min ».
                    val questions = duJour.nombreDeQuestions
                    val minutes = duJour.minutes
                    if (questions != null && minutes != null) {
                        Text(
                            text = texte(
                                "child.home.daily.meta",
                                mapOf("count" to questions, "minutes" to minutes),
                            ),
                            style = MaterialTheme.typography.bodyMedium,
                        )
                    }
                    BoutonDuJour(duJour, onCommencer)
                }
            }
        }
    }
}

@Composable
private fun BoutonDuJour(duJour: ExerciceDuJour, onCommencer: (String?) -> Unit) {
    BoutonPrincipal(
        // Déjà fait aujourd'hui : c'est une AUTRE série, et le bouton le dit.
        libelle = texte(if (duJour.faitAujourdHui) "practice.done.next" else "practice.start"),
        onClick = { onCommencer(duJour.codeDeMatiere) },
        etiquetteDeTest = EtiquettesEnfant.COMMENCER,
    )
}

/**
 * « MES MATIÈRES » : des pastilles, et elles mènent au choix déjà filtré.
 *
 * L'enfant qui touche « Français » ne doit pas rechoisir sa matière de l'autre
 * côté.
 */
@Composable
private fun PastillesDeMatieres(
    matieres: List<Matiere>,
    langue: String,
    onMatiere: (String) -> Unit,
) {
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .horizontalScroll(rememberScrollState())
            .testTag(EtiquettesEnfant.MATIERES),
        horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
    ) {
        matieres.forEach { matiere ->
            LienSecondaire(
                libelle = matiere.nomCourt(langue),
                onClick = { onMatiere(matiere.code) },
                etiquetteDeTest = EtiquettesEnfant.matiere(matiere.code),
                modifier = Modifier.heightIn(min = OverLearnSize.touchTarget),
            )
        }
    }
}

/**
 * LA BANDE D'AVATAR : le dessin, sa bulle, la série et trois badges.
 *
 * ELLE A SON PROPRE MODÈLE, et c'est voulu : ces quatre morceaux sont la
 * colonne de côté de l'accueil. Chacun peut manquer sans que l'accueil manque —
 * sans la série, l'écran tient ; sans l'exercice du jour, non. Les faire lire
 * par `EnfantViewModel` aurait lié le sort de l'exercice du jour à celui d'un
 * badge.
 *
 * LA BULLE NE DISPARAÎT JAMAIS : son repli est le message neutre, choisi par
 * `avatar_message_today` pour le jour de la FAMILLE. L'appareil ne décide pas
 * quel jour on est.
 *
 * TROIS BADGES, GAGNÉS ET À GAGNER, dans l'ordre déjà rangé par `:core` :
 * montrer les gagnés seuls cacherait ce qui reste à faire.
 */
@Composable
private fun BandeDAvatar(
    recompenses: EtatDesRecompenses,
    onAvatar: () -> Unit,
    onBadges: () -> Unit,
) {
    val etat = recompenses

    Card(
        onClick = onAvatar,
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = OverLearnSize.touchTarget)
            .testTag(EtiquettesEnfant.AVATAR_OUVRIR),
    ) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(OverLearnComponent.cardPadding),
            verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
        ) {
            Row(
                horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                AvatarDessine(
                    choix = etat.choixPorte,
                    formes = etat.formes,
                    taille = TailleDAvatar.PETIT,
                )
                Text(
                    text = texte(etat.message.cle, etat.message.params),
                    style = MaterialTheme.typography.bodyLarge,
                    modifier = Modifier.testTag(EtiquettesEnfant.AVATAR_BULLE),
                )
            }

            // La pastille de série n'apparaît QUE s'il y a une série : « 0 jour »
            // n'encourage personne, et l'or est réservé à la réussite.
            if (etat.serie > 0) {
                PastilleDeSerieDAccueil(etat.serie)
            }

            /*
              LE RAIL, ET SON VIDE QUI SE NOMME (lot A11).

              Avant, le rail entier s'effaçait quand la base ne publiait aucun
              badge — et avec lui « Voir tous les badges », le seul chemin vers
              la galerie. L'enfant ne voyait rien et n'avait rien à toucher :
              un vide muet, qui ressemble à un chargement sans fin.

              LE VIDE N'EST DIT QU'APRÈS LA RÉPONSE. Tant que
              `student_badges` n'a pas répondu, le rail se TAIT — ni voyant ni
              phrase : c'est une bande à l'intérieur d'un écran garni, et un
              voyant de plus sur l'accueil ne dirait rien à personne. C'est le
              choix d'iOS (`badgesWereRead` dans `ChildHomeView`).
            */
            when (etatDuContenu(lu = etat.badgesLus, garni = etat.badges.isNotEmpty())) {
                EtatDuContenu.CHARGEMENT -> Unit

                EtatDuContenu.VIDE -> {
                    EtatVide(
                        vide = VideNomme.BADGES_RAIL,
                        etiquetteDeTest = EtiquettesEnfant.BADGES_RAIL_VIDE,
                    )
                    LienSecondaire(
                        libelle = texte("badges.see.all"),
                        onClick = onBadges,
                        etiquetteDeTest = EtiquettesEnfant.BADGES_OUVRIR,
                    )
                }

                EtatDuContenu.GARNI -> {
                    etat.badges.take(3).forEach { PastilleDeBadge(it) }
                    LienSecondaire(
                        libelle = texte("badges.see.all"),
                        onClick = onBadges,
                        etiquetteDeTest = EtiquettesEnfant.BADGES_OUVRIR,
                    )
                }
            }
        }
    }
}

/**
 * La pastille de série de l'accueil. Elle est écrite ici et non partagée avec
 * la progression parce que les deux n'ont pas le même conteneur : factoriser
 * demanderait un composant paramétré pour une différence de deux lignes.
 */
@Composable
private fun PastilleDeSerieDAccueil(jours: Int) {
    val palette = LocalPalette.current
    Surface(
        color = palette.surfaceCelebrate,
        contentColor = palette.textOnCelebrate,
        shape = RoundedCornerShape(OverLearnComponent.chipRadius),
        modifier = Modifier.testTag(EtiquettesEnfant.PROGRES_SERIE),
    ) {
        Text(
            text = texte("child.home.streak", mapOf("days" to jours)),
            style = MaterialTheme.typography.labelLarge,
            modifier = Modifier.padding(
                horizontal = OverLearnComponent.chipPaddingInline,
                vertical = OverLearnComponent.chipPaddingBlock,
            ),
        )
    }
}
