#if DEBUG

    import Foundation
    import Testing

    @testable import OverlearnKit

    /**
     LES CLOUS DE LA CONNEXION AUTOMATIQUE DE RECETTE.

     Pourquoi ces tests existent, et pourquoi ils comptent plus que la moyenne :
     ce chemin connecte l'application SANS QUE PERSONNE NE TAPE RIEN. Ses gardes
     sont la seule chose qui le sépare d'une porte dérobée, et un garde qu'aucun
     test ne met en défaut n'est pas un garde vérifié — la leçon est écrite dans
     `DeviceFlags`, où un garde avait été retiré au motif que « le supprimer ne
     faisait rougir aucun test ».

     Le fichier entier est sous `#if DEBUG`, comme le code qu'il contrôle : la
     barrière `scripts/check-ios-recette-debug.mjs` l'exige, et elle a raison de
     l'exiger ici aussi — une mention hors `#if DEBUG`, même dans un test, ferait
     mentir la barrière.
     */
    @Suite("Connexion automatique de recette")
    struct RecetteSignInTests {
        private let host = "exemple.supabase.co"

        private func config(host: String = "exemple.supabase.co") throws -> OverlearnConfig {
            OverlearnConfig(
                supabaseURL: try #require(URL(string: "https://\(host)")),
                publishableKey: "sb_publishable_xxx")
        }

        private func environment(
            email: String? = "ios-recette+1@example.com",
            password: String? = "aaaa",
            host: String? = "exemple.supabase.co"
        ) -> [String: String] {
            var out: [String: String] = [:]
            if let email { out[RecetteAutoSignIn.emailVariable] = email }
            if let password { out[RecetteAutoSignIn.passwordVariable] = password }
            if let host { out[RecetteAutoSignIn.hostVariable] = host }
            return out
        }

        @Test("les trois variables cohérentes arment le chemin")
        func arms() throws {
            let result = RecetteAutoSignIn.credentials(
                config: try config(), environment: environment())
            #expect(try result.get() == RecetteCredentials(
                email: "ios-recette+1@example.com", password: "aaaa"))
        }

        /// LE CAS DE TOUS LES LANCEMENTS ORDINAIRES, et il ne doit rien
        /// journaliser : une ligne par lancement noierait le journal.
        @Test("aucune variable : non demandée, et ce n'est pas une anomalie")
        func notRequested() throws {
            let result = RecetteAutoSignIn.credentials(
                config: try config(),
                environment: [:])
            #expect(result == .failure(.notRequested))
        }

        @Test("une variable manquante refuse, au lieu de deviner la troisième")
        func incomplete() throws {
            #expect(
                RecetteAutoSignIn.credentials(
                    config: try config(), environment: environment(password: nil))
                    == .failure(.incomplete))
            #expect(
                RecetteAutoSignIn.credentials(
                    config: try config(), environment: environment(host: nil))
                    == .failure(.incomplete))
            #expect(
                RecetteAutoSignIn.credentials(
                    config: try config(), environment: environment(email: ""))
                    == .failure(.incomplete))
        }

        /**
         LE CLOU QUI PORTE LE PLUS. Même armé, même avec un mot de passe juste,
         ce chemin ne peut pas connecter l'application au compte d'une vraie
         famille : l'adresse doit être celle d'un compte éphémère de recette.
         */
        @Test("une adresse qui n'est pas celle d'un compte éphémère est refusée")
        func foreignAddress() throws {
            for adresse in [
                "parent@exemple.fr",
                // Le bon domaine, mais pas le bon préfixe.
                "quelquun@example.com",
                // Le bon préfixe, mais pas le bon domaine : c'est la forme
                // qu'aurait une adresse réelle qu'on aurait voulu déguiser.
                "ios-recette+1@overlearn.fr",
                // Le préfixe au MILIEU : `hasPrefix` et non `contains`, et ce
                // test est la raison de ce choix.
                "parent+ios-recette+1@example.com",
            ] {
                #expect(
                    RecetteAutoSignIn.credentials(
                        config: try config(), environment: environment(email: adresse))
                        == .failure(.foreignAddress),
                    "« \(adresse) » ne devrait pas armer la connexion automatique")
            }
        }

        @Test("un hôte différent de celui que l'application appelle est refusé")
        func hostMismatch() throws {
            #expect(
                RecetteAutoSignIn.credentials(
                    config: try config(host: "recette.supabase.co"),
                    environment: environment(host: "autre-projet.supabase.co"))
                    == .failure(.hostMismatch))
        }

        /// Un nom d'hôte ne distingue pas la casse : une recette juste ne doit
        /// pas échouer parce qu'une API a rendu « HOST » en majuscules.
        @Test("l'hôte se compare sans la casse")
        func hostCaseInsensitive() throws {
            let result = RecetteAutoSignIn.credentials(
                config: try config(host: "exemple.supabase.co"),
                environment: environment(host: "EXEMPLE.Supabase.CO"))
            #expect((try? result.get()) != nil)
        }

        /// L'adresse est contrôlée AVANT l'hôte : quand les deux sont fautifs,
        /// le motif journalisé doit nommer le plus grave.
        @Test("adresse et hôte fautifs : l'adresse est nommée la première")
        func addressWinsOverHost() throws {
            #expect(
                RecetteAutoSignIn.credentials(
                    config: try config(host: "recette.supabase.co"),
                    environment: environment(
                        email: "parent@exemple.fr", host: "autre-projet.supabase.co"))
                    == .failure(.foreignAddress))
        }

        /// Les motifs partent dans le journal : ils ne doivent porter aucune
        /// valeur, seulement un mot.
        @Test("les motifs de refus ne portent ni adresse, ni hôte, ni mot de passe")
        func reasonsCarryNoValue() {
            for refusal in [
                RecetteAutoSignIn.Refusal.notRequested, .incomplete, .foreignAddress,
                .hostMismatch,
            ] {
                #expect(!refusal.reason.contains("@"))
                #expect(!refusal.reason.contains("."))
                #expect(!refusal.reason.isEmpty)
            }
        }
    }

#endif
