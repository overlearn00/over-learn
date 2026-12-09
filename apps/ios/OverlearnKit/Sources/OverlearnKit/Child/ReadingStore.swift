import Foundation
import Observation

/**
 LA LECTURE, OBSERVABLE — et elle ne conclut rien non plus.

 Un objet par entrée dans l'onglet « Cours », jeté en sortant : la même règle
 que `ChildStore` (le `force-dynamic` du web porté tel quel), pour que la
 bibliothèque d'hier ne traîne pas sur l'écran de ce matin, et qu'une leçon
 dépubliée dans la journée ne reste pas ouvrable.

 CE QU'IL NE FAIT PAS :
   - il ne découpe aucun texte en pages (`resource_pages` le fait, et le numéro
     de page est enregistré : les trois clients doivent découper pareil) ;
   - il ne compte pas les pages lues (`child_library` les compte, à partir de
     la ressource) ;
   - il ne borne pas les réglages de confort (`set_reading_preferences` le
     fait, ADR 0059) ;
   - il ne décide d'aucun droit d'accès : l'écran lit celui que `ChildStore` a
     déjà demandé, et ne montre jamais de prix à un enfant ;
   - il ne trie ni ne filtre la bibliothèque sur l'appareil : le type et la
     matière partent en arguments.

 CE QU'IL FAIT, et qui est de la présentation : la page affichée, le repli sur
 les défauts quand rien n'est enregistré, et le fait de ne noter une page qu'UNE
 FOIS par visite.
 */
@Observable
@MainActor
public final class ReadingStore {
    /// L'enfant qui lit. Il vient de `child_for_device()`, comme pour
    /// l'entraînement : l'appareil dit QUI, la base dit si elle le rend.
    public let child: ChildProfile

    // -------------------------------------------------------- la bibliothèque
    public private(set) var entries: [LibraryEntry] = []
    /// `nil` veut dire « tout » : textes ET leçons, la liste que la base
    /// compose.
    public private(set) var typeFilter: ResourceType?
    /// `nil` veut dire « toutes les matières ».
    public private(set) var subjectFilter: String?
    /// La bibliothèque a-t-elle été lue au moins une fois ? Tant que non,
    /// l'écran attend au lieu d'annoncer « rien pour ton niveau ».
    public private(set) var libraryWasRead = false

    // -------------------------------------------------------------- le lecteur
    /// La ressource ouverte, ou `nil` : la bibliothèque n'en a pas besoin.
    public private(set) var reading: OpenResource?
    /// Le confort de lecture de cet enfant, tel que la base le garde.
    public private(set) var preferences: ReadingPreferences = .fallback

    /// La clé du dernier refus, jamais son message.
    public private(set) var errorKey: String?
    /**
     LE DERNIER ÉCHEC ÉTAIT UNE PANNE DE RÉSEAU — pas un refus du serveur.

     Séparé d'`errorKey` parce que les deux ne servent pas à la même chose : la
     clé dit ce qu'on affiche, ce drapeau dit s'il est sensé de proposer de
     refaire. Un bouton « Réessayer » sous un refus inviterait à retaper le même
     mur ; sous une panne de réseau, il est la seule chose utile à offrir.
     */
    public private(set) var isOffline = false

    /**
     CE QU'IL Y A À REFAIRE — nommé, et non rejoué tout seul.

     Un écran qui se relance seul devant un réseau coupé vide la batterie et
     n'apprend rien à l'enfant, qui voit un tourniquet revenir sans comprendre.
     Le modèle retient donc QUEL appel a échoué, et attend un geste.

     Pourquoi une énumération plutôt qu'une fermeture gardée de côté : elle se
     LIT dans un test (« c'est bien l'ouverture de cette ressource qui est
     proposée, pas la bibliothèque »), et elle ne capture pas l'état d'un écran
     qui n'existe peut-être plus au moment du geste.

     Posée seulement quand la demande n'est JAMAIS ARRIVÉE. Sous un refus du
     serveur, elle reste nulle : refaire n'y changerait rien.
     */
    public enum Retryable: Sendable, Equatable {
        case library
        case resource(LibraryEntry)
    }

    public private(set) var retryable: Retryable?

    /// Le geste du bouton. UN appel, pas une boucle : s'il échoue encore, le
    /// bouton revient, et c'est l'enfant qui décide.
    public func retry() async {
        guard let retryable else { return }
        switch retryable {
        case .library: await loadLibrary()
        case .resource(let entry): await open(entry)
        }
    }
    public private(set) var isWorking = false
    /// Combien de messages ont été posés, pour que l'écran remonte jusqu'à la
    /// bannière (constats C6 et C7).
    public private(set) var messageTick = 0

    /// Combien de questions de compréhension sont rattachées au texte ouvert.
    /// Zéro pour une leçon, et zéro tant que la lecture n'a pas répondu : le
    /// bouton « Passer aux questions » ne paraît qu'au-dessus de zéro.
    public private(set) var questionCount = 0

    #if DEBUG
        public private(set) var lastDiagnostic: String?
    #endif

    private let gateway: any ChildGateway
    private let locale: OverlearnLocale

    public init(
        gateway: any ChildGateway,
        child: ChildProfile,
        locale: OverlearnLocale = .default
    ) {
        self.gateway = gateway
        self.child = child
        self.locale = locale
    }

    /**
     UNE RESSOURCE OUVERTE : ses pages, et celle qu'on lit.

     Les pages arrivent déjà découpées et déjà traduites. `page` est un numéro
     d'AFFICHAGE, de 1 à `total` — le même numéro que celui enregistré, pour que
     « page 2 sur 3 » désigne le même passage sur les trois clients.
     */
    public struct OpenResource: Sendable, Equatable {
        public let entry: LibraryEntry
        public let pages: [ResourcePage]
        /// Ce que la base dit de l'illustration : un chemin et une description,
        /// ou `nil` — le cas normal, qui n'est pas une erreur.
        public let illustration: ResourceIllustration?
        /// Où en est son chargement. Séparé de `illustration` parce que « la
        /// base en annonce une » et « l'appareil l'a obtenue » sont deux faits
        /// différents, et que l'écran doit pouvoir dire le second sans mentir
        /// sur le premier.
        public var picture: IllustrationState = .none
        public var page: Int
        /// Les pages déjà notées PENDANT CETTE VISITE : on ne réécrit pas la
        /// même page à chaque aller-retour. La base, elle, garde le compte.
        var noted: Set<Int>

        public var total: Int { max(pages.count, 1) }
        public var current: ResourcePage? { pages.indices.contains(page - 1) ? pages[page - 1] : nil }
        public var isFirst: Bool { page <= 1 }
        public var isLast: Bool { page >= total }
    }

    /**
     LES TROIS ÉTATS D'UNE ILLUSTRATION, ET AUCUN QUI MENTE.

     `none` : la base n'en annonce pas, ou sa fiche n'est pas publiée. C'est le
     cas le plus fréquent, et l'écran ne montre rien — sans réserver de place,
     sans cadre vide, sans « image indisponible ».

     `loading` : l'adresse est demandée, les octets arrivent. Le TEXTE EST DÉJÀ
     LISIBLE pendant ce temps : l'image ne retient pas la lecture.

     `shown` : les octets sont là, en mémoire seulement.

     `failed` : le réseau a lâché, ou la signature a été refusée. L'écran
     retombe alors sur le même rendu que `none`, et c'est tout le sens du lot H
     — le texte reste lisible, l'image disparaît. Un échec d'image n'est pas une
     erreur de l'écran et ne pose donc aucune clé de message : un enfant à qui
     l'on dirait « une erreur est survenue » croirait avoir cassé quelque chose.
     */
    public enum IllustrationState: Sendable, Equatable {
        case none
        case loading
        case shown(Data)
        case failed

        /// Vrai quand il y a quelque chose à dessiner. Les trois autres cas se
        /// rendent de la même façon : rien.
        public var bytes: Data? {
            if case .shown(let data) = self { return data }
            return nil
        }
    }

    // -------------------------------------------------------- la bibliothèque

    /**
     OUVRIR L'ONGLET « COURS » : la liste, et le confort de lecture.

     Les deux lectures partent ensemble, et un échec de l'une n'emporte pas
     l'autre — contrairement à l'accueil, où les trois lectures FONT l'écran.
     Ici, un confort de lecture perdu laisse les défauts, et la bibliothèque
     reste lisible : c'est une préférence, pas le contenu.
     */
    public func openLibrary() async {
        async let saved = readPreferences()
        await loadLibrary()
        preferences = await saved
    }

    public func loadLibrary() async {
        let lue = await run {
            self.entries = try await self.gateway.library(
                childId: self.child.id, type: self.typeFilter,
                subjectCode: self.subjectFilter, locale: self.locale)
            self.libraryWasRead = true
        }
        // CE QUI EST DÉJÀ LÀ RESTE LÀ : `entries` n'est affecté qu'en cas de
        // succès, donc une panne de réseau ne vide pas une liste déjà reçue.
        // Elle propose seulement de la redemander.
        retryable = lue ? nil : (isOffline ? .library : nil)
    }

    /// Changer de filtre RELIT la bibliothèque : la base refiltre, l'appareil
    /// ne garde pas une liste entière pour en cacher une partie.
    public func filter(type: ResourceType?, subjectCode: String?) async {
        typeFilter = type
        subjectFilter = subjectCode
        await loadLibrary()
    }

    // -------------------------------------------------------------- le lecteur

    /**
     OUVRIR UNE RESSOURCE, LÀ OÙ L'ENFANT S'ÉTAIT ARRÊTÉ.

     La page de reprise est `last_page`, et elle vient de la base : c'est le web
     qui fait de même (`resourceHref(type, slug, entry.lastPage)`). Un numéro
     gardé sur l'appareil ne suivrait pas l'enfant d'un écran à l'autre, et
     c'est précisément ce que la famille attend d'un compte.

     Le dernier geste est de NOTER la page affichée : elle est lue dès qu'elle
     est à l'écran.
     */
    public func open(_ entry: LibraryEntry) async {
        let opened = await run {
            /*
              UN SEUL APPEL POUR UN ÉCRAN (lot H).

              `resource_detail` rend les pages ET l'illustration. Les demander
              séparément aurait fait deux allers-retours pour un écran, et
              surtout deux occasions de désaccord : les pages d'une version et
              l'image d'une autre, si Aïda publie entre les deux appels.
            */
            let detail = try await self.gateway.resourceDetail(
                type: entry.resourceType, slug: entry.slug, locale: self.locale)
            // Une ressource sans page n'est pas lisible : on le dit, au lieu
            // d'ouvrir un écran vide avec « Page 1 sur 1 ». Une ressource
            // introuvable (`nil`) tombe dans le même cas.
            guard let detail, !detail.pages.isEmpty else {
                throw OverlearnRequestFailure(errorKey: "error.notFound")
            }
            let start = min(max(entry.lastPage, 1), detail.pages.count)
            self.reading = OpenResource(
                entry: entry,
                pages: detail.pages,
                illustration: detail.illustration,
                picture: detail.illustration == nil ? .none : .loading,
                page: start,
                noted: [])
        }
        if opened {
            retryable = nil
            await notePage()
            await countQuestions(for: entry)
            await loadIllustration()
        } else if isOffline {
            // Le texte n'est jamais arrivé : c'est CETTE ressource qu'on
            // propose de redemander, pas la bibliothèque, qui est déjà à
            // l'écran et n'a rien demandé.
            retryable = .resource(entry)
        } else {
            retryable = nil
        }
    }

    /**
     CHARGER L'ILLUSTRATION — APRÈS que le texte est à l'écran, et hors de `run`.

     Hors de `run` pour deux raisons, et chacune se voit à l'usage : `run`
     refuse un second appel pendant qu'un premier travaille
     (`guard !isWorking`), donc une image chargée dedans bloquerait le tourner
     de page ; et `run` pose `errorKey`, c'est-à-dire un message d'erreur en
     travers de l'écran — pour une image qui manque, alors que le texte est là.

     L'échec est donc silencieux, et c'est voulu : il se rend exactement comme
     une absence d'illustration.
     */
    public func loadIllustration() async {
        guard let illustration = reading?.illustration else { return }
        do {
            let bytes = try await gateway.illustrationBytes(path: illustration.path)
            // L'écran a pu changer de ressource pendant le chargement : on ne
            // colle pas l'image d'un texte sur un autre.
            guard reading?.illustration == illustration else { return }
            reading?.picture = .shown(bytes)
        } catch {
            guard reading?.illustration == illustration else { return }
            reading?.picture = .failed
            #if DEBUG
                lastDiagnostic = "illustration non chargée : \(illustration.path)"
            #endif
        }
    }

    /**
     RELIRE LE TEXTE D'UNE QUESTION, DEPUIS LA SÉRIE.

     Le web le fait avec une adresse (`/enfant/lire/texte/<slug>?retour=…`) et
     un écran qui relit le texte par son `slug`. iOS n'a pas d'adresses : il
     retrouve l'entrée DANS LA BIBLIOTHÈQUE DE L'ENFANT, c'est-à-dire dans la
     liste que `child_library` compose déjà — niveau, statut publié et fenêtre
     de publication compris. Refaire ici une lecture par `slug` obligerait à
     réécrire ces trois filtres en Swift, et c'est exactement ce que
     `docs/ios/parite.md` interdit.

     Un texte introuvable (dépublié depuis que la question a été posée, ou d'un
     autre niveau) laisse l'écran de série en place et pose une clé : mieux vaut
     « ce texte n'est plus disponible » qu'un lecteur vide.
     */
    public func openText(slug: String) async {
        var found: LibraryEntry?
        let ok = await run {
            let entries = try await self.gateway.library(
                childId: self.child.id, type: .text, subjectCode: nil, locale: self.locale)
            guard let entry = entries.first(where: { $0.slug == slug }) else {
                throw OverlearnRequestFailure(errorKey: "error.notFound")
            }
            found = entry
        }
        if ok, let found { await open(found) }
    }

    public func closeReader() {
        reading = nil
        questionCount = 0
    }

    /**
     COMBIEN DE QUESTIONS CE TEXTE PORTE — et pourquoi on le demande.

     « Passer aux questions » ne doit paraître que s'il y a des questions :
     un bouton qui ouvrirait une série vide est pire qu'un bouton absent, et
     c'est ce que le web évite en lisant la même liste
     (`listExercises(textId:, types: ['comprehension'])`).

     SEULS LES TEXTES en ont. Une leçon n'a pas encore de questions rattachées,
     c'est voulu, et l'écran ne promet donc rien : on ne demande même pas.

     LA FENÊTRE DE PUBLICATION ET LE NIVEAU SONT POSÉS PAR LA BASE, comme
     partout : cette lecture ne sert qu'à SAVOIR S'IL Y EN A, et la série, elle,
     est construite par `start_attempt_session` puis `practice_session_view` —
     jamais par cette liste.
     */
    private func countQuestions(for entry: LibraryEntry) async {
        guard entry.resourceType == .text else {
            questionCount = 0
            return
        }
        // Un échec laisse le compte à zéro et NE POSE PAS DE REFUS : ne pas
        // savoir s'il y a des questions n'empêche pas de lire la page, et un
        // message d'erreur au bas d'un texte serait du bruit.
        questionCount =
            (try? await gateway.exercises(
                levelCode: entry.levelCode, subjectCode: entry.subjectCode,
                textId: entry.resourceId, types: [.comprehension], locale: locale))?.count ?? 0
    }

    /// Tourner la page. Le numéro est RAMENÉ dans les bornes de la ressource :
    /// c'est un geste d'affichage, et la base refuserait de toute façon une
    /// page hors de la ressource.
    public func goTo(page: Int) async {
        guard var opened = reading else { return }
        let wanted = min(max(page, 1), opened.total)
        guard wanted != opened.page else { return }
        opened.page = wanted
        reading = opened
        await notePage()
    }

    public func nextPage() async {
        guard let opened = reading else { return }
        await goTo(page: opened.page + 1)
    }

    public func previousPage() async {
        guard let opened = reading else { return }
        await goTo(page: opened.page - 1)
    }

    /**
     NOTER LA PAGE AFFICHÉE — une fois par page et par visite.

     L'ÉCHEC EST AVALÉ, et c'est le même raisonnement que sur le web : noter une
     page est un effet de bord de la lecture, pas le but de l'enfant. Une barre
     d'avancement qui ne bouge pas est un petit défaut ; une page de lecture qui
     affiche une erreur au milieu d'un texte est une interruption. L'échec reste
     visible en DEBUG, et la base garde le compte qu'elle a.
     */
    private func notePage() async {
        guard var opened = reading, !opened.noted.contains(opened.page) else { return }
        opened.noted.insert(opened.page)
        reading = opened
        do {
            try await gateway.recordReadingProgress(
                childId: child.id, type: opened.entry.resourceType,
                resourceId: opened.entry.resourceId, page: opened.page, locale: locale)
        } catch {
            #if DEBUG
                OverlearnLog.failure(
                    call: "record_reading_progress", code: nil,
                    message: "avancement de lecture non enregistré")
            #endif
        }
    }

    // ------------------------------------------------------------- le confort

    /**
     RÉGLER LE CONFORT : l'écran suit tout de suite, la base enregistre ensuite.

     L'affichage n'attend pas le réseau — un enfant qui agrandit le texte doit
     le voir grandir. Et comme pour l'avancement, un enregistrement perdu ne
     pose pas d'erreur au milieu d'une lecture : le réglage vaut pour cette
     séance, et la base le reprendra au prochain geste.

     LES BORNES NE SONT PAS TENUES ICI. `set_reading_preferences` ramène un
     nombre hors bornes et refuse une police hors liste ; les crans proposés par
     l'écran sont une COMMODITÉ, pas une règle.
     */
    public func apply(_ next: ReadingPreferences) async {
        preferences = next
        do {
            try await gateway.saveReadingPreferences(childId: child.id, preferences: next)
        } catch {
            #if DEBUG
                OverlearnLog.failure(
                    call: "set_reading_preferences", code: nil,
                    message: "confort de lecture non enregistré")
            #endif
        }
    }

    /// Un cran plus grand, ou le plus grand. Les quatre crans sont ceux du web
    /// (`READING_SIZES`) : le même geste donne la même taille sur les deux.
    public func bigger() async {
        await apply(preferences.with(size: ReadingPreferences.sizes.first { $0 > preferences.size }
            ?? ReadingPreferences.sizes.last ?? preferences.size))
    }

    public func smaller() async {
        await apply(
            preferences.with(
                size: ReadingPreferences.sizes.last { $0 < preferences.size }
                    ?? ReadingPreferences.sizes.first ?? preferences.size))
    }

    /// Le bouton « Police dys » : il BASCULE, et il dit laquelle il propose.
    /// Un bouton qui n'annonce pas son effet se touche une fois, puis plus
    /// jamais.
    public func toggleDysFont() async {
        let next: ReadingFont =
            preferences.font == ReadingPreferences.dysFont
            ? ReadingPreferences.fallback.font : ReadingPreferences.dysFont
        await apply(preferences.with(font: next))
    }

    /**
     LES TROIS AUTRES RÉGLAGES : interligne, espacement des lettres, vitesse.

     Un pas à la fois, dans les bornes que la base tient de toute façon
     (`ReadingComfort`). Des boutons et non un curseur : un curseur se manque au
     doigt, et la charte dys demande des cibles de 44 points — quatre valeurs
     atteignables valent mieux qu'un rail de deux millimètres.
     */
    public func stepLine(_ direction: Double) async {
        await apply(preferences.with(line: nudge(preferences.line, by: direction * ReadingComfort.lineStep, in: ReadingComfort.line)))
    }

    public func stepLetter(_ direction: Double) async {
        await apply(preferences.with(letter: nudge(preferences.letter, by: direction * ReadingComfort.letterStep, in: ReadingComfort.letter)))
    }

    public func stepRate(_ direction: Double) async {
        await apply(preferences.with(rate: nudge(preferences.rate, by: direction * ReadingComfort.rateStep, in: ReadingComfort.rate)))
    }

    public func setRate(_ rate: Double) async {
        await apply(preferences.with(rate: nudge(rate, by: 0, in: ReadingComfort.rate)))
    }

    /// Un cran, arrêté aux bouts. Le bout est un MUR, pas une erreur : un
    /// enfant qui appuie encore ne doit pas voir un message.
    private func nudge(_ value: Double, by step: Double, in bounds: ClosedRange<Double>) -> Double {
        min(max(value + step, bounds.lowerBound), bounds.upperBound)
    }

    /// Lire le confort SEUL, sans bibliothèque ni ressource : c'est ce dont
    /// l'écran de réglages a besoin. Un échec laisse les défauts et ne pose
    /// aucun refus — `readPreferences` dit pourquoi.
    public func loadPreferences() async {
        preferences = await readPreferences()
    }

    private func readPreferences() async -> ReadingPreferences {
        do {
            return try await gateway.readingPreferences(childId: child.id)
        } catch {
            #if DEBUG
                OverlearnLog.failure(
                    call: "children.reading_preferences", code: nil,
                    message: "confort de lecture non lu : on part des défauts")
            #endif
            return .fallback
        }
    }

    // Même forme que `ChildStore.run`, et pour les mêmes raisons.
    @discardableResult
    private func run(_ body: () async throws -> Void) async -> Bool {
        guard !isWorking else { return false }
        isWorking = true
        defer { isWorking = false }
        do {
            try await body()
            errorKey = nil
            isOffline = false
            return true
        } catch let failure as OverlearnRequestFailure {
            errorKey = failure.errorKey
            isOffline = failure.isOffline
            messageTick += 1
            #if DEBUG
                lastDiagnostic = failure.diagnostic
            #endif
            return false
        } catch let failure as OverlearnAuthFailure {
            errorKey = failure.errorKey
            isOffline = false
            messageTick += 1
            return false
        } catch {
            errorKey = OverlearnErrorKeys.generic
            messageTick += 1
            return false
        }
    }
}
