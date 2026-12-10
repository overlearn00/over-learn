package fr.overlearn.app.ui.parent

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Checkbox
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.material3.Card
import androidx.compose.ui.platform.LocalContext
import fr.overlearn.app.donnees.ModeDeTheme
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.ChampDeTexte
import fr.overlearn.app.ui.composants.ContenuDeBoite
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.LICENCES_EMBARQUEES
import fr.overlearn.app.ui.theme.familleDe
import fr.overlearn.app.ui.theme.texteDeLaLicence
import fr.overlearn.designtokens.OverLearnFontFamily
import fr.overlearn.core.parent.EtatDAcces
import fr.overlearn.core.parent.EtatDuCodeParental
import fr.overlearn.core.parent.EtatDuCompte
import fr.overlearn.core.parent.LangueDeLApplication
import fr.overlearn.designtokens.OverLearnComponent
import fr.overlearn.designtokens.OverLearnSize
import fr.overlearn.designtokens.OverLearnSpace

/**
 * LE VERROU PARENTAL — ce qui sépare un enfant de l'espace d'un adulte.
 *
 * Le code n'est PAS vérifié ici : `verify_parent_pin` le vérifie, compte les
 * essais et pose le verrou de quinze minutes. L'écran ne contrôle que le
 * FORMAT, pour ne pas faire compter un essai à un champ à trois chiffres.
 *
 * « Code oublié » ne contourne rien : `reset_parent_pin` exige une connexion de
 * moins de cinq minutes (OL004). Quand la connexion est trop vieille, l'écran
 * ne montre pas le formulaire — il propose de se reconnecter. C'est un choix
 * d'ÉCRAN, pas une règle : la base refuserait de toute façon.
 */
@Composable
public fun VerrouEcran(
    code: EtatDuCodeParental?,
    formulaire: EtatDuFormulaire,
    onOuvrir: (String) -> Unit,
    onReinitialiser: (nouveau: String, confirmation: String) -> Unit,
    onSeReconnecter: () -> Unit,
    /**
     * CE QUE CETTE PORTE OUVRE, dit à celui qui tape le code.
     *
     * Le même écran tient deux portes : l'entrée dans l'espace parent, et la
     * SORTIE du mode enfant. Ce ne sont pas les mêmes mots, et ce n'est pas
     * cosmétique — « Vous ouvrez l'espace parent » devant un enfant qui veut
     * rendre le téléphone à son parent ne décrit pas ce qui se passe.
     */
    cleDeContexte: String = "pin.gate.context.parent",
) {
    var saisie by remember { mutableStateOf("") }
    var oublie by remember { mutableStateOf(false) }
    var nouveau by remember { mutableStateOf("") }
    var confirmation by remember { mutableStateOf("") }

    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(OverLearnSpace.panelPadding)
            .testTag(EtiquettesParent.VERROU),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
    ) {
        Text(text = texte("pin.gate.title"), style = MaterialTheme.typography.displayMedium)
        Text(text = texte("pin.gate.intro"), style = MaterialTheme.typography.bodyLarge)
        Text(text = texte(cleDeContexte), style = MaterialTheme.typography.bodyMedium)

        if (!oublie) {
            ChampDeTexte(
                valeur = saisie,
                onValeurChangee = { saisie = it.filter(Char::isDigit) },
                libelle = texte("onboarding.pin.field"),
                motDePasse = true,
                derniereAction = true,
                etiquetteDeTest = EtiquettesParent.VERROU_CHAMP,
            )
            BoutonPrincipal(
                libelle = texte("pin.gate.submit"),
                onClick = { onOuvrir(saisie) },
                actif = !formulaire.enCours,
                etiquetteDeTest = EtiquettesParent.VERROU_ENVOYER,
            )
            LienSecondaire(
            libelle = texte("pin.gate.forgot"),
            onClick = { oublie = true },
            etiquetteDeTest = EtiquettesParent.VERROU_OUBLIE,
        )
        } else {
            Text(text = texte("pin.reset.title"), style = MaterialTheme.typography.titleMedium)
            Text(text = texte("pin.reset.intro"), style = MaterialTheme.typography.bodyMedium)
            if (code?.connexionFraiche == true) {
                ChampDeTexte(
                    valeur = nouveau,
                    onValeurChangee = { nouveau = it.filter(Char::isDigit) },
                    libelle = texte("pin.change.new"),
                    motDePasse = true,
                    etiquetteDeTest = EtiquettesParent.CODE_NOUVEAU,
                )
                ChampDeTexte(
                    valeur = confirmation,
                    onValeurChangee = { confirmation = it.filter(Char::isDigit) },
                    libelle = texte("onboarding.pin.confirmField"),
                    motDePasse = true,
                    derniereAction = true,
                    etiquetteDeTest = EtiquettesParent.CODE_CONFIRMATION,
                )
                BoutonPrincipal(
                    libelle = texte("pin.reset.submit"),
                    onClick = { onReinitialiser(nouveau, confirmation) },
                    actif = !formulaire.enCours,
                    etiquetteDeTest = EtiquettesParent.CODE_ENVOYER,
                )
            } else {
                // Connexion trop vieille, ou âge inconnu : on ne propose pas un
                // formulaire que la base refusera. On propose ce qui marche.
                BoutonPrincipal(
                    libelle = texte("settings.delete.freshLogin"),
                    onClick = onSeReconnecter,
                    etiquetteDeTest = EtiquettesParent.VERROU_RECONNEXION,
                )
            }
        }

        formulaire.cleDErreur?.let {
            Encart(texte(it), etiquetteDeTest = EtiquettesParent.ERREUR)
        }
        formulaire.cleDeSucces?.let {
            Encart(texte(it), erreur = false, etiquetteDeTest = EtiquettesParent.SUCCES)
        }
    }
}

/**
 * LES RÉGLAGES DU COMPTE : le nom affiché, la langue, le code, la zone sensible.
 *
 * Deux colonnes seulement sont modifiables (`display_name`, `locale`), parce
 * que le privilège UPDATE de `parents` est restreint à celles-là en base. Un
 * champ de plus ici ne donnerait pas un droit de plus — il donnerait un refus.
 */
@Composable
public fun ReglagesEcran(
    compte: EtatDuCompte,
    adresse: String,
    langues: List<LangueDeLApplication>,
    theme: ModeDeTheme,
    formulaire: EtatDuFormulaire,
    onEnregistrer: (nom: String, langue: String) -> Unit,
    onTheme: (ModeDeTheme) -> Unit,
    onChangerLeCode: () -> Unit,
    onSupprimerLeCompte: () -> Unit,
    /** Ouvrir les licences des polices embarquées : l'OFL l'exige. */
    onLicences: () -> Unit,
    onDeconnexion: () -> Unit,
) {
    var nom by remember(compte.nomAffiche) { mutableStateOf(compte.nomAffiche.orEmpty()) }
    var langue by remember(compte.langueDuCompte) { mutableStateOf(compte.langueDuCompte) }

    CadreDEcran(
        titre = texte("settings.title"),
        etiquette = EtiquettesParent.REGLAGES,
        action = {
            // Enregistrer reste sous les yeux : la liste des langues et les
            // trois thèmes font défiler le reste.
            BoutonPrincipal(
                libelle = texte("common.save"),
                onClick = { onEnregistrer(nom, langue) },
                actif = !formulaire.enCours,
                etiquetteDeTest = EtiquettesParent.REGLAGES_ENREGISTRER,
            )
            formulaire.cleDErreur?.let {
                Encart(texte(it), etiquetteDeTest = EtiquettesParent.ERREUR)
            }
            formulaire.cleDeSucces?.let {
                Encart(texte(it), erreur = false, etiquetteDeTest = EtiquettesParent.SUCCES)
            }
        },
    ) {
        Text(text = texte("settings.profile.title"), style = MaterialTheme.typography.titleMedium)
        // L'adresse du compte : ce n'est pas un secret, c'est son nom. Elle
        // n'est pas modifiable ici — changer d'adresse demande une
        // vérification que seul le site conduit.
        Text(
            text = adresse,
            style = MaterialTheme.typography.bodyMedium,
            modifier = Modifier.testTag(EtiquettesParent.REGLAGES_ADRESSE),
        )
        ChampDeTexte(
            valeur = nom,
            onValeurChangee = { nom = it },
            libelle = texte("common.displayName"),
            etiquetteDeTest = EtiquettesParent.REGLAGES_NOM,
        )
        Text(text = texte("settings.language.title"), style = MaterialTheme.typography.titleMedium)
        langues.forEach { option ->
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = OverLearnSize.touchTarget)
                    .selectable(
                        selected = langue == option.code,
                        onClick = { langue = option.code },
                        role = Role.RadioButton,
                    ),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
            ) {
                RadioButton(selected = langue == option.code, onClick = null)
                Text(
                    text = option.nom(compte.langueDuCompte),
                    style = MaterialTheme.typography.bodyLarge,
                )
            }
        }
        // LE THÈME EST UN RÉGLAGE D'APPAREIL, pas du compte : il vit dans le
        // `DataStore` local et suit l'appareil, pas la famille. D'où sa place
        // ici, sous les réglages, et non dans ce que `parents` enregistre.
        Text(
            text = texte("theme.title"),
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.testTag(EtiquettesParent.THEME_TITRE),
        )
        ModeDeTheme.entries.forEach { mode ->
            // La clé est portée par le mode (`ModeDeTheme.cleDuNom`) : l'écran
            // de confort de l'enfant propose les mêmes trois choix, et une
            // correspondance écrite deux fois aurait fini par diverger.
            val libelle = texte(mode.cleDuNom)
            Row(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(min = OverLearnSize.touchTarget)
                    .selectable(
                        selected = mode == theme,
                        onClick = { onTheme(mode) },
                        role = Role.RadioButton,
                    )
                    .testTag(EtiquettesParent.theme(mode)),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
            ) {
                RadioButton(selected = mode == theme, onClick = null)
                Text(text = libelle, style = MaterialTheme.typography.bodyLarge)
            }
        }
        Text(text = texte("theme.hint"), style = MaterialTheme.typography.bodySmall)

        Text(text = texte("settings.section.security"), style = MaterialTheme.typography.titleMedium)
        LienSecondaire(
            libelle = texte("pin.change.title"),
            onClick = onChangerLeCode,
            etiquetteDeTest = EtiquettesParent.REGLAGES_CODE,
        )

        Text(text = texte("settings.section.danger"), style = MaterialTheme.typography.titleMedium)
        LienSecondaire(
            libelle = texte("settings.delete.title"),
            onClick = onSupprimerLeCompte,
            etiquetteDeTest = EtiquettesParent.SUPPRESSION_OUVRIR,
        )

        /*
          LES LICENCES SONT DANS L'ESPACE PARENT, ET PAS DANS LE MODE ENFANT :
          c'est une mention légale, elle s'adresse à l'adulte. Elle est hors de
          la section « danger » — afficher une licence ne supprime rien.
        */
        Text(text = texte("licences.menu"), style = MaterialTheme.typography.titleMedium)
        LienSecondaire(
            libelle = texte("licences.title"),
            onClick = onLicences,
            etiquetteDeTest = EtiquettesParent.LICENCES_OUVRIR,
        )

        LienSecondaire(
            libelle = texte("common.signOut"),
            onClick = onDeconnexion,
            etiquetteDeTest = EtiquettesParent.DECONNEXION,
        )
    }
}

/**
 * LES LICENCES DES POLICES, LISIBLES DANS L'APPLICATION.
 *
 * L'OFL demande que le texte accompagne la fonte « in each copy » : l'APK est
 * une copie, les quatre textes sont donc dans `res/raw` et cet écran les
 * montre. Un lien vers un site n'aurait pas suffi — il ne voyage pas avec le
 * paquet, et une page qui disparaît emporterait la licence.
 *
 * LE TEXTE DE LICENCE N'EST PAS TRADUIT : sa version opposable est celle de
 * l'auteur. Le titre, l'intro et le nom de la famille, eux, viennent de
 * `ui_strings` comme tout le reste.
 *
 * Il est rendu en MONOSPACE parce qu'il est écrit pour l'être : l'OFL aligne
 * ses paragraphes à la colonne, et une police proportionnelle en casse la
 * mise en page. C'est le même choix qu'iOS (`OverLearnTypography.fontMono`).
 */
@Composable
public fun LicencesEcran() {
    val contexte = LocalContext.current
    CadreDEcran(
        titre = texte("licences.title"),
        intro = texte("licences.intro"),
        etiquette = EtiquettesParent.LICENCES,
    ) {
        LICENCES_EMBARQUEES.forEach { licence ->
            Card(modifier = Modifier.fillMaxWidth()) {
                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .padding(OverLearnComponent.cardPadding),
                    verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
                ) {
                    Text(
                        text = licence.famille,
                        style = MaterialTheme.typography.titleMedium,
                    )
                    Text(
                        text = texteDeLaLicence(contexte, licence),
                        style = MaterialTheme.typography.bodySmall.copy(
                            fontFamily = familleDe(OverLearnFontFamily.SYSTEMMONOSPACED),
                        ),
                        modifier = Modifier.testTag(EtiquettesParent.licence(licence.famille)),
                    )
                }
            }
        }
    }
}

/**
 * L'ABONNEMENT — EN LECTURE SEULE, et ce n'est pas une étape manquante.
 *
 * Aucun prix, aucun bouton d'achat, aucune facturation Play : la vente est la
 * phase A8, et un abonnement vendu dans une application Android ne passe pas
 * par Stripe Checkout. L'écran DIT où cela se gère (`billing.ios.readOnly`,
 * dont la phrase parle du site et vaut pour les deux plates-formes), plutôt que
 * d'ouvrir un portail de paiement dans une application de magasin.
 *
 * Les dates sont écrites par `Intl` côté serveur-texte : ici, c'est la chaîne
 * ISO de la base qui est passée au texte, et la mise en forme viendra avec le
 * formatage de dates du lot suivant. Elle n'est PAS bricolée à la main.
 */
@Composable
public fun AbonnementEcran(acces: EtatDAcces?) {
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(OverLearnSpace.panelPadding)
            .testTag(EtiquettesParent.ABONNEMENT),
        verticalArrangement = Arrangement.spacedBy(OverLearnSpace.stackSm),
    ) {
        Text(text = texte("billing.title"), style = MaterialTheme.typography.displayMedium)
        Text(
            text = texte(acces?.cleDuStatut ?: "billing.status.none"),
            style = MaterialTheme.typography.titleMedium,
            modifier = Modifier.testTag(EtiquettesParent.ABONNEMENT_STATUT),
        )
        Text(text = texte("billing.ios.readOnly"), style = MaterialTheme.typography.bodyLarge)
        acces?.let {
            Text(
                text = texte(
                    "billing.children.covered",
                    mapOf("count" to it.enfantsAuMaximum.toString()),
                ),
                style = MaterialTheme.typography.bodyMedium,
            )
        }
    }
}

/**
 * SUPPRIMER LE COMPTE — exigé par Google comme par Apple, et fait pour de vrai.
 *
 * Trois gestes, dans cet ordre : comprendre, recopier le mot, donner le code.
 * LES GARDES PASSENT AVANT LA BOÎTE DE CONFIRMATION (leçon D2 d'iOS) : si le
 * mot est mal recopié, l'écran le dit TOUT DE SUITE, à côté du champ, et
 * n'ouvre aucune boîte. Faire confirmer une action déjà condamnée apprend au
 * parent que la confirmation ne veut rien dire.
 *
 * Le mot attendu vient de `ui_strings` (`settings.delete.keyword`), sensible à
 * la casse, et la base le revérifie (OL068). Rien ici ne remplace ses gardes :
 * fraîcheur de connexion (OL004), existence du parent, mot, puis code.
 */
@Composable
public fun SuppressionDuCompteEcran(
    formulaire: EtatDuFormulaire,
    // LE MOT ATTENDU VOYAGE AVEC LE GESTE. Il vient de `ui_strings`, donc d'un
    // `@Composable`, et un rappel n'en est pas un : le lire au moment du clic
    // serait impossible. L'écran le tient, l'écran le passe.
    onRefuserAvant: (compris: Boolean, mot: String, motAttendu: String, code: String) -> Boolean,
    onSupprimer: (compris: Boolean, mot: String, motAttendu: String, code: String) -> Unit,
) {
    var compris by remember { mutableStateOf(false) }
    var mot by remember { mutableStateOf("") }
    var code by remember { mutableStateOf("") }
    var boiteOuverte by remember { mutableStateOf(false) }
    val motAttendu = texte("settings.delete.keyword")

    CadreDEcran(
        titre = texte("settings.delete.title"),
        intro = texte("settings.delete.warning"),
        etiquette = EtiquettesParent.SUPPRESSION,
        action = {
            BoutonPrincipal(
                libelle = texte("settings.delete.submit"),
                onClick = {
                    // D2 : on demande d'abord si c'est DÉJÀ refusé. Si oui, le
                    // message s'affiche et la boîte ne s'ouvre pas.
                    if (!onRefuserAvant(compris, mot, motAttendu, code)) boiteOuverte = true
                },
                actif = !formulaire.enCours,
                etiquetteDeTest = EtiquettesParent.SUPPRESSION_ENVOYER,
            )
            formulaire.cleDErreur?.let {
                Encart(texte(it), etiquetteDeTest = EtiquettesParent.ERREUR)
            }
            formulaire.cleDeSucces?.let {
                Encart(texte(it), erreur = false, etiquetteDeTest = EtiquettesParent.SUCCES)
            }
        },
    ) {

        Row(
            modifier = Modifier
                .fillMaxWidth()
                .heightIn(min = OverLearnSize.touchTarget)
                .toggleable(value = compris, onValueChange = { compris = it }, role = Role.Checkbox)
                .testTag(EtiquettesParent.SUPPRESSION_COMPRIS),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(OverLearnSpace.inlineSm),
        ) {
            Checkbox(checked = compris, onCheckedChange = null)
            Text(
                text = texte("settings.delete.step1"),
                style = MaterialTheme.typography.bodyLarge,
            )
        }

        ChampDeTexte(
            valeur = mot,
            onValeurChangee = { mot = it },
            libelle = texte("settings.delete.step2"),
            etiquetteDeTest = EtiquettesParent.SUPPRESSION_MOT,
        )
        ChampDeTexte(
            valeur = code,
            onValeurChangee = { code = it.filter(Char::isDigit) },
            libelle = texte("onboarding.pin.field"),
            motDePasse = true,
            derniereAction = true,
            etiquetteDeTest = EtiquettesParent.SUPPRESSION_CODE,
        )
    }

    if (boiteOuverte) {
        AlertDialog(
            onDismissRequest = { boiteOuverte = false },
            title = { Text(texte("settings.delete.title")) },
            text = { Text(texte("settings.delete.warning")) },
            confirmButton = {
                // UNE BOÎTE DE DIALOGUE EST UNE FENÊTRE À PART.
                //
                // `testTagsAsResourceId` est posé une fois, sur la racine de
                // l'activité ; le contenu d'une boîte n'en descend pas, et ses
                // étiquettes n'arrivaient donc pas dans le vidage d'UiAutomator.
                // La recette voyait une boîte à l'écran et jurait qu'elle
                // n'existait pas — pendant six essais, le 2026-12-09.
                ContenuDeBoite {
                TextButton(
                    onClick = {
                        boiteOuverte = false
                        onSupprimer(compris, mot, motAttendu, code)
                    },
                    modifier = Modifier
                        .heightIn(min = OverLearnSize.touchTarget)
                        .testTag(EtiquettesParent.SUPPRESSION_CONFIRMER),
                ) { Text(texte("settings.delete.submit")) }
                }
            },
            dismissButton = {
                // Dans une boîte, l'accent reste sur l'action qui confirme :
                // « Annuler » ne doit pas se disputer le regard avec elle.
                LienSecondaire(
                    libelle = texte("common.cancel"),
                    onClick = { boiteOuverte = false },
                    etiquetteDeTest = EtiquettesParent.SUPPRESSION_ANNULER,
                )
            },
        )
    }
}
