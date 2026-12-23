package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.LinearProgressIndicator
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.style.TextAlign
import fr.overlearn.app.R
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.EtatVide
import fr.overlearn.core.vides.VideNomme
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.enfant.BadgeDeLEnfant
import fr.overlearn.core.enfant.ChiffresDeLEnfant
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Numbers
import fr.overlearn.designtokens.OverLearnComponent
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * MES PROGRÈS, côté élève.
 *
 * CE QUI EST MONTRÉ : ce qui a été fait, ce qui a été réussi, ce qui reste à
 * revoir. CE QUI NE L'EST PAS : un pourcentage, un classement, du rouge. Un
 * enfant qui lit « 42 % » n'apprend rien sur ce qu'il doit revoir ; il apprend
 * seulement qu'il est mauvais. C'est la règle du web et d'iOS, et elle ne se
 * négocie pas en arrivant sur Android.
 *
 * AUCUN CHIFFRE N'EST CALCULÉ ICI. `child_metrics` compte PAR QUESTION, en SQL,
 * et c'est la même fonction que l'écran de fin de série : les deux ne peuvent
 * donc pas se contredire. `child_streak` compte les jours dans le fuseau de la
 * famille. `child_to_review` nomme les questions qui ont résisté.
 *
 * LES CHIFFRES SONT GROS, leur étiquette est petite : c'est le chiffre qu'on
 * vient voir, pas son nom. Et ils sont en colonne, pas en rangée — trois grands
 * nombres sur une ligne de téléphone tombent à une taille où ils ne sont plus
 * grands, et la règle dys l'emporte sur la ressemblance de maquette.
 *
 * UNE BARRE PAR MATIÈRE, ET LA PHRASE DESSOUS. « 3 bonnes réponses sur 7 »
 * demande un calcul ; une barre se lit sans compter. La phrase reste, pour le
 * lecteur d'écran et pour qui préfère les chiffres — jamais une information
 * portée par la seule forme.
 *
 * « À REVOIR » RÉPOND À UNE AUTRE QUESTION QUE LES CHIFFRES : les nombres
 * comptent le MEILLEUR résultat par question, donc une erreur corrigée
 * disparaît — ils ne peuvent jamais montrer ce qui a coincé.
 *
 * UN SEUL ACCENT : « Aller s'entraîner ». L'écran de progression est aussi
 * l'endroit d'où l'on repart travailler.
 */
@Composable
public fun ProgresEcran(
    etat: EtatDesRecompenses,
    locale: OverlearnLocale,
    nomDeMatiere: (String) -> String,
    onBadges: () -> Unit,
    onEntrainement: () -> Unit,
    onFermer: () -> Unit,
) {
    CadreDEcran(
        titre = texte("progress.title"),
        etiquette = EtiquettesEnfant.PROGRES,
        action = {
            BoutonPrincipal(
                libelle = texte("child.menu.practice"),
                onClick = onEntrainement,
                etiquetteDeTest = EtiquettesEnfant.PROGRES_ENTRAINEMENT,
            )
            LienSecondaire(
                libelle = texte("common.back"),
                onClick = onFermer,
                etiquetteDeTest = EtiquettesEnfant.PROGRES_FERMER,
            )
        },
    ) {
        etat.cleDErreur?.let { Encart(texte(it), etiquetteDeTest = EtiquettesEnfant.ERREUR) }

        val chiffres = etat.chiffres
        when {
            // Pas encore lu : on le dit. Une page vide ressemble à une panne,
            // et « 0 question » serait un mensonge.
            chiffres == null -> CircularProgressIndicator(
                modifier = Modifier.testTag(EtiquettesEnfant.CHARGEMENT),
            )

            /*
              RIEN ENCORE, ET LA SORTIE EST DÉJÀ LÀ. Le vide ne porte aucun
              accent : « S'entraîner » en bas de l'écran EST le geste qui fait
              avancer, et c'est lui qui a le corail. Un second accent sur la
              phrase du vide mettrait les deux au même rang.
            */
            chiffres.questionsCommencees == 0 -> EtatVide(
                vide = VideNomme.PROGRES,
                etiquetteDeTest = EtiquettesEnfant.PROGRES_VIDE,
            )

            else -> {
                Chiffre("progress.answered", chiffres.questionsCommencees, locale, EtiquettesEnfant.PROGRES_REPONDUES)
                Chiffre("progress.correct", chiffres.trouvees, locale, EtiquettesEnfant.PROGRES_BONNES)
                Chiffre(
                    "progress.without.hints",
                    chiffres.trouveesSansAide,
                    locale,
                    EtiquettesEnfant.PROGRES_SANS_AIDE,
                )
                PastilleDeSerie(etat.serie)
                ParMatiere(chiffres, nomDeMatiere)
                ARevoir(etat, nomDeMatiere)
                BadgesGagnes(etat.badgesGagnes)
                // La galerie montre AUSSI ce qui reste à gagner : d'ici, on ne
                // voit que les récompenses déjà obtenues.
                LienSecondaire(
                    libelle = texte("badges.see.all"),
                    onClick = onBadges,
                    etiquetteDeTest = EtiquettesEnfant.BADGES_OUVRIR,
                )
            }
        }
    }
}

/**
 * UN CHIFFRE ET SON ÉTIQUETTE. Le nombre est écrit par `Intl` — ici
 * `formatNumber` —, jamais par une interpolation : la langue décide du
 * séparateur de milliers.
 */
@Composable
private fun Chiffre(cle: String, valeur: Int, locale: OverlearnLocale, etiquette: String) {
    Card(modifier = Modifier.fillMaxWidth().testTag(etiquette)) {
        Column(modifier = Modifier.padding(OverLearnSpace.stackSm)) {
            Text(text = texte(cle), style = MaterialTheme.typography.labelLarge)
            Text(
                text = Numbers.format(valeur.toLong(), locale),
                style = MaterialTheme.typography.displayMedium,
            )
        }
    }
}

/**
 * LA PASTILLE DE SÉRIE N'APPARAÎT QUE S'IL Y A UNE SÉRIE.
 *
 * « Série : 0 jour » n'encourage personne, et l'or de la charte est réservé aux
 * moments de réussite. Le zéro vient de `child_streak`, qui décide elle-même
 * qu'une série plus vieille qu'hier est finie.
 */
@Composable
private fun PastilleDeSerie(jours: Int) {
    if (jours <= 0) return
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

/**
 * UNE BARRE PAR MATIÈRE. La PART est calculée pour la barre, et c'est de
 * l'affichage : les deux nombres viennent de la base, et aucune décision ne
 * pend à ce rapport — ni badge, ni niveau, ni droit.
 */
@Composable
private fun ParMatiere(
    chiffres: ChiffresDeLEnfant,
    nomDeMatiere: (String) -> String,
) {
    if (chiffres.parMatiere.isEmpty()) return
    Text(text = texte("progress.by.subject"), style = MaterialTheme.typography.titleMedium)

    chiffres.parMatiere.forEach { (code, ligne) ->
        Card(
            modifier = Modifier.fillMaxWidth().testTag(EtiquettesEnfant.progresMatiere(code)),
        ) {
            Column(
                modifier = Modifier.padding(OverLearnSpace.stackSm),
                verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
            ) {
                Text(text = nomDeMatiere(code), style = MaterialTheme.typography.titleMedium)
                LinearProgressIndicator(
                    progress = {
                        if (ligne.attempted > 0) {
                            ligne.solved.toFloat() / ligne.attempted.toFloat()
                        } else {
                            0f
                        }
                    },
                    // LA BARRE N'EST PAS L'ACCENT DE L'ÉCRAN : `track.fill`,
                    // les mêmes tokens que le web et iOS. Sans eux, Material
                    // peint la barre en `primary` — le corail, qui appartient
                    // au bouton qui fait avancer (audit d'A5).
                    modifier = Modifier.fillMaxWidth(),
                    color = LocalPalette.current.pisteRemplissage,
                    trackColor = LocalPalette.current.pisteFond,
                )
                Text(
                    text = texte(
                        "progress.ratio",
                        mapOf("correct" to ligne.solved, "total" to ligne.attempted),
                    ),
                    style = MaterialTheme.typography.bodyMedium,
                )
            }
        }
    }
}

/** « À revoir » et non « Erreurs » : une invitation, pas un bulletin. */
@Composable
private fun ARevoir(etat: EtatDesRecompenses, nomDeMatiere: (String) -> String) {
    if (etat.aRevoir.isEmpty()) return
    Text(text = texte("progress.review.title"), style = MaterialTheme.typography.titleMedium)
    Text(text = texte("progress.review.intro"), style = MaterialTheme.typography.bodyMedium)

    etat.aRevoir.forEach { question ->
        Card(
            modifier = Modifier
                .fillMaxWidth()
                .testTag(EtiquettesEnfant.aRevoir(question.idDeLExercice)),
        ) {
            Column(
                modifier = Modifier.padding(OverLearnSpace.stackSm),
                verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackXs),
            ) {
                Text(
                    text = nomDeMatiere(question.codeDeMatiere),
                    style = MaterialTheme.typography.titleMedium,
                )
                Text(
                    text = question.consigne,
                    style = MaterialTheme.typography.bodyLarge,
                    textAlign = TextAlign.Start,
                )
            }
        }
    }
}

/** Les badges gagnés, en bas : ce sont des récompenses, pas des résultats. */
@Composable
private fun BadgesGagnes(gagnes: List<BadgeDeLEnfant>) {
    if (gagnes.isEmpty()) return
    Text(text = texte("progress.badges"), style = MaterialTheme.typography.titleMedium)
    gagnes.forEach { PastilleDeBadge(it) }
}

/**
 * UNE PASTILLE DE BADGE — l'icône, le nom, et l'état en MOTS.
 *
 * L'ÉTAT N'EST JAMAIS PORTÉ PAR LA SEULE COULEUR : la pastille gagnée est sur
 * l'aplat de fête, celle à gagner sur le fond creux, et le mot « Gagné » ou
 * « À gagner » est écrit dans les deux cas. C'est la règle de la charte pour
 * les élèves daltoniens, et c'est aussi ce qui rend l'écran lisible par un
 * lecteur d'écran.
 */
@Composable
internal fun PastilleDeBadge(badge: BadgeDeLEnfant) {
    val palette = LocalPalette.current
    val etiquette = if (badge.gagne) {
        EtiquettesEnfant.badgeGagne(badge.code)
    } else {
        EtiquettesEnfant.badgeAGagner(badge.code)
    }
    val etat = texte(badge.cleDeLEtat)

    Surface(
        color = if (badge.gagne) palette.surfaceCelebrate else palette.surfaceSunken,
        contentColor = if (badge.gagne) palette.textOnCelebrate else palette.textPrimary,
        shape = RoundedCornerShape(OverLearnComponent.chipRadius),
        modifier = Modifier
            .heightIn(min = OverLearnSize.touchTarget)
            .testTag(etiquette),
    ) {
        Row(
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
            modifier = Modifier.padding(
                horizontal = OverLearnComponent.chipPaddingInline,
                vertical = OverLearnComponent.chipPaddingBlock,
            ),
        ) {
            IconeDeBadge(badge.nomDIcone, OverLearnSize.icon)
            Text(text = badge.nom, style = MaterialTheme.typography.labelLarge)
            Text(text = etat, style = MaterialTheme.typography.bodySmall)
        }
    }
}

/**
 * L'ICÔNE D'UN BADGE — et le repli compte autant que l'icône.
 *
 * `badges.icon_name` est une DONNÉE : Aïda crée un badge depuis
 * l'administration et choisit son icône. La liste n'est donc pas fermée, et un
 * nom inconnu de l'application NE DOIT PAS laisser un vide. Le repli est une
 * médaille générique (`award`), exactement comme sur le web et sur iOS : un
 * badge s'affiche toujours avec une image, c'est tout l'objet d'un badge.
 *
 * Les dessins viennent de lucide, convertis en `VectorDrawable` par
 * `scripts/icones-android.mjs` depuis le paquet installé : même nom, même
 * pictogramme que le web, et rien n'est redessiné à la main.
 *
 * Décorative : le nom du badge est juste à côté, et il vient de la base.
 */
@Composable
internal fun IconeDeBadge(nom: String, taille: androidx.compose.ui.unit.Dp) {
    val dessin = ICONES_DE_BADGE[nom] ?: R.drawable.ic_badge_award
    // Pas de `tint` : l'icône prend la couleur de contenu de son conteneur —
    // l'encre de fête sur une pastille gagnée, l'encre ordinaire ailleurs. En
    // poser une ici ferait une couleur de plus à tenir d'accord avec le fond.
    Icon(
        painter = painterResource(dessin),
        contentDescription = null,
        modifier = Modifier.size(taille),
    )
}

/**
 * LE REGISTRE DES ICÔNES EMBARQUÉES. Il est tenu par
 * `scripts/icones-android.mjs` : ajouter une icône demande d'y ajouter une
 * entrée, de régénérer, puis d'ajouter la ligne ici. La barrière
 * `avatar-vocabulaire` compare ce registre à ceux du web et d'iOS, et échoue
 * sur un écart — un badge ne doit pas ressembler à autre chose d'un appareil à
 * l'autre.
 */
internal val ICONES_DE_BADGE: Map<String, Int> = mapOf(
    "sprout" to R.drawable.ic_badge_sprout,
    "target" to R.drawable.ic_badge_target,
    "compass" to R.drawable.ic_badge_compass,
    "flame" to R.drawable.ic_badge_flame,
    "book" to R.drawable.ic_badge_book,
    "medal" to R.drawable.ic_badge_medal,
    "award" to R.drawable.ic_badge_award,
)
