import OverlearnKit
import SwiftUI

/**
 L'AIGUILLAGE, ET LES TROIS SURFACES DE LA FAMILLE.

 Sur le web, `/apres-connexion` est une page sans rendu dont le seul travail est
 de rediriger. Ici, c'est cette vue : elle lit `account_state()` et choisit. La
 LISTE et l'ORDRE des destinations ne sont pas écrits ici — ils sont dans
 `ParentRoute`, testé par `ParentRouteTests`, parce qu'un aiguillage recopié
 dans une vue est un aiguillage qu'on finira par recopier faux.

 Trois surfaces se partagent ensuite l'application, et le passage de l'une à
 l'autre est la vraie matière de la phase I2 :

   « qui joue ? »  --- choisir un profil --->  mode enfant
        |                                           |
        | « espace parent »                         | « sortir du mode enfant »
        v                                           v
   porte du code  ------ code bon ----->  espace parent / retour au choix

 LA PORTE EST AU MILIEU, ET ELLE N'EST PAS CONTOURNABLE PAR LA NAVIGATION :
 `openParentArea()` regarde le drapeau avant de choisir, et le drapeau est le
 même objet que celui qu'écrit l'entrée en mode enfant (ADR 0050). Sans cela,
 l'enfant revient au choix de profil, touche « espace parent » et entre dans la
 fenêtre de trente minutes ouverte par la connexion de son parent.
 */
struct ParentFlowView: View {
    let user: OverlearnUser
    let session: AccountSession
    let translations: TranslationStore
    /// Construite par la composition, pour que la suite XCUITest puisse en
    /// fournir une qui ne parle à personne (voir `Composition`).
    let store: ParentStore
    /// Le modèle du mode enfant, fabriqué quand un profil est choisi.
    let makeChildStore: (ChildProfile, OverlearnLocale) -> ChildStore?
    /// Le modèle de lecture, fabriqué à l'entrée dans l'onglet « Cours ».
    /// Séparé de `makeChildStore` parce que la lecture est une autre surface :
    /// elle n'a pas besoin d'exister pour un enfant qui ne fait que son
    /// exercice du jour.
    let makeReadingStore: (ChildProfile, OverlearnLocale) -> ReadingStore?
    /// Le modèle de la progression, des badges et de l'avatar. Fabriqué AVEC le
    /// mode enfant, et jeté avec lui : l'accueil l'affiche dès son premier
    /// rendu, et aucun badge n'a le droit de survivre à une sortie.
    let makeRewardsStore: (ChildProfile, OverlearnLocale) -> RewardsStore?
    /// Le modèle de l'administration, fabriqué à l'arrivée d'un compte d'équipe.
    let makeStaffStore: () -> StaffStore?

    @Environment(\.colorScheme) private var scheme
    @Environment(\.scenePhase) private var scenePhase
    @State private var surface: Surface = .picker
    /**
     LE MODÈLE DU MODE ENFANT, LE TEMPS DU MODE ENFANT.

     Fabriqué au choix du profil, jeté à la sortie. Pourquoi pas un objet de
     longue vie comme `ParentStore` : rien de ce qu'il tient n'a le droit de
     survivre à une sortie — ni l'exercice du jour, ni une série en cours, ni
     un score. C'est la règle `force-dynamic` du web, et c'est aussi ce qui
     garantit qu'un second enfant qui prend l'appareil ne voit pas la fin de
     série du premier.
     */
    @State private var childStore: ChildStore?
    /// Le modèle des récompenses, né et jeté avec le mode enfant. Gardé ici et
    /// non refabriqué à chaque rendu : un modèle neuf à chaque passage perdrait
    /// ce qui est chargé, et relirait les badges à chaque aller-retour.
    @State private var rewardsStore: RewardsStore?

    /// Où l'on est, et — pour la porte du code — où l'on va ensuite.
    private enum Surface: Equatable {
        case picker
        case childMode
        /**
         LA REPRISE DU MODE ENFANT N'A PAS ABOUTI, ET CE N'EST PAS UN REFUS.

         Correction du défaut D4 de `docs/ios/audit-i4.md`. Cette surface est le
         repli d'un échec qui n'a rien décidé : le profil existe toujours, et
         personne n'a tapé le code. On reste donc DANS le mode enfant, sur un
         écran d'attente qui propose de réessayer — jamais « Qui joue ? », qui
         montrerait à l'enfant les prénoms de sa fratrie (ADR 0076).

         Quelle surface répond à quel échec n'est pas décidé ici mais dans
         `ChildModeResume.destination`, côté trousse, parce que c'est là que
         l'épreuve peut l'atteindre sans simulateur.
         */
        case childResumeWaiting
        case parentArea
        case pinGate(next: Next)

        enum Next: Equatable { case parentArea, picker, otherChild }
    }

    private var translator: Translator { translations.translator }

    var body: some View {
        Group {
            switch store.route {
            case .loading:
                LoadingView(translator: translator, scheme: scheme)
            case .failed(let key):
                RouteFailureView(
                    errorKey: key, diagnostic: store.lastDiagnostic, translator: translator,
                    scheme: scheme
                ) {
                    Task { await store.loadRoute() }
                }
            case .staffNeedsMfa, .admin:
                // UN SEUL CAS POUR LES DEUX : SwiftUI garde alors la même vue,
                // donc le même modèle, quand la session change de niveau.
                StaffFlowView(
                    verifiedRole: store.route.verifiedRole, user: user, session: session,
                    translations: translations, store: store, makeStaffStore: makeStaffStore
                ) {
                    openFamily()
                }
            case .consent:
                ConsentView(store: store, translations: translations)
                    .safeAreaInset(edge: .bottom) { returnToAdministration }
            case .createPin:
                CreatePinView(store: store, translations: translations)
                    .safeAreaInset(edge: .bottom) { returnToAdministration }
            case .firstChild, .childPicker:
                /*
                  LES DEUX ROUTES PARTAGENT LA MÊME SURFACE, ET C'EST LA
                  CORRECTION DU CONSTAT C3.

                  `firstChild` rendait `FirstChildView` SEUL, hors de la
                  machinerie `surface` : ni la porte du code, ni l'espace
                  parent n'étaient atteignables depuis cet écran. Un parent qui
                  venait d'effacer les données de son dernier enfant y
                  retombait et ne pouvait plus atteindre les Réglages, la
                  déconnexion ni la suppression de son compte — il lui fallait
                  recréer un profil fictif pour en sortir.

                  Deux raisons de corriger, et la seconde bloque la mise en
                  ligne :

                    - PARITÉ. Le web rend `/bienvenue/enfant` dans `Shell`
                      avec `signedIn`, donc avec la barre haute, dont le
                      logotype pointe vers `/espace-parent` (`top-bar.tsx`,
                      ligne 59) et dont le menu de compte est présent. Le web
                      laisse sortir ; l'application non.
                    - APP STORE 5.1.1(v). Un compte créé dans l'application
                      doit pouvoir y être supprimé, SANS CONDITION. « Ajoutez
                      d'abord un enfant » est une condition.

                  Partager la surface plutôt qu'ouvrir une seconde porte : il
                  n'y a toujours qu'un seul chemin vers l'espace parent
                  (`openParentArea()`), donc toujours un seul verrou à auditer.
                */
                family
            }
        }
        .task {
            await store.loadRoute()
            await reprendreLeModeEnfant()
        }
        // LA LANGUE DU COMPTE MÈNE L'AFFICHAGE, dès que l'état répond.
        //
        // Ce n'est pas une politesse : la base lit le mot de confirmation de la
        // suppression de compte dans `parents.locale` (OL068). Sans cette
        // ligne, un compte en anglais lisait « saisissez SUPPRIMER » pendant
        // que la base attendait « DELETE » — et le compte ne pouvait PLUS être
        // supprimé, ce que la règle 5.1.1(v) de l'App Store exige (audit du
        // 2026-12-07). Un seul traducteur, une seule langue, pas de divergence
        // possible.
        .task(id: store.account?.locale) {
            guard let locale = store.account?.accountLocale else { return }
            await translations.use(locale)
        }
        /*
          LE DRAPEAU EST RELU AU RETOUR AU PREMIER PLAN, ET PAS SEULEMENT À
          L'ENTRÉE.

          `openParentArea()` le lisait une fois, puis `surface` restait à
          `.parentArea` jusqu'à la relance de l'application. Un espace parent
          laissé à l'écran restait donc ouvert BIEN AU-DELÀ des trente
          minutes — et tout le travail sur la validité du drapeau (quatre
          contrôles, deux horloges, une marque haute) ne servait à rien si la
          vue ne le relisait jamais.

          Le téléphone verrouillé, l'application mise de côté, l'écran éteint :
          tous passent par `.background` puis `.active`. C'est le moment où le
          téléphone a pu changer de mains, donc c'est le moment de redemander.

          CE QUE CELA NE COUVRE PAS, écrit plutôt que découvert : une
          application qui reste au premier plan SANS INTERRUPTION pendant plus
          de trente minutes — verrouillage automatique désactivé — garde sa
          fenêtre ouverte jusqu'au prochain passage en arrière-plan. Fermer ce
          cas demande une minuterie, qui est une autre décision.
        */
        .onChange(of: scenePhase) { _, nouvelle in
            guard nouvelle == .active, surface == .parentArea,
                !store.parentIsUnlocked
            else { return }
            surface = .pinGate(next: .parentArea)
        }
        // CHANGER DE SURFACE EFFACE LES BANNIÈRES (constat C5). Un refus
        // appartient à l'écran du geste ; un succès posé POUR l'écran
        // d'arrivée voyage une fois, et `ParentStore.screenChanged()` est seul
        // à connaître la différence.
        .onChange(of: surface) { _, nouvelle in
            store.screenChanged()
            // Quitter le mode enfant jette son modèle. La PORTE DU CODE n'est
            // pas encore une sortie : tant que le code n'est pas tapé, l'enfant
            // peut annuler, et il doit retrouver son accueil — sans modèle, il
            // tomberait sur l'écran d'attente d'une panne qui n'existe pas.
            // Les deux boutons qui y mènent sont sur l'accueil : aucune série
            // n'est ouverte derrière elle.
            switch nouvelle {
            case .childMode, .pinGate(next: .picker), .pinGate(next: .otherChild):
                break
            case .picker, .childResumeWaiting, .parentArea, .pinGate(next: .parentArea):
                childStore = nil
                rewardsStore = nil
            }
        }
    }

    @ViewBuilder private var family: some View {
        switch surface {
        case .picker:
            if store.childHasTheDevice {
                // La reprise est en train de se décider : « Qui joue ? » ne
                // paraît pas, même un instant, tant qu'un enfant a la main.
                LoadingView(translator: translator, scheme: scheme)
            } else if store.route == .firstChild {
                // Pas encore de profil : le formulaire du premier enfant, avec
                // la sortie vers l'espace parent — derrière le code, comme
                // partout ailleurs.
                FirstChildView(store: store, translations: translations) {
                    openParentArea()
                }
            } else {
                ChildPickerView(store: store, translations: translations) {
                    // Le profil vient d'être RELU par la base : c'est lui qui
                    // nomme l'enfant à l'écran, et c'est lui qui entre dans le
                    // modèle du mode enfant.
                    guard let child = store.activeChild else { return }
                    childStore = makeChildStore(child, translations.translator.locale)
                    rewardsStore = makeRewardsStore(child, translations.translator.locale)
                    surface = .childMode
                } openParentArea: {
                    openParentArea()
                }
            }
        case .childMode:
            if let childStore {
                ChildModeView(
                    store: childStore, translations: translations,
                    exitChildMode: {
                        // Sortir du mode enfant passe par le code : c'est la
                        // règle du produit, et c'est aussi la seule porte qui
                        // referme le marqueur « un enfant a eu la main sur cet
                        // appareil ».
                        surface = .pinGate(next: .picker)
                    },
                    switchChild: {
                        // CHANGER D'ENFANT PASSE PAR LA MÊME PORTE (décision
                        // d'Ibrahima, ADR 0076) : « Qui joue ? » montre la
                        // fratrie, et jouer sous un autre prénom est un geste
                        // d'adulte. Le code est demandé même s'il vient d'être
                        // tapé ; annuler ramène chez l'enfant en cours.
                        surface = .pinGate(next: .otherChild)
                    },
                    makeReadingStore: {
                        makeReadingStore(childStore.child, translations.translator.locale)
                    },
                    rewards: rewardsStore
                ) {
                    // Le profil a disparu depuis que cet appareil l'a choisi
                    // (supprimé ailleurs) : la base répond OL010, et la bonne
                    // suite n'est pas un message d'erreur sur un écran
                    // d'exercices — c'est « qui joue ? », après le code : un
                    // enfant avait la main (ADR 0076).
                    self.childStore = nil
                    self.rewardsStore = nil
                    store.forgetMissingChild()
                    surface = .pinGate(next: .picker)
                }
            } else {
                // La composition n'a pas de passerelle (configuration
                // incomplète) : on le dit au lieu d'afficher un écran vide.
                RouteFailureView(
                    errorKey: OverlearnErrorKeys.generic, diagnostic: nil,
                    translator: translator, scheme: scheme
                ) {
                    surface = .pinGate(next: .picker)
                }
            }
        case .childResumeWaiting:
            ChildResumeWaitingView(
                errorKey: store.errorKey ?? OverlearnErrorKeys.offline,
                translator: translator, scheme: scheme,
                isWorking: store.isWorking,
                retry: { Task { await reprendreLeModeEnfant() } }
            ) {
                /*
                  LA SEULE AUTRE SORTIE EST LE CODE, et c'est EXACTEMENT celle
                  de l'accueil de l'enfant : `.pinGate(next: .picker)`, le même
                  geste pour les mêmes mots (`child.home.exit`). Un code valide
                  efface le marqueur (`verifyPin`), donc « Qui joue ? » devient
                  légitime — un adulte a prouvé qu'il tient le compte.

                  Sans cette sortie, un parent dont le réseau ne revient pas ne
                  pourrait plus atteindre ses réglages ni la suppression de son
                  compte, que la règle 5.1.1(v) de l'App Store exige SANS
                  CONDITION. Elle ne coûte rien à la fermeture de la fuite : la
                  porte demande les quatre chiffres, et c'est tout ce que la
                  fuite contournait.
                */
                surface = .pinGate(next: .picker)
            }
        case .parentArea:
            ParentAreaView(
                user: user, session: session, translations: translations, store: store
            ) {
                // LE VERROU SE REFERME ICI, PAS AU CHOIX DU PROFIL. Sans cet
                // appel, l'enfant qui reçoit le téléphone touche « espace
                // parent » depuis « qui joue ? » et entre sans code, dans la
                // fenêtre de trente minutes du parent (ADR 0050).
                store.leaveParentArea()
                surface = .picker
            }
        case .pinGate(let next):
            PinGateView(
                store: store, session: session, translations: translations,
                switchesChild: next == .otherChild
            ) {
                switch next {
                case .parentArea: surface = .parentArea
                case .picker, .otherChild: surface = .picker
                }
            } cancel: {
                /*
                  ANNULER REVIENT D'OÙ L'ON VENAIT, et c'est une pièce de la
                  correction D4 : depuis l'écran d'attente, `.childMode` sans
                  modèle d'enfant tombait sur `RouteFailureView`, dont le seul
                  bouton mène à « Qui joue ? ». La fuite se serait rouverte par
                  la porte d'à côté.

                  C'est le VERROU qui dit d'où l'on vient, pas le profil actif :
                  celui-ci survit à une sortie par le code, et un parent parti
                  de « Qui joue ? » doit y revenir. Verrou engagé sans profil :
                  la porte n'affiche pas ce bouton.
                */
                if !store.childHasTheDevice {
                    surface = .picker
                } else if childStore == nil {
                    surface = .childResumeWaiting
                } else {
                    surface = .childMode
                }
            }
        }
    }

    /**
     LE MODE ENFANT SURVIT À LA MORT DE L'APPLICATION.

     iOS tue une application passée en arrière-plan dès qu'il a besoin de
     mémoire, sans prévenir et sans que l'enfant ait rien fait d'autre que
     toucher le bouton d'accueil. Au relancement, `surface` repartait de
     `.picker` : l'enfant se retrouvait devant « Qui joue ? » SANS avoir tapé le
     code parental. La sortie du mode enfant n'était plus un code, c'était une
     relance.

     Ce qui est relu : l'identifiant gardé dans le trousseau, et le profil
     redemandé à la base. Ce qui ne l'est jamais : l'espace parent — une
     relecture qui échoue attend, ou mène à la porte du code, jamais au-delà.

     CE QUE CECI NE COUVRE PAS, écrit plutôt que découvert : un enfant qui
     DÉSINSTALLE l'application efface le trousseau avec elle. Il n'y a pas de
     geste moins coûteux que celui-là, et le compte reste protégé par le mot de
     passe du parent à la réinstallation.
     */
    private func reprendreLeModeEnfant() async {
        // Appelée au lancement (depuis `.picker`) ET par le bouton
        // « Réessayer » de l'écran d'attente, qui est le même geste.
        guard surface == .picker || surface == .childResumeWaiting else { return }
        guard store.childHasTheDevice else { return }

        /*
          QUATRE DESTINATIONS, ET UN `switch` EXHAUSTIF.

          Le compilateur tient la liste : ajouter un cas à
          `ChildModeResumeDestination` sans décider de son écran ne compile pas.
          C'est voulu — c'est en traduisant « échec » par « Qui joue ? » sans y
          regarder que le défaut D4 est né.
        */
        let reprise = await store.resumeChildMode()
        switch reprise.destination {
        case .childMode:
            guard let child = store.activeChild,
                let enfant = makeChildStore(child, translations.translator.locale)
            else {
                // Le profil est bien relu mais la composition ne sait pas
                // fabriquer son modèle (passerelle absente). On attend, on ne
                // redescend pas : rien n'autorise à montrer la fratrie.
                surface = .childResumeWaiting
                return
            }
            // Le modèle AVANT la surface : `onChange(of: surface)` jette le
            // modèle dès qu'on quitte le mode enfant, et l'ordre inverse le
            // jetterait au moment même où on y entre.
            childStore = enfant
            rewardsStore = makeRewardsStore(child, translations.translator.locale)
            surface = .childMode
        case .waiting:
            surface = .childResumeWaiting
        case .pinGate:
            // Le profil n'existe plus : le code d'abord, « Qui joue ? » après.
            surface = .pinGate(next: .picker)
        case .picker:
            // Personne ne jouait : « Qui joue ? » est l'écran juste.
            surface = .picker
        }
    }

    /**
     UN MEMBRE D'ÉQUIPE VA À SON ESPACE PARENT — par la même porte que les autres.

     Son second facteur ne remplace pas le code parental : la fenêtre de trente
     minutes est regardée ici comme partout. Un compte d'équipe qui n'a encore ni
     consenti ni choisi de code passe d'abord par ces écrans, et la porte ne se
     pose pas devant eux.
     */
    private func openFamily() {
        store.openFamily()
        switch store.route {
        case .firstChild, .childPicker: openParentArea()
        default: break
        }
    }

    /// Le retour, depuis la mise en route : sans lui, un membre d'équipe qui n'a
    /// jamais eu de famille ici ne pourrait que se déconnecter.
    @ViewBuilder private var returnToAdministration: some View {
        if store.canOpenAdministration {
            Button {
                Task { await store.openAdministration() }
            } label: {
                NavigationLabel(
                    key: "admin.title", icone: "dashboard", translator: translator)
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("lien-administration")
            .padding(OverLearnSpace.pageGutter)
            .frame(maxWidth: OverLearnComponent.formMeasure)
            .frame(maxWidth: .infinity)
            .background(OverLearnTheme.color(OverLearnComponent.bubbleBg, scheme))
        }
    }

    /// LE SEUL CHEMIN VERS L'ESPACE PARENT. Il regarde le drapeau, et le
    /// drapeau seul : un parent qui a tapé son code il y a moins de trente
    /// minutes entre directement, les autres passent par la porte.
    private func openParentArea() {
        surface = store.parentIsUnlocked ? .parentArea : .pinGate(next: .parentArea)
    }
}

/**
 L'ÉCRAN D'ATTENTE DU MODE ENFANT (correction du défaut D4 de l'audit d'I4).

 Il s'affiche quand la relecture du profil n'a pas abouti SANS que la base ait
 rien refusé : délai dépassé, 503, un relais muet. L'enfant jouait il y a une
 minute, personne n'a tapé le code, et le profil existe toujours — descendre à
 « Qui joue ? » lui montrerait les prénoms de sa fratrie et le laisserait jouer
 sous un autre profil (ADR 0076). On attend donc ici.

 LE MOTIF EST CELUI D'I9, PAS UN NOUVEAU : le message est rendu par
 `StatusMessage`, qui sait déjà distinguer une panne de réseau d'un refus et
 porter le bouton « Réessayer » avec sa clé attendue. Rien n'est inventé, et
 aucune clé nouvelle n'est demandée à Aïda pour cet écran.

 PAS DE NOUVELLE TENTATIVE AUTOMATIQUE : c'est un geste, pas une boucle. Un
 écran qui se relance seul devant un réseau coupé vide la batterie et n'apprend
 rien à l'enfant.

 Ce qu'il ne montre pas, et c'est voulu : aucun prénom, aucun niveau. Le profil
 n'a justement pas pu être relu, et le Trousseau n'en garde que l'identifiant.
 */
struct ChildResumeWaitingView: View {
    let errorKey: String
    let translator: Translator
    let scheme: ColorScheme
    let isWorking: Bool
    let retry: () -> Void
    let openParentArea: () -> Void

    var body: some View {
        VStack(spacing: OverLearnSpace.stackMd) {
            // `retry` nul pendant un appel en vol : deux appuis ne lancent pas
            // deux lectures, et le bouton disparaît au lieu de mentir.
            StatusMessage(
                key: errorKey, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur",
                retry: isWorking ? nil : retry)

            // LA SORTIE PASSE PAR LE CODE, et elle porte les mots que l'enfant
            // lit déjà sur son accueil.
            Button(action: openParentArea) {
                Text(translator("child.home.exit"))
            }
            .buttonStyle(SecondaryButtonStyle(scheme: scheme))
            .accessibilityIdentifier("bouton-sortir-du-mode-enfant")
        }
        .padding(OverLearnSpace.pageGutter)
        .frame(maxWidth: OverLearnComponent.formMeasure)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("ecran-attente-mode-enfant")
    }
}

/// `account_state()` n'a pas répondu. On le dit, avec un bouton pour réessayer :
/// un écran vide laisserait croire à un compte cassé alors que c'est le réseau.
struct RouteFailureView: View {
    let errorKey: String
    /// Nul en Release : `OverlearnRequestFailure.diagnostic` n'y est pas rempli.
    let diagnostic: String?
    let translator: Translator
    let scheme: ColorScheme
    let retry: () -> Void

    var body: some View {
        VStack(spacing: OverLearnSpace.stackMd) {
            StatusMessage(
                key: errorKey, tone: .error, translator: translator, scheme: scheme,
                identifier: "message-erreur")
            Button(action: retry) { Text(translator("common.continue")) }
                .buttonStyle(AccentButtonStyle(scheme: scheme))

            // CE QUI A ÉCHOUÉ, POUR LE DÉVELOPPEUR SEULEMENT.
            //
            // « Quelque chose n'a pas fonctionné » ne dit pas QUOI, et c'est
            // juste pour un parent — mais devant la Recette, cela oblige à
            // deviner la cause par élimination. Cette ligne nomme l'appel et
            // le SQLSTATE revenu.
            //
            // Elle ne part JAMAIS en Release : le champ y vaut `nil`, et cette
            // vue est de toute façon compilée sans ce bloc. Elle ne porte ni
            // prénom, ni identifiant, ni message du serveur.
            #if DEBUG
                if let diagnostic {
                    Text(diagnostic)
                        .font(.overlearnBody(OverLearnTypography.textBodySmall))
                        .foregroundStyle(
                            OverLearnTheme.color(.textMuted, scheme))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("diagnostic-echec")
                }
            #endif
        }
        .padding(OverLearnSpace.pageGutter)
        .frame(maxWidth: OverLearnComponent.formMeasure)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("ecran-echec-aiguillage")
    }
}
