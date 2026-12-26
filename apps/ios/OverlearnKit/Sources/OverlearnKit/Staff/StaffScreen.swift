import Foundation

/// Où en est un écran : ce qui a été lu, ce qui travaille, et son dernier message.
public struct ScreenState: Sendable, Equatable {
    public internal(set) var hasLoaded = false
    public internal(set) var isWorking = false
    public internal(set) var failure: ContentFailure?
    public internal(set) var noticeKey: String?
    /// Les trous de la phrase : « 3 exercices supprimés ».
    public private(set) var noticeVars: MessageVars?
    /// Le geste a eu lieu, et il manque quelque chose.
    public private(set) var isCaution = false
    /// Change à chaque message : l'écran remonte jusqu'à lui.
    public internal(set) var messageTick = 0

    mutating func say(_ key: String, _ vars: MessageVars? = nil, isCaution: Bool = false) {
        noticeKey = key
        noticeVars = vars
        self.isCaution = isCaution
        failure = nil
        messageTick += 1
    }

    mutating func fail(_ error: any Error) {
        noticeKey = nil
        failure = ContentFailure(error)
        messageTick += 1
    }

    /// Un refus de saisie : son message est dans le formulaire.
    mutating func yieldToForm() {
        noticeKey = nil
        failure = nil
        messageTick += 1
    }
}

/// Un écran du lot A3 : une lecture, et des gestes qui la refont.
@MainActor
protocol StaffScreen: AnyObject {
    var state: ScreenState { get set }
    func reread() async throws
    func refused(_ refusal: ContentRefusal)
}

extension StaffScreen {
    func refused(_ refusal: ContentRefusal) {}

    func read() async {
        do {
            try await reread()
            state.failure = nil
            state.hasLoaded = true
        } catch {
            guard !Task.isCancelled, !(error is CancellationError) else { return }
            state.fail(error)
        }
    }

    /// Un geste, puis la relecture. Le geste réussi reste annoncé même si la relecture
    /// échoue : il a eu lieu. Rend vrai quand le geste a réussi.
    @discardableResult
    func work(_ gesture: @MainActor () async throws -> Void) async -> Bool {
        guard !state.isWorking else { return false }
        state.isWorking = true
        defer { state.isWorking = false }
        do {
            try await gesture()
        } catch let refusal as ContentRefusal {
            refused(refusal)
            state.yieldToForm()
            return false
        } catch {
            state.fail(error)
            return false
        }
        do {
            try await reread()
        } catch {
            state.failure = ContentFailure(error)
        }
        return true
    }
}
