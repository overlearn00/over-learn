import Foundation

/**
 UN MOT D'UNE PAGE : ce qu'on touche, et ce qu'on surligne.

 `rank` est le rang du mot parmi les VRAIS mots (les blancs ne comptent pas) ;
 `start` est sa position de départ dans la page, et `isWord` dit si ce morceau
 est un mot ou l'espace qui le suit — l'écran réaffiche les blancs tels quels,
 sinon la page se recompose en un seul bloc.
 */
public struct ReadingWord: Sendable, Equatable, Identifiable {
    /// L'ordre du morceau dans la page, blancs compris : c'est une identité
    /// stable pour `ForEach`, et deux mots identiques ne se confondent pas.
    public let index: Int
    /// Le rang parmi les vrais mots, ou `-1` pour un blanc.
    public let rank: Int
    public let text: String
    /**
     LA POSITION DE DÉPART, COMPTÉE EN UTF-16.

     Ce n'est pas un détail d'implémentation : `AVSpeechSynthesizer` annonce le
     mot qu'il va prononcer avec un `NSRange`, donc en UTF-16. Compter en
     caractères Swift décalerait le surlignage dès le premier « œ », le premier
     emoji ou la première lettre accentuée composée — c'est-à-dire tout de suite,
     sur une page française.
     */
    public let start: Int
    public let isWord: Bool
    /**
     CE BLANC EST UNE FIN DE PARAGRAPHE.

     Un texte d'Aïda sépare ses paragraphes par `\n\n`, et une rangée qui passe
     à la ligne ne sait pas lire un retour chariot : posé tel quel, le blanc
     s'étalait sur la fin de la ligne et les deux paragraphes se touchaient
     (« longtemps.Au rayon »), relevé en recette le 2026-12-09 sur le texte de
     démonstration de la Recette. L'écran rend donc ces morceaux comme une
     COUPURE, et non comme du texte.
     */
    public let isBreak: Bool

    public var id: Int { index }
}

/**
 DÉCOUPAGE EN MOTS — la même règle que le web, et c'est volontaire.

 LES ESPACES INSÉCABLES N'EN FONT PAS PARTIE. La typographie française pose une
 fine insécable devant « ? » et à l'intérieur des guillemets (`Typography.swift`,
 posée sur ces pages à la lecture), et couper dessus ferait de la ponctuation un
 mot à part : un mot à toucher, un mot à surligner, un mot à écouter seul.
 « rayon fruits ? » reste donc deux mots, exactement comme dans
 `components/reading-screen.tsx`.

 Le découpage sert à TOUCHER et à SURLIGNER, jamais à compter quoi que ce soit
 qui aurait un sens métier.
 */
public func readingWords(_ body: String) -> [ReadingWord] {
    // Les deux insécables de la typographie française : la fine (U+202F) et
    // l'ordinaire (U+00A0). Tout autre blanc sépare deux mots.
    let keptInsideWords: Set<Character> = ["\u{202F}", "\u{00A0}"]
    let isSeparator: (Character) -> Bool = { character in
        character.isWhitespace && !keptInsideWords.contains(character)
    }

    var words: [ReadingWord] = []
    var index = 0
    var rank = 0
    var start = 0
    var piece = ""
    var pieceIsWord: Bool?

    func flush() {
        guard let isWord = pieceIsWord, !piece.isEmpty else { return }
        words.append(
            ReadingWord(
                index: index, rank: isWord ? rank : -1, text: piece, start: start,
                isWord: isWord, isBreak: !isWord && piece.contains("\n")))
        index += 1
        if isWord { rank += 1 }
        start += piece.utf16.count
        piece = ""
        pieceIsWord = nil
    }

    for character in body {
        let isWord = !isSeparator(character)
        if pieceIsWord != isWord { flush() }
        pieceIsWord = isWord
        piece.append(character)
    }
    flush()
    return words
}
