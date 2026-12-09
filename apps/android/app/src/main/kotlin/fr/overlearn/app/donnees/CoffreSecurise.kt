package fr.overlearn.app.donnees

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * LE COFFRE — l'interface, pour que les tests n'aient pas besoin d'un Keystore.
 *
 * Trois opérations, pas une de plus. Ce qui entre ici est COURT et SENSIBLE :
 * le jeton de session, et les trois marqueurs d'appareil du verrou parental
 * (ADR 0071, ADR 0072). Jamais une donnée métier, jamais un texte d'interface.
 */
public interface CoffreSecurise {
    public fun lire(cle: String): String?
    public fun ecrire(cle: String, valeur: String)
    public fun effacer(cle: String)
}

/**
 * LE COFFRE RÉEL : une clé AES-256-GCM dans le Keystore d'Android, le
 * chiffré dans les préférences de l'application (ADR 0071).
 *
 * POURQUOI PAS `EncryptedSharedPreferences` : la seule version stable de
 * `androidx.security:security-crypto` est marquée obsolète et n'a pas de
 * successeur publié. Une dépendance abandonnée qui porte l'AUTHENTIFICATION
 * n'est pas une dépendance que ce projet prend. Le Keystore, lui, est une API
 * de la plate-forme : il ne sera pas abandonné.
 *
 * POURQUOI LA CLÉ NE DEMANDE PAS LA BIOMÉTRIE : un parent qui ouvre
 * l'application doit la trouver ouverte. Le verrou parental protège le passage
 * au mode parent, pas le démarrage (ADR 0072).
 *
 * `setRandomizedEncryptionRequired(true)` : le système impose un vecteur
 * d'initialisation neuf à chaque chiffrement. Sans cela, deux écritures de la
 * même valeur donneraient le même chiffré, ce qui dit à qui lit le fichier que
 * rien n'a changé.
 *
 * STRONGBOX n'est PAS exigé : il manque sur une grande partie des appareils
 * visés (ADR 0068), et l'exiger ferait échouer la génération de clé sur les
 * appareils les plus modestes — c'est-à-dire précisément ceux des familles pour
 * lesquelles nous visons API 26.
 *
 * QUATRE PANNES, UNE SEULE CONSÉQUENCE : clé absente, clé invalidée par un
 * changement de verrou d'écran, chiffré corrompu, Keystore indisponible. Dans
 * les quatre cas, `lire` rend `null` et la valeur est effacée : pas de session,
 * jamais de plantage. Le parent se reconnecte.
 */
public class CoffreKeystore(
    private val preferences: android.content.SharedPreferences,
) : CoffreSecurise {

    private companion object {
        const val KEYSTORE = "AndroidKeyStore"
        const val ALIAS = "fr.overlearn.coffre.v1"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
        const val TAILLE_ETIQUETTE_BITS = 128
        const val TAILLE_IV = 12
    }

    private fun cleSecrete(): SecretKey {
        val magasin = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        (magasin.getEntry(ALIAS, null) as? KeyStore.SecretKeyEntry)?.let { return it.secretKey }

        val generateur = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        generateur.init(
            KeyGenParameterSpec.Builder(
                ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .setRandomizedEncryptionRequired(true)
                .build(),
        )
        return generateur.generateKey()
    }

    override fun lire(cle: String): String? {
        val enregistre = preferences.getString(cle, null) ?: return null
        return try {
            val octets = Base64.decode(enregistre, Base64.NO_WRAP)
            require(octets.size > TAILLE_IV) { "chiffré trop court" }
            val iv = octets.copyOfRange(0, TAILLE_IV)
            val corps = octets.copyOfRange(TAILLE_IV, octets.size)
            val chiffre = Cipher.getInstance(TRANSFORMATION).apply {
                init(Cipher.DECRYPT_MODE, cleSecrete(), GCMParameterSpec(TAILLE_ETIQUETTE_BITS, iv))
            }
            String(chiffre.doFinal(corps), Charsets.UTF_8)
        } catch (echec: Exception) {
            // Clé invalidée, chiffré corrompu, Keystore muet : on oublie la
            // valeur plutôt que de propager. Voir le commentaire de la classe.
            effacer(cle)
            null
        }
    }

    override fun ecrire(cle: String, valeur: String) {
        try {
            val chiffre = Cipher.getInstance(TRANSFORMATION).apply {
                init(Cipher.ENCRYPT_MODE, cleSecrete())
            }
            val corps = chiffre.doFinal(valeur.toByteArray(Charsets.UTF_8))
            val tout = chiffre.iv + corps
            preferences.edit().putString(cle, Base64.encodeToString(tout, Base64.NO_WRAP)).apply()
        } catch (echec: Exception) {
            // Écrire est un confort : ne pas pouvoir retenir la session coûte
            // une reconnexion, pas un plantage au milieu d'un exercice.
            effacer(cle)
        }
    }

    override fun effacer(cle: String) {
        preferences.edit().remove(cle).apply()
    }
}

/** Un coffre en mémoire, pour les tests. Rien n'en sort du processus. */
public class CoffreEnMemoire : CoffreSecurise {
    private val valeurs = mutableMapOf<String, String>()
    override fun lire(cle: String): String? = valeurs[cle]
    override fun ecrire(cle: String, valeur: String) { valeurs[cle] = valeur }
    override fun effacer(cle: String) { valeurs.remove(cle) }
}
