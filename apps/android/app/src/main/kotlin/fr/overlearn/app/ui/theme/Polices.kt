package fr.overlearn.app.ui.theme

import androidx.compose.ui.text.font.FontFamily
import fr.overlearn.designtokens.OverLearnFontFamily

/**
 * LES POLICES — ET CE QUI MANQUE ENCORE, DIT ICI PLUTÔT QUE CACHÉ.
 *
 * La charte veut Fraunces pour les titres et Lexend pour tout le reste, les
 * deux AUTO-HÉBERGÉES : jamais un appel à un CDN (CLAUDE.md). Le dépôt ne
 * contient à ce jour que des `.woff2`, parce que c'est ce que le web consomme.
 * CoreText, sur iOS, lit le WOFF2 ; le chargeur de polices d'Android ne lit que
 * TTF et OTF. Les fichiers du dépôt sont donc INUTILISABLES tels quels ici.
 *
 * Convertir demande `woff2_decompress` ou `fontTools` — un WOFF2 n'est pas
 * seulement compressé en Brotli, il transforme aussi la table `glyf`, donc
 * décompresser ne suffit pas. Aucun des deux outils n'est sur ce poste, et
 * télécharger les `.ttf` d'origine depuis Google Fonts n'est pas une décision
 * de Claude (même remarque que `FontRegistry.swift` côté iOS).
 *
 * En attendant, et c'est une DETTE ÉCRITE, pas un choix : la famille système.
 * Le reste de la typographie de la charte est, lui, bien appliqué — tailles,
 * interlignes, graisses, hiérarchie (voir `Theme.kt`). Quand les `.ttf`
 * entreront dans `app/src/main/res/font/`, ce fichier est le SEUL à changer.
 *
 * Ce qui est ainsi perdu, pour être honnête sur le coût : Lexend est dessinée
 * pour la lecture et c'est ce qui a motivé son choix pour des enfants dys ;
 * la famille système d'Android (Roboto) est une police correcte, mais ce n'est
 * pas le même service rendu.
 */
public fun familleDe(token: OverLearnFontFamily): FontFamily = when (token) {
    // Les deux familles de la charte : à remplacer par `FontFamily(Font(R.font…))`
    // dès que les fichiers TTF existent.
    OverLearnFontFamily.LEXEND -> FontFamily.SansSerif
    OverLearnFontFamily.FRAUNCES -> FontFamily.Serif
    // Celle-ci est bien la bonne : le token DIT « monospace du système ».
    OverLearnFontFamily.SYSTEMMONOSPACED -> FontFamily.Monospace
    // Polices de lecture, proposées plus tard dans les réglages de confort.
    OverLearnFontFamily.ATKINSON -> FontFamily.SansSerif
    OverLearnFontFamily.OPENDYSLEXIC -> FontFamily.SansSerif
}
