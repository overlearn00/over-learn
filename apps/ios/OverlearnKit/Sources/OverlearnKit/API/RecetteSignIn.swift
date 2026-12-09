#if DEBUG

    import Foundation

    /**
     LA CONNEXION AUTOMATIQUE DES RECETTES — EN DEBUG, ET NULLE PART AILLEURS.

     Chemin A de `docs/ios/recette-compte-ephemere.md`, tranché par Ibrahima le
     2026-12-08 : « Ibrahima types nothing anymore ». `scripts/recette-ios.sh`
     crée un compte éphémère, enregistre son consentement, pose son code, lance
     l'application avec trois variables préfixées `SIMCTL_CHILD_`, puis EFFACE
     le compte — même si la recette est interrompue.

     UN CHEMIN DE CONNEXION AUTOMATIQUE EST UNE PORTE DÉROBÉE S'IL S'ÉCHAPPE.
     C'est la raison d'être de ce fichier, et de ses clous. Ce qu'ils valent
     chacun, sans rien exagérer :

     1. **`#if DEBUG`, tout le fichier.** Le type n'existe pas dans un binaire
        Release : il n'y a rien à atteindre, pas même par réflexion. C'est le
        seul clou qui ne dépend d'aucune valeur à l'exécution, et c'est pour
        cela qu'une barrière de CI (`scripts/check-ios-recette-debug.mjs`)
        échoue si une seule mention de ces symboles sort d'un `#if DEBUG`.

     2. **La forme de l'adresse.** Le chemin refuse de s'armer pour toute
        adresse qui n'est pas celle d'un compte éphémère de recette
        (`ios-recette+…@example.com`). C'EST LE CLOU QUI PORTE LE PLUS : même
        armé, même avec un mot de passe juste, ce code ne peut pas connecter
        l'application au compte d'une vraie famille. Le domaine `example.com`
        est réservé par la RFC 2606 et ne reçoit aucun courrier : aucun parent
        n'y a de compte.

     3. **LE PROJET, puis l'hôte.** Deux contrôles, et l'ordre compte.

        D'abord : l'application doit être configurée pour **le projet de
        recette**, dont la référence est VERSIONNÉE
        (`OVERLEARN_RECETTE_PROJECT_REF` dans l'`xcconfig`, lue ici par
        l'`Info.plist`). C'est la valeur ATTENDUE, et elle ne se déduit de rien
        : sans elle, une compilation DEBUG pointée sur la production
        laisserait le script y créer un compte parent avec la clé secrète.

        Ensuite seulement : l'hôte annoncé par le script dans `OL_RECETTE_HOST`
        doit être celui que l'application appelle. Ce second contrôle ferme le
        DÉSACCORD — un compte préparé sur le projet X et une application
        compilée pour le projet Y ne se rencontrent pas.

        LA PREMIÈRE VERSION N'AVAIT QUE LE SECOND, et son commentaire
        expliquait doctement que ce dépôt « ne nomme aucun projet Supabase ».
        C'était faux : `docs/environnements.md` écrit la référence en clair
        depuis le début, en précisant qu'elle n'est pas un secret. Le garde
        comparait donc deux valeurs tirées de la même source, et ne gardait
        rien. Relevé par une relecture neuve le 2026-12-08.

     CE QUI N'EST JAMAIS JOURNALISÉ : ni le mot de passe, ni l'adresse, ni
     l'hôte. Le journal dit « armée », ou le motif du refus en un mot, et rien
     d'autre (`fr.overlearn.diagnostic`, catégorie `session`).
     */
    public struct RecetteCredentials: Sendable, Equatable {
        public let email: String
        public let password: String

        public init(email: String, password: String) {
            self.email = email
            self.password = password
        }

        /**
         RIEN NE S'IMPRIME, JAMAIS.

         Sans ces deux conformités, `print(credentials)` ou `"\(credentials)"`
         rendent la description synthétisée par le compilateur — c'est-à-dire
         **le mot de passe en clair**, dans la console de Xcode ou dans le
         journal. Personne ne l'écrirait exprès ; quelqu'un l'écrira un jour
         pour déboguer autre chose, et le mot de passe sortira sans que la
         ligne ait l'air de parler de lui.

         Les deux, et pas une seule : `String(describing:)` et l'interpolation
         prennent `description`, mais `debugPrint` et `po` dans le débogueur
         prennent `debugDescription`.
         */
        public var description: String { "RecetteCredentials(<redacted>)" }
        public var debugDescription: String { "RecetteCredentials(<redacted>)" }
    }

    extension RecetteCredentials: CustomStringConvertible, CustomDebugStringConvertible {}

    public enum RecetteAutoSignIn {
        /// Les trois variables, posées par `scripts/recette-ios.sh` via
        /// `SIMCTL_CHILD_…`, le mécanisme que la suite de captures emploie déjà.
        public static let emailVariable = "OL_RECETTE_EMAIL"
        public static let passwordVariable = "OL_RECETTE_PASSWORD"
        public static let hostVariable = "OL_RECETTE_HOST"

        /// La forme d'un compte éphémère de recette, et la seule que ce chemin
        /// accepte. `example.com` est réservé par la RFC 2606 : il ne reçoit
        /// rien, donc aucune personne réelle n'y possède de compte.
        public static let addressPrefix = "ios-recette+"
        public static let addressDomain = "@example.com"

        /// La clé de l'`Info.plist` qui porte la référence ATTENDUE du projet
        /// de recette, alimentée par `OVERLEARN_RECETTE_PROJECT_REF`. Publique,
        /// versionnée, et la seule chose qui empêche ce chemin de s'armer
        /// devant la production.
        public static let projectRefKey = "OLRecetteProjectRef"

        /// La référence attendue, telle que l'`Info.plist` la porte. Vide si la
        /// clé manque — et un vide REFUSE, il ne s'ignore pas.
        public static func expectedProjectRef(_ bundle: Bundle = .main) -> String {
            (bundle.object(forInfoDictionaryKey: projectRefKey) as? String) ?? ""
        }

        /**
         LA RÉFÉRENCE DU PROJET SUR LEQUEL L'APPLICATION EST POINTÉE.

         C'est le premier label de l'hôte Supabase : `https://<ref>.supabase.co`.
         Rendue `nil` pour une adresse qui n'a pas cette forme — auquel cas on
         refuse, parce qu'un hôte qu'on ne sait pas lire n'est pas un hôte dont
         on peut dire qu'il est le bon.
         */
        static func projectRef(of url: URL) -> String? {
            guard let host = url.host(), host.hasSuffix(".supabase.co") else { return nil }
            let ref = String(host.dropLast(".supabase.co".count))
            return ref.isEmpty || ref.contains(".") ? nil : ref
        }

        /// Pourquoi le chemin ne s'est pas armé. Rendu plutôt que caché : un
        /// refus muet enverrait Ibrahima chercher une panne de connexion là où
        /// il n'y a qu'une variable mal posée — et la suite en fait ses cas.
        /// `Error` parce que `Result` l'exige de son type d'échec. Ce n'est pas
        /// une erreur qu'on lève : aucun `throw` ne la porte, et le cas le plus
        /// fréquent — `notRequested` — est l'état normal de tout lancement.
        public enum Refusal: Error, Equatable, Sendable {
            /// Aucune variable : le cas ordinaire, une exécution qui n'est pas
            /// une recette. Ce n'est pas une anomalie.
            case notRequested
            /// Une variable manque, ou une valeur est vide.
            case incomplete
            /// L'adresse n'est pas celle d'un compte éphémère de recette.
            case foreignAddress
            /// L'hôte annoncé n'est pas celui que l'application appelle.
            case hostMismatch
            /// L'application n'est pas pointée sur le projet de RECETTE — ou la
            /// référence attendue est absente de l'`Info.plist`, ce qui revient
            /// au même : on ne sait pas devant quel projet on se trouve.
            case foreignProject

            /// Le motif, en un mot, pour le journal. Ne porte aucune valeur.
            public var reason: String {
                switch self {
                case .notRequested: return "non-demandee"
                case .incomplete: return "variables-incompletes"
                case .foreignAddress: return "adresse-hors-recette"
                case .hostMismatch: return "hote-different"
                case .foreignProject: return "projet-hors-recette"
                }
            }
        }

        /**
         Les identifiants à employer, ou le motif du refus.

         `environment` est un paramètre et non une lecture directe pour une
         seule raison : la suite doit pouvoir jouer les quatre refus. Une
         garantie qu'aucun test ne peut mettre en défaut n'est pas une garantie
         vérifiée — c'est la leçon écrite dans `DeviceFlags`.
         */
        public static func credentials(
            config: OverlearnConfig,
            environment: [String: String] = ProcessInfo.processInfo.environment,
            expectedProjectRef: String = RecetteAutoSignIn.expectedProjectRef()
        ) -> Result<RecetteCredentials, Refusal> {
            let email = environment[emailVariable]
            let password = environment[passwordVariable]
            let host = environment[hostVariable]

            // Rien de demandé : le cas de toutes les exécutions ordinaires.
            if email == nil, password == nil, host == nil {
                return .failure(.notRequested)
            }

            guard let email, let password, let host,
                !email.isEmpty, !password.isEmpty, !host.isEmpty
            else {
                return .failure(.incomplete)
            }

            // Clou 2 : la forme de l'adresse. Contrôlée AVANT l'hôte, parce que
            // c'est celui qui porte le plus et qu'un refus doit nommer la cause
            // la plus grave d'abord.
            guard email.hasPrefix(addressPrefix), email.hasSuffix(addressDomain) else {
                return .failure(.foreignAddress)
            }

            // Clou 3a : L'APPLICATION EST-ELLE POINTÉE SUR LA RECETTE ?
            //
            // La référence attendue vient de l'`Info.plist`, donc de
            // l'`xcconfig` VERSIONNÉ : elle ne se déduit ni de l'hôte configuré
            // ni de ce que le script annonce. C'est la seule façon pour ce
            // garde de dire quelque chose — comparer deux valeurs tirées de la
            // même source ne garde rien, et c'est le défaut qu'une relecture
            // neuve a relevé le 2026-12-08.
            //
            // Une référence attendue absente ou vide REFUSE. L'ignorer
            // rouvrirait la porte sur toute compilation dont l'`xcconfig` est
            // incomplet, c'est-à-dire exactement quand on ne sait pas où l'on
            // est.
            guard !expectedProjectRef.isEmpty,
                let configuredRef = projectRef(of: config.supabaseURL),
                configuredRef.caseInsensitiveCompare(expectedProjectRef) == .orderedSame
            else {
                return .failure(.foreignProject)
            }

            // Clou 3b : l'hôte annoncé est celui que l'application appelle.
            // Comparaison sans la casse : un nom d'hôte ne la distingue pas, et
            // un « HOST » rendu en majuscules par une API ne doit pas faire
            // échouer une recette juste.
            guard let configured = config.supabaseURL.host(),
                configured.caseInsensitiveCompare(host) == .orderedSame
            else {
                return .failure(.hostMismatch)
            }

            return .success(RecetteCredentials(email: email, password: password))
        }

        /**
         LE GESTE À POSER AU LANCEMENT, prêt à appeler.

         Rendu sous forme de fermeture pour que l'application n'ait aucun `#if`
         à porter : en Release, `Composition` en met une VIDE, et rien dans
         `RootView` ne distingue les deux cas.

         IL NE S'EXÉCUTE QUE SI LE TROUSSEAU N'A RIEN RENDU. Une session relue
         est une session valide ; la remplacer par une connexion neuve ferait
         tourner un jeton pour rien et masquerait un défaut de relecture — celui
         de la nuit du 8 décembre, précisément.
         */
        @MainActor
        public static func step(config: OverlearnConfig)
            -> @MainActor @Sendable (AccountSession) async -> Void
        {
            switch credentials(config: config) {
            case .failure(let refusal):
                // `notRequested` ne dit rien : ce serait une ligne par
                // lancement, pour l'immense majorité des lancements.
                if refusal != .notRequested {
                    OverlearnLog.session(
                        geste: "recette-connexion-auto", issue: "refusee",
                        detail: refusal.reason)
                }
                return { _ in }

            case .success(let credentials):
                return { session in
                    guard case .signedOut = session.state else {
                        OverlearnLog.session(
                            geste: "recette-connexion-auto", issue: "ignoree",
                            detail: "session-deja-relue")
                        return
                    }
                    OverlearnLog.session(geste: "recette-connexion-auto", issue: "armee")
                    await session.signIn(
                        email: credentials.email, password: credentials.password)
                }
            }
        }
    }

#endif
