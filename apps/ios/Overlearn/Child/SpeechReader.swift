import AVFoundation
import Observation
import OverlearnKit
import SwiftUI

/**
 « ÉCOUTER » — ET LA VOIX NE SORT PAS DE L'APPAREIL.

 `AVSpeechSynthesizer` parle avec les voix installées sur le téléphone. Aucun
 fichier audio n'est produit, stocké ni envoyé : la phrase qu'un enfant écoute
 ne part chez personne, et il n'y a donc rien à déclarer, rien à faire
 consentir, rien à supprimer plus tard. C'est la même décision que sur le web
 (`components/reading-screen.tsx`, `SpeechSynthesis`), et c'est elle qui permet
 d'avoir cette fonction du tout dans un produit pour mineurs.

 CONTREPARTIE ASSUMÉE : la qualité dépend de l'appareil, et une voix française
 peut être absente. D'où le repli LISIBLE — vitesse réglable, mot surligné — et
 une phrase explicite quand aucune voix française n'est installée, plutôt qu'un
 bouton muet. Un bouton qui ne fait rien est pire qu'une fonction absente.

 POURQUOI DANS LA CIBLE APPLICATION ET NON DANS `OverlearnKit` : c'est un objet
 de PLATEFORME, comme la vue. Le paquet reste testable sans synthétiseur, et
 Android aura le sien (`TextToSpeech`) sans qu'on prétende partager du code qui
 ne se partage pas.
 */
@Observable
@MainActor
final class SpeechReader {
    /// Ce que la voix est en train de lire, pour que l'écran sache quel bouton
    /// montrer.
    enum Speaking: Equatable {
        case page
        case word(Int)
    }

    private(set) var speaking: Speaking?
    /// Le rang du mot prononcé, pour le surligner. `nil` hors lecture de page.
    private(set) var spokenWord: Int?

    /**
     Y A-T-IL UNE VOIX FRANÇAISE SUR CET APPAREIL ?

     Demandé une fois, au premier affichage : parcourir la liste des voix à
     chaque appui serait du travail pour rien, et la liste ne change pas pendant
     qu'un enfant lit une page.
     */
    let isAvailable: Bool

    private let synthesiser = AVSpeechSynthesizer()
    private let voice: AVSpeechSynthesisVoice?
    private let delegate = SpeechDelegate()

    init(locale: OverlearnLocale = .default) {
        /*
          LA VOIX EST CHOISIE DANS LA LANGUE D'AFFICHAGE, pas dans celle du
          téléphone : un enfant qui lit un texte français sur un appareil réglé
          en anglais doit l'entendre en français, sinon la prononciation est
          méconnaissable et la fonction ne sert à rien.
        */
        let wanted = AVSpeechSynthesisVoice.speechVoices().first {
            $0.language.hasPrefix(locale.rawValue)
        }
        voice = wanted
        isAvailable = wanted != nil
        synthesiser.delegate = delegate
        delegate.owner = self
    }

    /**
     LIRE LA PAGE, en suivant les mots.

     Le découpage employé pour le surlignage est celui de `ReadingWords` — le
     même que le web —, et la position vient du synthétiseur, pas d'un minuteur :
     un mot surligné par estimation se décale au bout de trois phrases.
     */
    func readPage(_ text: String, words: [ReadingWord], rate: Double) {
        guard isAvailable, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        delegate.words = words
        stop()
        speaking = .page
        speak(text, rate: rate)
    }

    /// Lire UN MOT : l'enfant a touché un mot et veut l'entendre.
    func readWord(_ word: ReadingWord, rate: Double) {
        guard isAvailable else { return }
        delegate.words = []
        stop()
        speaking = .word(word.rank)
        speak(word.text, rate: rate)
    }

    func stop() {
        synthesiser.stopSpeaking(at: .immediate)
        speaking = nil
        spokenWord = nil
    }

    private func speak(_ text: String, rate: Double) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = voice
        /*
          LA VITESSE DU RÉGLAGE, RAMENÉE DANS CE QUE L'APPAREIL ACCEPTE.

          Le réglage enregistré est un facteur autour de 1 (web : `utterance.rate
          = preferences.rate`). iOS, lui, veut une valeur entre
          `AVSpeechUtteranceMinimumSpeechRate` et `...Maximum`, centrée sur
          `...Default`. On multiplie donc le défaut par le facteur, et on borne —
          sinon une vitesse de 1,5 est refusée en silence et l'enfant croit que
          son réglage ne fait rien.
        */
        let wanted = AVSpeechUtteranceDefaultSpeechRate * Float(rate)
        utterance.rate = min(
            max(wanted, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
        synthesiser.speak(utterance)
    }

    fileprivate func finished() {
        speaking = nil
        spokenWord = nil
    }

    fileprivate func nowSpeaking(characterIndex: Int) {
        spokenWord = delegate.words.last { $0.start <= characterIndex }?.rank
    }
}

/**
 Le délégué du synthétiseur, à part parce qu'`AVSpeechSynthesizerDelegate` exige
 un `NSObject` : le modèle observable, lui, n'en est pas un.
 */
private final class SpeechDelegate: NSObject, AVSpeechSynthesizerDelegate {
    /// Le modèle est tenu faiblement : il possède le synthétiseur, qui possède
    /// ce délégué. Dans l'autre sens, ce serait un cycle, et le lecteur ne
    /// serait jamais libéré en sortant de l'écran.
    weak var owner: SpeechReader?
    var words: [ReadingWord] = []

    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in owner?.finished() }
    }

    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in owner?.finished() }
    }

    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        let index = characterRange.location
        Task { @MainActor in owner?.nowSpeaking(characterIndex: index) }
    }
}
