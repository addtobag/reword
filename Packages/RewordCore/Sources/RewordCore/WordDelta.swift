import Foundation

/// How a version's length compares with the owner's text, for the small label on each card
/// ("Same length", "18 fewer words", "1 more word").
public enum WordDelta {
    public static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }

    public static func label(original: String, rewrite: String) -> String {
        let difference = wordCount(rewrite) - wordCount(original)
        switch difference {
        case 0: return "Same length"
        case ..<0: return "\(-difference) fewer \(-difference == 1 ? "word" : "words")"
        default: return "\(difference) more \(difference == 1 ? "word" : "words")"
        }
    }
}
