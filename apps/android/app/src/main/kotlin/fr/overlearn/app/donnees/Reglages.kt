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

    /**
     * LA CLÉ `ui_strings` DU LIBELLÉ, PORTÉE PAR LE MODE LUI-MÊME (lot A10).
     *
     * Deux écrans proposent ces trois choix : les réglages du compte parent et
     * l'écran de confort de l'enfant. Chacun avec son propre `when` du mode
     * vers la clé, c'étaient deux correspondances à tenir d'accord — et une
     * clé renommée par Aïda d'un seul côté ne se serait vue nulle part, le
     * repli rendant l'autre texte sans erreur.
     */
    public val cleDuNom: String get() = "theme.$cle"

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
        val CLE_ENFANT_QUI_JOUE = stringPreferencesKey("enfantQuiJoue")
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

    /**
     * QUI JOUE EN CE MOMENT — et pourquoi ça survit à l'application elle-même.
     *
     * Le mode enfant ne peut pas vivre dans la composition. Android tue les
     * applications en arrière-plan quand il a besoin de mémoire : un enfant qui
     * met le jeu de côté deux minutes retrouvait « Qui joue ? » — c'est-à-dire
     * qu'il SORTAIT du mode enfant sans jamais taper le code. Vu sur l'émulateur
     * le 2026-12-09, avec le bouton retour, qui est exactement le geste d'un
     * enfant. Le mode enfant n'est donc pas un écran, c'est un ÉTAT DE
     * L'APPAREIL, et il se relit au lancement.
     *
     * ON N'ENREGISTRE QUE L'IDENTIFIANT, pas le prénom ni le niveau : le
     * minimum nécessaire, et rien qui décrive l'enfant. Le profil est relu
     * auprès du serveur, qui reste seul à savoir qui il est — et qui ne le rend
     * plus s'il a été supprimé entre-temps.
     */
    public val enfantQuiJoue: Flow<String?> =
        contexte.reglagesStore.data.map { it[CLE_ENFANT_QUI_JOUE] }

    public suspend fun retenirLEnfantQuiJoue(id: String?) {
        contexte.reglagesStore.edit { reglages ->
            if (id == null) reglages.remove(CLE_ENFANT_QUI_JOUE) else reglages[CLE_ENFANT_QUI_JOUE] = id
        }
    }
}
