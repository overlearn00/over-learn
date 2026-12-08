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

     3. **L'hôte.** Le script annonce dans `OL_RECETTE_HOST` le projet sur
        lequel il vient de créer le compte, et l'application refuse de s'armer
        si ce n'est pas celui qu'elle est configurée pour appeler.

        CE QUE CE CLOU FAIT, ET CE QU'IL NE FAIT PAS, parce qu'une garantie
        qu'on décrit mal est pire qu'une garantie absente. Il ferme le
        DÉSACCORD : un compte préparé sur le projet X et une application
        compilée pour le projet Y ne se rencontrent pas — sans lui, la
        connexion échouerait sur Y par un refus incompréhensible, ou
        réussirait si Y portait par hasard la même adresse. Il NE SAIT PAS
        reconnaître la Recette : ce dépôt ne nomme aucun projet Supabase
        (`apps/ios/Config/Local.xcconfig` est ignoré par git), et le script
        déduit justement le projet de la configuration de l'application. Les
        deux valeurs viennent donc de la même source, et leur égalité est un
        contrôle de COHÉRENCE, pas un contrôle d'environnement.

        Pour qu'il devienne un vrai contrôle d'environnement, il faudrait que
        le dépôt nomme l'hôte de la Recette dans l'`xcconfig` versionné — la
        valeur est publique, elle voyage déjà dans chaque navigateur. C'est une
        décision d'Ibrahima, pas un détail d'implémentation : elle n'est pas
        prise ici.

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
    }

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

            /// Le motif, en un mot, pour le journal. Ne porte aucune valeur.
            public var reason: String {
                switch self {
                case .notRequested: return "non-demandee"
                case .incomplete: return "variables-incompletes"
                case .foreignAddress: return "adresse-hors-recette"
                case .hostMismatch: return "hote-different"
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
            environment: [String: String] = ProcessInfo.processInfo.environment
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

            // Clou 3 : l'hôte annoncé est celui que l'application appelle.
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
