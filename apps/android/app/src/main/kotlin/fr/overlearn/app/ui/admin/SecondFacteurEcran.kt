package fr.overlearn.app.ui.admin

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.os.PersistableBundle
import android.view.WindowManager
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.selection.SelectionContainer
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.input.KeyboardType
import fr.overlearn.app.i18n.texte
import fr.overlearn.app.ui.composants.BoutonPrincipal
import fr.overlearn.app.ui.composants.CadreDEcran
import fr.overlearn.app.ui.composants.ChampDeTexte
import fr.overlearn.app.ui.composants.Encart
import fr.overlearn.app.ui.composants.LienSecondaire
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.core.admin.CleDeSecurite
import fr.overlearn.core.admin.EcranDuSecondFacteur
import fr.overlearn.core.admin.EtatDuSecondFacteur
import fr.overlearn.core.admin.InscriptionEnCours
import fr.overlearn.core.admin.ParcoursDuSecondFacteur
import fr.overlearn.core.admin.RoleDEquipe
import fr.overlearn.designtokens.OverLearnShape
import fr.overlearn.designtokens.OverLearnSpace

/** Ce que l'écran du second facteur peut demander. */
public class GestesDuSecondFacteur(
    public val charger: () -> Unit,
    public val presenter: (id: String, code: String) -> Unit,
    public val commencer: () -> Unit,
    public val confirmer: (code: String) -> Unit,
    public val retirer: (id: String) -> Unit,
    public val oublierLeSecret: () -> Unit,
)

/**
 * LE SECOND FACTEUR : le présenter, l'inscrire, le retirer.
 *
 * Port de `/admin/securite`, jumeau de `SecondFactorView.swift`. Le même écran
 * sert deux fois : à la porte de l'administration, et dans le menu, sous
 * « Sécurité ».
 */
@Composable
public fun SecondFacteurEcran(
    etat: EtatDuSecondFacteur,
    role: RoleDEquipe?,
    cleDeSucces: String?,
    gestes: GestesDuSecondFacteur,
    /** Une panne de l'aiguillage lui-même, à la porte. */
    cleDErreur: String? = null,
    pied: @Composable () -> Unit = {},
) {
    // `remember`, jamais `rememberSaveable` : le système écrirait le code sur le
    // disque. Une rotation l'efface, et il change toutes les trente secondes.
    var code by remember { mutableStateOf("") }
    var aRetirer by remember { mutableStateOf<CleDeSecurite?>(null) }

    // Quitter l'écran oublie la clé affichée. Une rotation n'est pas un départ :
    // l'activité se recrée, et la clé, qui ne se montre qu'une fois, reste.
    val activite = LocalView.current.context as? Activity
    DisposableEffect(Unit) {
        onDispose {
            if (activite?.isChangingConfigurations != true) gestes.oublierLeSecret()
        }
    }

    // Le code part, et le champ se vide : accepté ou refusé, il ne resservira pas.
    fun envoyer(envoi: (String) -> Unit) {
        val saisi = code
        code = ""
        envoi(saisi)
    }

    CadreDEcran(
        titre = texte("admin.mfa.title"),
        intro = texte("admin.mfa.why"),
        etiquette = EtiquettesAdmin.SECOND_FACTEUR,
    ) {
        val palette = LocalPalette.current
        if (role != null) PastilleDAdministration(texte(role.cle), palette.chipFg, palette.chipBg)

        val refus = etat.cleDErreur ?: cleDErreur
        if (refus != null) {
            Encart(texte(refus), etiquetteDeTest = EtiquettesAdmin.ERREUR)
        } else if (cleDeSucces != null) {
            // Un refus chasse le succès du geste précédent.
            Encart(texte(cleDeSucces), erreur = false, etiquetteDeTest = EtiquettesAdmin.SUCCES)
        }

        when (val ecran = etat.ecran) {
            EcranDuSecondFacteur.Chargement -> TexteDAppoint(texte("common.loading"))

            EcranDuSecondFacteur.Illisible -> LienSecondaire(
                libelle = texte("site.sample.again"),
                onClick = gestes.charger,
                etiquetteDeTest = EtiquettesAdmin.ACTUALISER,
            )

            EcranDuSecondFacteur.AucuneCle -> CarteDAdministration {
                TitreDeSection(texte("admin.mfa.none.title"))
                Text(texte("admin.mfa.none.intro"), style = MaterialTheme.typography.bodyLarge)
                BoutonPrincipal(
                    libelle = texte("admin.mfa.none.start"),
                    onClick = gestes.commencer,
                    actif = !etat.enCours,
                    etiquetteDeTest = EtiquettesAdmin.INSCRIRE,
                )
            }

            is EcranDuSecondFacteur.Presenter -> PresenterUneCle(
                cles = ecran.cles,
                code = code,
                onCode = { code = it },
                enCours = etat.enCours,
                onEnvoyer = { id -> envoyer { gestes.presenter(id, it) } },
            )

            is EcranDuSecondFacteur.Actif -> ClesActives(
                cles = ecran.cles,
                enCours = etat.enCours,
                onInscrire = gestes.commencer,
                onRetirer = { aRetirer = it },
            )

            is EcranDuSecondFacteur.Inscrire -> InscrireUneCle(
                inscription = ecran.inscription,
                code = code,
                onCode = { code = it },
                enCours = etat.enCours,
                onConfirmer = { envoyer(gestes.confirmer) },
                onAnnuler = {
                    code = ""
                    gestes.oublierLeSecret()
                    gestes.charger()
                },
            )
        }
        pied()
    }

    aRetirer?.let { cle ->
        ConfirmationDeRetrait(
            geste = texte("admin.mfa.active.remove"),
            message = texte("admin.mfa.active.intro"),
            onConfirmer = {
                aRetirer = null
                gestes.retirer(cle.id)
            },
            onAnnuler = { aRetirer = null },
        )
    }
}

@Composable
private fun nomDeLaCle(rang: Int): String = texte("admin.mfa.key.nth", mapOf("n" to rang + 1))

@Composable
private fun ChampDuCode(code: String, onCode: (String) -> Unit) {
    ChampDeTexte(
        valeur = code,
        onValeurChangee = onCode,
        libelle = texte("admin.mfa.code"),
        derniereAction = true,
        clavier = KeyboardType.Number,
        etiquetteDeTest = EtiquettesAdmin.CODE,
    )
}

@Composable
private fun PresenterUneCle(
    cles: List<CleDeSecurite>,
    code: String,
    onCode: (String) -> Unit,
    enCours: Boolean,
    onEnvoyer: (id: String) -> Unit,
) {
    var choix by remember { mutableStateOf<String?>(null) }
    val choisie = cles.firstOrNull { it.id == choix } ?: cles.first()
    CarteDAdministration {
        TitreDeSection(texte("admin.mfa.challenge.title"))
        if (cles.size > 1) {
            ChoixUnique(
                titre = texte("admin.mfa.which"),
                options = cles.mapIndexed { rang, cle -> cle.id to nomDeLaCle(rang) },
                choisi = choisie.id,
                onChoisir = { choix = it },
                aide = texte("admin.mfa.which.hint"),
            )
        }
        ChampDuCode(code, onCode)
        BoutonPrincipal(
            libelle = texte("admin.mfa.challenge.submit"),
            onClick = { onEnvoyer(choisie.id) },
            actif = !enCours,
            etiquetteDeTest = EtiquettesAdmin.VERIFIER,
        )
    }
}

@Composable
private fun ClesActives(
    cles: List<CleDeSecurite>,
    enCours: Boolean,
    onInscrire: () -> Unit,
    onRetirer: (CleDeSecurite) -> Unit,
) {
    CarteDAdministration {
        TitreDeSection(texte("admin.mfa.active.title"))
        Text(texte("admin.mfa.active.intro"), style = MaterialTheme.typography.bodyLarge)
        cles.forEachIndexed { rang, cle ->
            val nom = nomDeLaCle(rang)
            val geste = texte("admin.mfa.active.remove")
            Text(
                text = nom,
                style = MaterialTheme.typography.titleMedium,
                modifier = Modifier.testTag(EtiquettesAdmin.cle(rang + 1)),
            )
            BoutonDeRetrait(
                libelle = geste,
                onClick = { onRetirer(cle) },
                etiquetteDeTest = EtiquettesAdmin.retirer(rang + 1),
                actif = !enCours,
                // Deux boutons au même texte : TalkBack dit laquelle.
                modifier = Modifier.semantics { contentDescription = "$geste, $nom" },
            )
        }
        if (cles.size < ParcoursDuSecondFacteur.MAXIMUM) {
            Text(texte("admin.mfa.second.why"), style = MaterialTheme.typography.bodyLarge)
            BoutonPrincipal(
                libelle = texte("admin.mfa.second.start"),
                onClick = onInscrire,
                actif = !enCours,
                etiquetteDeTest = EtiquettesAdmin.INSCRIRE,
            )
        } else {
            Text(texte("admin.mfa.second.full"), style = MaterialTheme.typography.bodyLarge)
        }
    }
}

/**
 * LA CLÉ, MONTRÉE UNE FOIS.
 *
 * `FLAG_SECURE` tant qu'elle est à l'écran : ni capture, ni enregistrement, ni
 * vignette dans le sélecteur d'applications. Copiée, elle est marquée sensible,
 * et Android 13 ne l'affiche pas dans son aperçu du presse-papiers.
 */
@Composable
private fun InscrireUneCle(
    inscription: InscriptionEnCours,
    code: String,
    onCode: (String) -> Unit,
    enCours: Boolean,
    onConfirmer: () -> Unit,
    onAnnuler: () -> Unit,
) {
    val contexte = LocalContext.current
    var copiee by remember { mutableStateOf(false) }

    val fenetre = (LocalView.current.context as? Activity)?.window
    DisposableEffect(fenetre) {
        fenetre?.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        onDispose { fenetre?.clearFlags(WindowManager.LayoutParams.FLAG_SECURE) }
    }

    CarteDAdministration {
        TitreDeSection(texte("admin.mfa.enroll.title"))
        Text(texte("admin.mfa.enroll.steps"), style = MaterialTheme.typography.bodyLarge)
        SelectionContainer {
            Text(
                text = inscription.secret,
                style = MaterialTheme.typography.bodyLarge.copy(fontFamily = FontFamily.Monospace),
                modifier = Modifier
                    .fillMaxWidth()
                    .background(
                        LocalPalette.current.surfaceSunken,
                        RoundedCornerShape(OverLearnShape.radiusControl),
                    )
                    .padding(OverLearnSpace.inlineMd)
                    .testTag(EtiquettesAdmin.SECRET)
                    // Épelée : lue comme un mot, elle ne se recopie pas.
                    .semantics {
                        contentDescription = inscription.secret.toList().joinToString(" ")
                    },
            )
        }
        TexteDAppoint(texte("admin.mfa.enroll.once"))
        LienSecondaire(
            libelle = texte("admin.mfa.enroll.copy"),
            onClick = {
                copierSansLeMontrer(contexte, inscription.secret)
                copiee = true
            },
            etiquetteDeTest = EtiquettesAdmin.COPIER,
        )
        if (copiee) {
            Encart(
                texte("admin.mfa.enroll.copied"),
                erreur = false,
                etiquetteDeTest = EtiquettesAdmin.COPIE,
            )
        }
        ChampDuCode(code, onCode)
        BoutonPrincipal(
            libelle = texte("admin.mfa.enroll.confirm"),
            onClick = onConfirmer,
            actif = !enCours,
            etiquetteDeTest = EtiquettesAdmin.CONFIRMER,
        )
        LienSecondaire(
            libelle = texte("common.cancel"),
            onClick = onAnnuler,
            etiquetteDeTest = EtiquettesAdmin.ANNULER,
            actif = !enCours,
        )
    }
}

/** `ClipDescription.EXTRA_IS_SENSITIVE`, qui n'a de nom que depuis Android 13. */
private const val CONTENU_SENSIBLE: String = "android.content.extra.IS_SENSITIVE"

private fun copierSansLeMontrer(contexte: Context, secret: String) {
    val pressePapiers = contexte.getSystemService(ClipboardManager::class.java) ?: return
    val contenu = ClipData.newPlainText("", secret)
    contenu.description.extras = PersistableBundle().apply { putBoolean(CONTENU_SENSIBLE, true) }
    pressePapiers.setPrimaryClip(contenu)
}
