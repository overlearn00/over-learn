package fr.overlearn.app.ui.enfant

import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.scale
import androidx.compose.ui.semantics.hideFromAccessibility
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import fr.overlearn.app.ui.theme.LocalPalette
import fr.overlearn.app.ui.theme.PaletteOverLearn
import fr.overlearn.core.enfant.AccessoireDAvatar
import fr.overlearn.core.enfant.ChoixDAvatar
import fr.overlearn.core.enfant.FondDAvatar
import fr.overlearn.core.enfant.FormeDAvatar
import fr.overlearn.core.enfant.FormeDeCheveux
import fr.overlearn.core.enfant.StyleDeTenue
import fr.overlearn.designtokens.OverLearnSize

/**
 * L'AVATAR, DESSINÉ — aucun fichier image, aucun visage, aucun réseau.
 *
 * C'est l'option C de l'ADR 0051, troisième client : les pièces sont redessinées
 * en Compose et leurs couleurs viennent de la palette, donc du même
 * `tokens.json` que le web et iOS, avec le même contrôle de contraste en CI.
 * Les deux autres options ont été écartées là-bas et pour des raisons qui
 * tiennent encore : une image porte SES couleurs (il en faudrait une par teint,
 * par nuance et par mode), et un rendu serveur demanderait un appel réseau sur
 * presque tous les écrans de l'enfant — qui n'aurait donc plus d'avatar hors
 * ligne.
 *
 * CE QUI EST DUPLIQUÉ, ET CE QUI NE L'EST PAS. La géométrie existe maintenant
 * en trois langages : c'est de la PRÉSENTATION, et l'arrondi d'un chapeau n'est
 * pas une règle de produit. Ce qui n'est pas dupliqué : la liste des pièces (en
 * base), le déblocage (en base), la couleur (dans les tokens).
 *
 * LA DETTE EST NOMMÉE, et elle a son lot : l'ADR 0051 décide que la géométrie
 * devienne une donnée partagée (`packages/avatar/shapes.json`). Tant qu'elle
 * n'existe pas, la barrière `avatar-vocabulaire` compare les trois vocabulaires
 * et échoue sur un écart. Ce qu'elle ne peut PAS voir : un tracé retouché.
 *
 * LE REPÈRE EST CELUI DU WEB : un carré de 120 × 120, comme le `viewBox` du
 * composant React. Tous les nombres de ce fichier sont donc les mêmes que
 * là-bas et que dans `AvatarArt.swift`, à l'unité près, et une retouche se
 * compare ligne à ligne.
 *
 * SANS VISAGE, par décision (ADR 0020) : un avatar qui sourit ou fronce les
 * sourcils prête à l'élève une émotion que le produit n'a pas à lui prêter.
 */
private const val REPERE = 120f

/** Les deux tailles de la charte, par token — jamais une valeur en `dp` écrite ici. */
public enum class TailleDAvatar(public val cote: Dp) {
    PETIT(OverLearnSize.avatarSmall),
    GRAND(OverLearnSize.avatarLarge),
}

/**
 * L'AVATAR COMPLET : jusqu'à cinq couches, dans l'ordre du web.
 *
 * Fond, buste habillé, cou et tête, coiffure, accessoire. L'ordre n'est pas
 * décoratif : la cape bohème passe DERRIÈRE le buste, le col sépare la tête du
 * buste sans trait noir, et la médaille se pose par-dessus la tenue.
 *
 * IL EST DÉCORATIF POUR LE LECTEUR D'ÉCRAN. L'avatar ne porte aucune
 * information qui ne soit pas écrite à côté : le prénom de l'enfant est sur
 * l'écran, le message de la bulle est du texte. Une image qui se décrirait
 * « avatar de Lina, cheveux longs, casquette » ferait lire trois choix de style
 * avant chaque écran.
 */
@Composable
public fun AvatarDessine(
    choix: ChoixDAvatar,
    /** Clé de pièce -> clé de forme, lue en base (`avatar_items.shape_key`). */
    formes: Map<String, String>,
    taille: TailleDAvatar = TailleDAvatar.GRAND,
    modifier: Modifier = Modifier,
) {
    val palette = LocalPalette.current
    val forme: (String?) -> String? = { cle ->
        cle?.takeIf { it.isNotBlank() }?.let { formes[it] }
    }

    Canvas(
        modifier = modifier
            .size(taille.cote)
            .semantics { hideFromAccessibility() },
    ) {
        val facteur = size.minDimension / REPERE
        // Le fond du cadre vient du token, comme la classe `.ol-avatar` du
        // web : une pièce de fond non choisie laisse un disque de couleur
        // douce, pas un trou dans la carte.
        val cadre = Path().apply { cercle(60f, 60f, 60f) }

        scale(facteur, facteur, pivot = androidx.compose.ui.geometry.Offset.Zero) {
            clipPath(cadre) {
                drawPath(cadre, palette.avatarBg)
                fond(forme(choix.background), palette)
                buste(forme(choix.outfit), palette)
                tete(forme(choix.skin), palette)
                coiffure(forme(choix.hair), palette)
                accessoire(forme(choix.accessory), palette)
            }
        }
    }
}

// ---------------------------------------------------------------- le fond

private fun DrawScope.fond(cle: String?, palette: PaletteOverLearn) {
    when (FormeDAvatar.fond(cle)) {
        FondDAvatar.UNI -> drawPath(Path().apply { cercle(60f, 60f, 60f) }, palette.avatarBg)
        FondDAvatar.CERCLES -> {
            drawPath(Path().apply { cercle(60f, 60f, 60f) }, palette.avatarBg)
            // Deux pastilles claires, posées comme sur le web (28,30 et 94,86),
            // à la même opacité.
            val pastille = palette.surfaceCard.copy(alpha = 0.7f)
            drawPath(Path().apply { cercle(28f, 30f, 11f) }, pastille)
            drawPath(Path().apply { cercle(94f, 86f, 14f) }, pastille)
        }
        null -> Unit
    }
}

// --------------------------------------------------------------- le buste

private fun DrawScope.buste(cle: String?, palette: PaletteOverLearn) {
    val style = FormeDAvatar.tenue(cle) ?: return
    val couleurs = palette.tenues[style.code] ?: return
    val (etoffe, col, accent) = couleurs

    if (style == StyleDeTenue.BOHEME) {
        // La cape passe DERRIÈRE le buste.
        drawPath(
            Path().apply {
                moveTo(16f, 116f)
                quadraticTo(60f, 72f, 104f, 116f)
                close()
            },
            col,
        )
    }

    val torse = Path().apply {
        moveTo(26f, 116f)
        quadraticTo(26f, 82f, 60f, 82f)
        quadraticTo(94f, 82f, 94f, 116f)
        close()
    }
    drawPath(torse, etoffe)
    drawPath(torse, palette.avatarOutline, style = Stroke(width = 2f))

    // Le col, en seconde couleur : il sépare la tête du buste sans trait noir.
    drawPath(
        Path().apply {
            moveTo(46f, 84f)
            quadraticTo(60f, 94f, 74f, 84f)
        },
        col,
        style = Stroke(width = 5f, cap = androidx.compose.ui.graphics.StrokeCap.Round),
    )

    decorDeTenue(style, etoffe, col, accent, palette)
}

/** Ce qui distingue un style d'un autre, par-dessus la même construction. */
private fun DrawScope.decorDeTenue(
    style: StyleDeTenue,
    @Suppress("UNUSED_PARAMETER") etoffe: Color,
    col: Color,
    accent: Color,
    palette: PaletteOverLearn,
) {
    when (style) {
        StyleDeTenue.STREETWEAR -> drawPath(
            Path().apply {
                moveTo(34f, 92f)
                quadraticTo(60f, 74f, 86f, 92f)
                quadraticTo(60f, 84f, 34f, 92f)
                close()
            },
            accent,
        )

        StyleDeTenue.GOTHIQUE -> {
            drawPath(Path().apply { cercle(60f, 100f, 5f) }, accent)
            drawPath(
                Path().apply {
                    moveTo(60f, 105f)
                    lineTo(60f, 112f)
                },
                accent,
                style = Stroke(width = 3f),
            )
        }

        StyleDeTenue.CLASSIQUE -> {
            drawPath(
                Path().apply {
                    moveTo(54f, 86f)
                    lineTo(60f, 116f)
                    lineTo(66f, 86f)
                    close()
                },
                col,
            )
            drawPath(Path().apply { cercle(60f, 94f, 5f) }, accent)
        }

        StyleDeTenue.SPORTIF -> {
            drawPath(
                Path().apply {
                    moveTo(30f, 104f)
                    lineTo(90f, 104f)
                },
                col,
                style = Stroke(width = 6f),
            )
            drawPath(Path().apply { cercle(60f, 112f, 5f) }, accent)
        }

        // La cape est déjà posée derrière le buste : rien de plus devant.
        StyleDeTenue.BOHEME -> Unit
    }
    // `palette` reste dans la signature pour que les cinq styles se lisent de
    // la même façon ; quatre n'en ont pas besoin.
    @Suppress("UNUSED_EXPRESSION") palette
}

// -------------------------------------------------------- le cou et la tête

private fun DrawScope.tete(cle: String?, palette: PaletteOverLearn) {
    // Teint 1 par défaut : il faut bien un visage, et le défaut est un choix
    // explicite plutôt qu'un hasard d'ordre de table. Même règle que le web.
    val nuance = FormeDAvatar.teint(cle) ?: 1
    val teint = palette.teints.getOrElse(nuance - 1) { palette.teints.first() }

    drawPath(
        Path().apply {
            moveTo(52f, 74f)
            lineTo(68f, 74f)
            lineTo(68f, 86f)
            lineTo(52f, 86f)
            close()
        },
        teint,
    )

    // Les oreilles d'abord : la tête les recouvre à moitié, comme sur le web où
    // elles sont dessinées après le crâne mais sous la coiffure.
    disque(32f, 52f, 6f, teint, palette)
    disque(88f, 52f, 6f, teint, palette)
    disque(60f, 50f, 28f, teint, palette)
}

/** Un disque de peau, avec son contour : la tête et les deux oreilles. */
private fun DrawScope.disque(
    x: Float,
    y: Float,
    r: Float,
    teint: Color,
    palette: PaletteOverLearn,
) {
    val chemin = Path().apply { cercle(x, y, r) }
    drawPath(chemin, teint)
    drawPath(chemin, palette.avatarOutline, style = Stroke(width = 2f))
}

// ------------------------------------------------------------- la coiffure

private fun DrawScope.coiffure(cle: String?, palette: PaletteOverLearn) {
    val coiffure = FormeDAvatar.cheveux(cle) ?: return
    val couleur = palette.cheveux.getOrElse(coiffure.nuance - 1) { palette.cheveux.first() }

    when (coiffure.forme) {
        FormeDeCheveux.COURT -> piece(couleur, palette) {
            moveTo(32f, 46f)
            demiCercleHaut(60f, 46f, 28f)
            quadraticTo(60f, 34f, 32f, 46f)
            close()
        }

        FormeDeCheveux.LONG -> {
            piece(couleur, palette) {
                moveTo(32f, 46f)
                demiCercleHaut(60f, 46f, 28f)
                quadraticTo(60f, 32f, 32f, 46f)
                close()
            }
            piece(couleur, palette) {
                moveTo(30f, 46f)
                quadraticTo(24f, 72f, 32f, 84f)
                quadraticTo(40f, 74f, 38f, 50f)
                close()
            }
            piece(couleur, palette) {
                moveTo(90f, 46f)
                quadraticTo(96f, 72f, 88f, 84f)
                quadraticTo(80f, 74f, 82f, 50f)
                close()
            }
        }

        FormeDeCheveux.BOUCLE -> {
            piece(couleur, palette) { cercle(40f, 32f, 13f) }
            piece(couleur, palette) { cercle(60f, 25f, 14f) }
            piece(couleur, palette) { cercle(80f, 32f, 13f) }
            piece(couleur, palette) { cercle(33f, 46f, 10f) }
            piece(couleur, palette) { cercle(87f, 46f, 10f) }
        }

        FormeDeCheveux.TRESSES -> {
            piece(couleur, palette) {
                moveTo(32f, 46f)
                demiCercleHaut(60f, 46f, 28f)
                quadraticTo(60f, 32f, 32f, 46f)
                close()
            }
            piece(couleur, palette) {
                moveTo(28f, 50f)
                quadraticTo(22f, 76f, 28f, 90f)
                quadraticTo(36f, 78f, 36f, 52f)
                close()
            }
            piece(couleur, palette) {
                moveTo(92f, 50f)
                quadraticTo(98f, 76f, 92f, 90f)
                quadraticTo(84f, 78f, 84f, 52f)
                close()
            }
            // Les deux perles : l'accent de la charte, et le seul endroit de la
            // coiffure où il paraît.
            piece(palette.brandAccent, palette) { cercle(30f, 94f, 5f) }
            piece(palette.brandAccent, palette) { cercle(90f, 94f, 5f) }
        }

        FormeDeCheveux.FOULARD -> {
            piece(couleur, palette) {
                moveTo(30f, 52f)
                demiCercleHaut(60f, 52f, 30f)
                quadraticTo(60f, 36f, 30f, 52f)
                close()
            }
            piece(couleur, palette) {
                moveTo(88f, 50f)
                quadraticTo(104f, 58f, 98f, 70f)
                quadraticTo(86f, 64f, 84f, 56f)
                close()
            }
        }
    }
}

// ------------------------------------------------------------ l'accessoire

private fun DrawScope.accessoire(cle: String?, palette: PaletteOverLearn) {
    when (FormeDAvatar.accessoire(cle)) {
        AccessoireDAvatar.LUNETTES -> {
            // Au trait, sans remplissage : des verres opaques cacheraient le
            // teint, et le web les dessine de la même façon.
            val encre = palette.textPrimary
            drawPath(
                Path().apply { cercle(48f, 54f, 11f) },
                encre,
                style = Stroke(width = 3f),
            )
            drawPath(
                Path().apply { cercle(72f, 54f, 11f) },
                encre,
                style = Stroke(width = 3f),
            )
            drawPath(
                Path().apply {
                    moveTo(59f, 54f)
                    lineTo(61f, 54f)
                },
                encre,
                style = Stroke(width = 3f),
            )
        }

        AccessoireDAvatar.CASQUETTE -> {
            piece(palette.brandAccent, palette) {
                moveTo(31f, 42f)
                demiCercleHaut(60f, 42f, 29f)
                close()
            }
            piece(palette.brandAccent, palette) {
                moveTo(60f, 40f)
                lineTo(104f, 40f)
                quadraticTo(104f, 48f, 60f, 48f)
                close()
            }
        }

        AccessoireDAvatar.ETOILE -> piece(palette.surfaceCelebrate, palette) {
            moveTo(94f, 20f)
            listOf(
                97f to 28f, 105f to 28f, 99f to 33f, 101f to 41f, 94f to 36f,
                87f to 41f, 89f to 33f, 83f to 28f, 91f to 28f,
            ).forEach { (x, y) -> lineTo(x, y) }
            close()
        }

        AccessoireDAvatar.MEDAILLE -> {
            // L'OR, et c'est le seul usage que la charte en autorise : un
            // moment de réussite. Cette pièce s'ouvre avec les sept jours
            // d'affilée.
            drawPath(
                Path().apply {
                    moveTo(52f, 86f)
                    lineTo(60f, 100f)
                    lineTo(68f, 86f)
                },
                palette.brandAccent,
                style = Stroke(width = 4f),
            )
            piece(palette.surfaceCelebrate, palette) { cercle(60f, 106f, 9f) }
            drawPath(
                Path().apply { cercle(60f, 106f, 4f) },
                palette.textOnCelebrate,
                style = Stroke(width = 2f),
            )
        }

        null -> Unit
    }
}

// ----------------------------------------------------------------- fabrique

/** Une pièce pleine avec son contour, le motif de presque toutes les formes. */
private fun DrawScope.piece(
    couleur: Color,
    palette: PaletteOverLearn,
    tracer: Path.() -> Unit,
) {
    val chemin = Path().apply(tracer)
    drawPath(chemin, couleur)
    drawPath(chemin, palette.avatarOutline, style = Stroke(width = 2f))
}

/** Un cercle du repère, comme `<circle cx cy r>`. */
private fun Path.cercle(x: Float, y: Float, r: Float) {
    addOval(
        androidx.compose.ui.geometry.Rect(
            left = x - r,
            top = y - r,
            right = x + r,
            bottom = y + r,
        ),
    )
}

/**
 * UN DEMI-CERCLE SUPÉRIEUR, l'arc `A r r 0 0 1` du web.
 *
 * Les trois arcs du composant web vont d'un bord à l'autre d'un cercle dont le
 * diamètre fait exactement la distance entre les deux points : ce sont donc des
 * demi-cercles, et non des arcs quelconques. L'écrire ainsi évite d'embarquer
 * un analyseur d'arcs elliptiques pour trois usages — et dit ce que le dessin
 * est.
 */
private fun Path.demiCercleHaut(x: Float, y: Float, r: Float) {
    arcTo(
        rect = androidx.compose.ui.geometry.Rect(
            left = x - r,
            top = y - r,
            right = x + r,
            bottom = y + r,
        ),
        startAngleDegrees = 180f,
        sweepAngleDegrees = 180f,
        forceMoveTo = false,
    )
}
