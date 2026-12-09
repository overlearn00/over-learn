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
        /// La référence ATTENDUE, telle que l'`Info.plist` la porterait.
        private let attendue = "recette000000000recet"

        private func config(host: String? = nil) throws -> OverlearnConfig {
            OverlearnConfig(
                supabaseURL: try #require(URL(string: "https://\(host ?? "\(attendue).supabase.co")")),
                publishableKey: "sb_publishable_xxx")
        }

        private func environment(
            email: String? = "ios-recette+1@example.com",
            password: String? = "aaaa",
            host: String? = nil,
            hostAbsent: Bool = false
        ) -> [String: String] {
            var out: [String: String] = [:]
            if let email { out[RecetteAutoSignIn.emailVariable] = email }
            if let password { out[RecetteAutoSignIn.passwordVariable] = password }
            if !hostAbsent { out[RecetteAutoSignIn.hostVariable] = host ?? "\(attendue).supabase.co" }
            return out
        }

        /// Le chemin complet, avec l'`Info.plist` qui annonce la bonne
        /// référence. Les cas de refus n'en changent qu'une pièce à la fois.
        private func verdict(
            config configuration: OverlearnConfig,
            environment variables: [String: String],
            ref: String? = "recette000000000recet"
        ) -> Result<RecetteCredentials, RecetteAutoSignIn.Refusal> {
            RecetteAutoSignIn.credentials(
                config: configuration, environment: variables,
                expectedProjectRef: ref ?? "")
        }

        @Test("les trois variables cohérentes arment le chemin")
        func arms() throws {
            let result = verdict(config: try config(), environment: environment())
            #expect(try result.get() == RecetteCredentials(
                email: "ios-recette+1@example.com", password: "aaaa"))
        }

        /// LE CAS DE TOUS LES LANCEMENTS ORDINAIRES, et il ne doit rien
        /// journaliser : une ligne par lancement noierait le journal.
        @Test("aucune variable : non demandée, et ce n'est pas une anomalie")
        func notRequested() throws {
            let result = verdict(config: try config(), environment: [:])
            #expect(result == .failure(.notRequested))
        }

        @Test("une variable manquante refuse, au lieu de deviner la troisième")
        func incomplete() throws {
            #expect(
                verdict(config: try config(), environment: environment(password: nil))
                    == .failure(.incomplete))
            #expect(
                verdict(config: try config(), environment: environment(hostAbsent: true))
                    == .failure(.incomplete))
            #expect(
                verdict(config: try config(), environment: environment(email: ""))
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
                    verdict(config: try config(), environment: environment(email: adresse))
                        == .failure(.foreignAddress),
                    "« \(adresse) » ne devrait pas armer la connexion automatique")
            }
        }

        @Test("un hôte différent de celui que l'application appelle est refusé")
        func hostMismatch() throws {
            #expect(
                verdict(
                    config: try config(),
                    environment: environment(host: "\(attendue).supabase.co.evil.test"))
                    == .failure(.hostMismatch))
        }

        /// Un nom d'hôte ne distingue pas la casse : une recette juste ne doit
        /// pas échouer parce qu'une API a rendu « HOST » en majuscules.
        @Test("l'hôte se compare sans la casse")
        func hostCaseInsensitive() throws {
            let result = verdict(
                config: try config(),
                // L'hôte est écrit EN TOUTES LETTRES, et non fabriqué par une
                // mise en capitales : la barrière « lisibilité dys » refuse
                // `uppercased()` dans le code applicatif, et un test n'a pas
                // besoin d'y échapper pour dire la même chose.
                environment: environment(host: "RECETTE000000000RECET.Supabase.CO"))
            #expect((try? result.get()) != nil)
        }

        /// L'adresse est contrôlée AVANT l'hôte : quand les deux sont fautifs,
        /// le motif journalisé doit nommer le plus grave.
        @Test("adresse et hôte fautifs : l'adresse est nommée la première")
        func addressWinsOverHost() throws {
            #expect(
                verdict(
                    config: try config(),
                    environment: environment(
                        email: "parent@exemple.fr", host: "autre.supabase.co"))
                    == .failure(.foreignAddress))
        }

        /**
         LE CLOU QUI FERME LA PRODUCTION, et qui n'existait pas dans la
         première version.

         Elle comparait l'hôte annoncé par le script à l'hôte configuré — deux
         valeurs tirées de la même source, donc toujours égales. Une
         compilation DEBUG pointée sur la production se serait armée sans rien
         dire. La référence ATTENDUE vient maintenant de l'`Info.plist`, donc
         de l'`xcconfig` versionné, et elle ne se déduit de rien.
         */
        @Test("une application pointée hors du projet de recette est refusée")
        func foreignProject() throws {
            #expect(
                verdict(
                    config: try config(host: "production0000000000.supabase.co"),
                    environment: environment(host: "production0000000000.supabase.co"))
                    == .failure(.foreignProject),
                "une compilation pointée sur un AUTRE projet ne doit jamais s'armer")
        }

        /// Une référence attendue absente REFUSE. L'ignorer rouvrirait la porte
        /// sur toute compilation dont l'`xcconfig` est incomplet, c'est-à-dire
        /// exactement quand on ne sait pas où l'on est.
        @Test("une référence attendue absente ou vide refuse, elle ne s'ignore pas")
        func missingExpectedRef() throws {
            #expect(
                verdict(config: try config(), environment: environment(), ref: nil)
                    == .failure(.foreignProject))
            #expect(
                verdict(config: try config(), environment: environment(), ref: "")
                    == .failure(.foreignProject))
        }

        /// Un hôte qui n'a pas la forme `<ref>.supabase.co` n'est pas un hôte
        /// dont on peut dire qu'il est le bon : on refuse plutôt que de deviner.
        @Test("un hôte qu'on ne sait pas lire est refusé, pas supposé")
        func unreadableHost() throws {
            for hote in ["localhost", "supabase.co", "\(attendue).supabase.co.evil.test"] {
                #expect(
                    verdict(config: try config(host: hote), environment: environment(host: hote))
                        != .success(
                            RecetteCredentials(
                                email: "ios-recette+1@example.com", password: "aaaa")),
                    "« \(hote) » ne devrait pas armer la connexion automatique")
            }
        }

        /**
         LE MOT DE PASSE NE S'IMPRIME PAS, par aucun des chemins d'impression.

         Sans les deux conformités, la description synthétisée par le
         compilateur rendrait le mot de passe en clair — dans la console de
         Xcode, ou dans un journal. Personne ne l'écrirait exprès ; quelqu'un
         l'écrira un jour pour déboguer autre chose.
         */
        @Test("ni description ni debugDescription ne laissent sortir le mot de passe")
        func credentialsNeverPrintTheirPassword() {
            let credentials = RecetteCredentials(
                email: "ios-recette+1@example.com", password: "motdepassetressecret")
            for rendu in [
                String(describing: credentials),
                "\(credentials)",
                String(reflecting: credentials),
                credentials.debugDescription,
            ] {
                #expect(!rendu.contains("motdepassetressecret"), "le mot de passe est sorti")
                #expect(rendu.contains("redacted"))
            }
        }

        /// Les motifs partent dans le journal : ils ne doivent porter aucune
        /// valeur, seulement un mot.
        @Test("les motifs de refus ne portent ni adresse, ni hôte, ni mot de passe")
        func reasonsCarryNoValue() {
            for refusal in [
                RecetteAutoSignIn.Refusal.notRequested, .incomplete, .foreignAddress,
                .hostMismatch, .foreignProject,
            ] {
                #expect(!refusal.reason.contains("@"))
                #expect(!refusal.reason.contains("."))
                #expect(!refusal.reason.isEmpty)
            }
        }
    }

#endif
