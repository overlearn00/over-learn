package fr.overlearn.app.donnees

import fr.overlearn.app.config.Environnement
import io.github.jan.supabase.SupabaseClient
import io.github.jan.supabase.auth.Auth
import io.github.jan.supabase.auth.FlowType
import io.github.jan.supabase.auth.MemoryCodeVerifierCache
import io.github.jan.supabase.createSupabaseClient
import io.github.jan.supabase.postgrest.Postgrest
import io.github.jan.supabase.storage.Storage
import io.ktor.client.engine.okhttp.OkHttp

/**
 * LE CLIENT SUPABASE — UN SEUL par processus (ADR 0070).
 *
 * Deux clients voudraient dire deux rafraîchissements de jeton concurrents :
 * le premier qui aboutit invalide le jeton de rafraîchissement de l'autre, et
 * le parent est déconnecté sans raison visible. Il est donc construit une fois,
 * dans `AppContainer`, et jamais dans un `ViewModel`.
 *
 * TROIS MODULES, ET PAS UN DE PLUS (ADR 0069) : Auth, Postgrest, Storage. Ni
 * Realtime (aucun écran n'a besoin d'un flux temps réel, et un socket ouvert
 * coûte de la batterie), ni Functions (les fonctions Edge s'appellent par
 * `POST` ordinaire, et le module impose une forme d'erreur qui n'est pas celle
 * de nos codes `OLxxx`).
 *
 * OkHttp comme moteur : c'est celui d'Android, déjà présent, et il porte le
 * groupement de connexions et la gestion du proxy du système.
 *
 * `MemoryCodeVerifierCache` : le vérifieur PKCE ne concerne que les connexions
 * par lien ou par fournisseur tiers, qu'aucun écran n'emploie. Le cache par
 * défaut l'écrirait sur le disque EN CLAIR. En mémoire, il disparaît avec le
 * processus — ce qui est exactement sa durée de vie utile.
 */
public fun creerClientSupabase(
    environnement: Environnement,
    sessionManager: SessionDansLeCoffre,
): SupabaseClient = createSupabaseClient(
    supabaseUrl = environnement.urlSupabase,
    supabaseKey = environnement.clePubliable,
) {
    install(Auth) {
        this.sessionManager = sessionManager
        codeVerifierCache = MemoryCodeVerifierCache()
        // La session est relue du coffre au démarrage, et rafraîchie toute
        // seule. `awaitInitialization()` sert à ne pas décider « déconnecté »
        // avant que cette relecture ait eu lieu (ADR 0069, divergence 4).
        autoLoadFromStorage = true
        autoSaveToStorage = true
        alwaysAutoRefresh = true
        flowType = FlowType.PKCE
    }
    install(Postgrest)
    install(Storage)
    httpEngine = OkHttp.create()
}
