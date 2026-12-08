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
     */
    enum OverlearnLog {
        /// Sous-système à soi, pour que `log show` n'ait pas à trier le bruit
        /// du système. Ce n'est pas l'identifiant du paquet : on journalise
        /// depuis un paquet Swift, et un sous-système dédié se cherche mieux.
        static let requests = Logger(
            subsystem: "fr.overlearn.diagnostic", category: "requetes")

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
    }

#endif
