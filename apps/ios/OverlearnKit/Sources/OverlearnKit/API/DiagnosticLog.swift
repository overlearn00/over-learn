#if DEBUG

    import Foundation
    import OSLog

    /**
     CE QUI A ÉCHOUÉ, DANS LE JOURNAL DU SYSTÈME — EN DEBUG, ET NULLE PART AILLEURS.

     Dans la nuit du 7 au 8 décembre 2026, l'application s'est arrêtée sur
     « Quelque chose n'a pas fonctionné » devant la Recette, et il a fallu
     deviner la cause par élimination pendant vingt-quatre heures. Trois
     rapports ont affirmé qu'une instrumentation existait. Elle n'existait pas :
     `grep -rn "print(\|os_log\|Logger("` sur tout `apps/ios` ne renvoyait
     **rien**. Ce qui existait était le champ
     `OverlearnRequestFailure.diagnostic`, affiché à l'écran — et il reste
     `nil` sur exactement les chemins qui ont échoué cette nuit-là, donc l'écran
     était muet au moment où il fallait qu'il parle.

     **Pourquoi `Logger` et pas `print`.** Un `print` part sur la sortie
     standard du processus : Xcode la montre quand il est attaché, le journal du
     simulateur ne la voit jamais. `log show` ne trouve donc rien, ce qui est
     très exactement ce qui s'est passé. `Logger` écrit dans le journal unifié,
     qui se relit APRÈS COUP, sans débogueur branché et sans relancer
     l'application :

     ```
     log show --last 10m --predicate 'subsystem == "fr.overlearn.diagnostic"' --info
     ```

     **Ce qui est journalisé, et rien d'autre** : le nom de l'appel, le code
     technique revenu, et le message du serveur. Jamais un prénom, jamais une
     adresse, jamais un jeton, jamais un mot de passe — et jamais un
     identifiant d'enfant ou de compte.

     **Le message du serveur est le seul point à surveiller.** Il est marqué
     `.public` pour être lisible (sans cela `Logger` le remplace par
     `<private>`, et un journal illisible ne sert à rien), et un message de
     Postgres PEUT en théorie contenir une valeur — le nom d'une contrainte
     violée, parfois la valeur fautive. C'est accepté ici parce que ce fichier
     entier disparaît en Release et que la Recette ne porte que des données de
     démonstration. Si un jour ce bloc devait survivre en Release, c'est cette
     ligne-là qu'il faudrait retirer en premier.

     **AJOUT DU 2026-12-08 : LA COUCHE D'AUTHENTIFICATION.** Les deux premières
     catégories ne voyaient que ce qui se passe APRÈS la connexion
     (`ParentGateway`, `ParentStore`). Or la troisième panne de la suppression
     de compte est restée sans explication : la session a été écrite à
     05:18:50, les drapeaux posés à 05:19:39, puis **quatre `SecItemDelete`
     sans `SecItemAdd` à 05:21:43**, et à 05:22:11 l'application a refusé un
     appel faute de jeton. Zéro `-34018` sur la séquence, donc ce n'est pas une
     rechute du défaut d'habilitation du trousseau. Aucune cause n'est avancée
     ici — c'est précisément le point : rien, dans l'application, ne voyait
     cette couche. `session` la voit désormais.

     **CE QUI N'EST JAMAIS JOURNALISÉ PAR `session`** : ni jeton, ni mot de
     passe, ni adresse, ni identifiant de compte. Les valeurs du trousseau sont
     réduites à un NOMBRE D'OCTETS — assez pour distinguer « écrit » de « écrit
     vide », jamais assez pour reconstituer quoi que ce soit.
     */
    enum OverlearnLog {
        /// Sous-système à soi, pour que `log show` n'ait pas à trier le bruit
        /// du système. Ce n'est pas l'identifiant du paquet : on journalise
        /// depuis un paquet Swift, et un sous-système dédié se cherche mieux.
        static let requests = Logger(
            subsystem: "fr.overlearn.diagnostic", category: "requetes")

        /// La vie de la session : connexion, déconnexion, et les trois gestes
        /// du trousseau (écriture, lecture, effacement).
        ///
        /// Catégorie distincte pour que la recette puisse ne lire QUE cette
        /// couche :
        ///
        /// ```
        /// log show --last 10m --info \
        ///   --predicate 'subsystem == "fr.overlearn.diagnostic" AND category == "session"'
        /// ```
        static let sessions = Logger(
            subsystem: "fr.overlearn.diagnostic", category: "session")

        /// Un appel réseau a échoué : quel appel, quel code, quel message.
        ///
        /// `hint` et `details` viennent de PostgREST et sont souvent ce qui
        /// tranche : un `P0002` nu ne dit pas QUELLE requête n'a rendu aucune
        /// ligne, son `details` le dit.
        static func failure(
            call: String, code: String?, message: String?, hint: String? = nil,
            details: String? = nil
        ) {
            requests.error(
                """
                ÉCHEC \(call, privacy: .public) \
                code=\(code ?? "absent", privacy: .public) \
                message=\(message ?? "aucun", privacy: .public) \
                hint=\(hint ?? "aucun", privacy: .public) \
                details=\(details ?? "aucun", privacy: .public)
                """)
        }

        /// Un refus décidé par l'application elle-même, sans appel réseau :
        /// pas de session, pas d'identifiant d'utilisateur, verdict inattendu
        /// d'une fonction. Ces chemins rendaient `diagnostic` nul, donc
        /// l'écran d'échec ne montrait RIEN — ils sont la raison d'être de ce
        /// fichier.
        static func refusal(call: String, reason: String) {
            requests.error(
                "REFUS \(call, privacy: .public) raison=\(reason, privacy: .public)")
        }

        /**
         UN ÉVÉNEMENT DE LA VIE DE LA SESSION.

         `geste` dit quoi (`connexion`, `deconnexion`, `relecture`,
         `trousseau-ecriture`…), `issue` dit comment cela s'est terminé, et
         `detail` porte ce qui tranche sans rien révéler : un nombre d'octets,
         un code d'erreur, « absente » / « presente ».

         Pourquoi une ligne par geste et non un seul message à la fin : la
         séquence de la nuit du 8 décembre ne se lit QUE dans l'ordre des
         gestes — une écriture, puis quatre effacements, puis un appel sans
         jeton. Un résumé aurait perdu l'ordre, et l'ordre est toute
         l'information.
         */
        static func session(geste: String, issue: String, detail: String? = nil) {
            sessions.info(
                """
                \(geste, privacy: .public) \
                issue=\(issue, privacy: .public) \
                detail=\(detail ?? "aucun", privacy: .public)
                """)
        }
    }

#endif
