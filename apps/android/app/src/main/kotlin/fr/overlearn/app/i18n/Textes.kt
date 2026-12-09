package fr.overlearn.app.i18n

import androidx.compose.runtime.Composable
import androidx.compose.runtime.ProvidableCompositionLocal
import androidx.compose.runtime.compositionLocalOf
import fr.overlearn.core.i18n.MessageVars
import fr.overlearn.core.i18n.OverlearnLocale
import fr.overlearn.core.i18n.Translator

/**
 * LE TRADUCTEUR, À PORTÉE DE TOUT COMPOSABLE.
 *
 * `compositionLocalOf` et non la version statique : le corpus CHANGE en cours
 * de route (repli, puis cache, puis base), et chaque texte affiché doit se
 * redessiner quand il change. La version statique redessinerait tout l'arbre à
 * chaque fois, ce qui marche aussi mais coûte beaucoup plus.
 *
 * Le défaut est un traducteur VIDE, et c'est volontaire : un composable qui
 * oublierait de fournir le vrai affiche des chaînes vides, pas la clé brute.
 * Une clé brute à l'écran est une faute visible par un parent (CLAUDE.md) ; un
 * vide se voit en test.
 */
public val LocalTextes: ProvidableCompositionLocal<Translator> = compositionLocalOf {
    Translator(strings = emptyMap(), locale = OverlearnLocale.DEFAULT)
}

/** `texte("auth.signIn.title")` — la seule façon d'écrire un texte à l'écran. */
@Composable
public fun texte(cle: String, variables: MessageVars? = null): String =
    LocalTextes.current.get(cle, variables)
