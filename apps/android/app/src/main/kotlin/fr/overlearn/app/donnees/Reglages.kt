package fr.overlearn.app.donnees

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

/**
 * LE THÈME : Automatique, Clair, Sombre — trois choix, comme sur le web et sur
 * iOS. « Automatique » suit le réglage du système, et c'est le défaut.
 *
 * POURQUOI CE RÉGLAGE EST LOCAL ET NON EN BASE : il décrit l'APPAREIL, pas le
 * compte. Un parent qui lit le soir sur son téléphone en sombre et le matin sur
 * le site en clair a raison des deux côtés. Le même raisonnement qu'iOS.
 *
 * `DataStore` et non `SharedPreferences` : la lecture est un flux, donc l'écran
 * suit le changement sans qu'on pense à le rafraîchir, et l'écriture ne bloque
 * pas le fil principal.
 */
public enum class ModeDeTheme(public val cle: String) {
    AUTOMATIQUE("auto"),
    CLAIR("light"),
    SOMBRE("dark"),
    ;

    public companion object {
        public fun depuis(valeur: String?): ModeDeTheme =
            entries.firstOrNull { it.cle == valeur } ?: AUTOMATIQUE
    }
}

private val Context.reglagesStore: DataStore<Preferences> by preferencesDataStore(
    name = "reglages",
)

public class Reglages(private val contexte: Context) {

    private companion object {
        val CLE_THEME = stringPreferencesKey("theme")
        val CLE_LANGUE = stringPreferencesKey("langue")
    }

    public val theme: Flow<ModeDeTheme> =
        contexte.reglagesStore.data.map { ModeDeTheme.depuis(it[CLE_THEME]) }

    public suspend fun choisirLeTheme(mode: ModeDeTheme) {
        contexte.reglagesStore.edit { it[CLE_THEME] = mode.cle }
    }

    /**
     * La langue retenue du dernier lancement. Sa source de vérité reste
     * `parents.locale` en base (c'est elle que lisent les fonctions SQL) : on
     * ne la garde ici que pour que le PREMIER écran après un relancement soit
     * déjà dans la bonne langue, au lieu de s'ouvrir en français puis de
     * basculer. Même raisonnement qu'iOS.
     */
    public val langue: Flow<String?> = contexte.reglagesStore.data.map { it[CLE_LANGUE] }

    public suspend fun retenirLaLangue(code: String) {
        contexte.reglagesStore.edit { it[CLE_LANGUE] = code }
    }
}
