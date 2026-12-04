import Foundation

enum AnswerVerdict: Equatable {
    case correct
    /// Only a small typo or missing accents — counted as wrong, but the user may override it.
    case almostCorrect
    case incorrect
}

/// Grades typed answers with Quizlet-like tolerance.
enum AnswerEvaluator {
    static func evaluate(_ userAnswer: String, expected expectedAnswer: String) -> AnswerVerdict {
        let normalizedUserAnswer = normalize(userAnswer)
        guard !normalizedUserAnswer.isEmpty else { return .incorrect }

        let normalizedCandidates = acceptableAnswers(for: expectedAnswer).map(normalize)

        if normalizedCandidates.contains(normalizedUserAnswer) {
            return .correct
        }

        // "Maenner" for "Männer" is a keyboard limitation, not a spelling mistake.
        let transliteratedUserAnswer = transliterateGermanCharacters(normalizedUserAnswer)
        if normalizedCandidates.contains(where: { transliterateGermanCharacters($0) == transliteratedUserAnswer }) {
            return .correct
        }

        let foldedUserAnswer = foldDiacritics(normalizedUserAnswer)
        for candidate in normalizedCandidates {
            if foldDiacritics(candidate) == foldedUserAnswer {
                return .almostCorrect
            }
            let allowedTypoCount = max(1, candidate.count / 8)
            if candidate.count >= 4,
               levenshteinDistance(candidate, normalizedUserAnswer) <= allowedTypoCount {
                return .almostCorrect
            }
        }
        return .incorrect
    }

    /// The full answer plus its alternatives, e.g. `"der Mann, die Männer"` also accepts `"der Mann"`
    /// and `"sehen (er sieht, hat gesehen)"` also accepts `"sehen"`.
    static func acceptableAnswers(for expectedAnswer: String) -> [String] {
        let fullAnswer = expectedAnswer.trimmingCharacters(in: .whitespacesAndNewlines)
        let answerWithoutAnnotations = removingObjectPlaceholders(from: removingBracketedText(from: fullAnswer))
        let alternativeSeparators = CharacterSet(charactersIn: "/;,")
        let alternatives = answerWithoutAnnotations
            .components(separatedBy: alternativeSeparators)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var uniqueAnswers: [String] = []
        for answer in [fullAnswer, answerWithoutAnnotations] + alternatives where !answer.isEmpty {
            if !uniqueAnswers.contains(answer) {
                uniqueAnswers.append(answer)
            }
        }
        return uniqueAnswers
    }

    static func normalize(_ text: String) -> String {
        let trailingPunctuation = CharacterSet(charactersIn: ".!?…,; ")
        return text
            .lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .trimmingCharacters(in: trailingPunctuation)
    }

    static func transliterateGermanCharacters(_ text: String) -> String {
        text.replacingOccurrences(of: "ä", with: "ae")
            .replacingOccurrences(of: "ö", with: "oe")
            .replacingOccurrences(of: "ü", with: "ue")
            .replacingOccurrences(of: "ß", with: "ss")
    }

    static func foldDiacritics(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "ß", with: "ss")
    }

    static func levenshteinDistance(_ source: String, _ target: String) -> Int {
        let sourceCharacters = Array(source)
        let targetCharacters = Array(target)
        guard !sourceCharacters.isEmpty else { return targetCharacters.count }
        guard !targetCharacters.isEmpty else { return sourceCharacters.count }

        var previousRow = Array(0...targetCharacters.count)
        for (sourceIndex, sourceCharacter) in sourceCharacters.enumerated() {
            var currentRow = [sourceIndex + 1]
            for (targetIndex, targetCharacter) in targetCharacters.enumerated() {
                let substitutionCost = sourceCharacter == targetCharacter ? 0 : 1
                currentRow.append(min(
                    previousRow[targetIndex + 1] + 1,
                    currentRow[targetIndex] + 1,
                    previousRow[targetIndex] + substitutionCost
                ))
            }
            previousRow = currentRow
        }
        return previousRow[targetCharacters.count]
    }

    /// `"etwas/jemanden sehen"` → `"sehen"`: the leading placeholders only describe the verb's object.
    private static func removingObjectPlaceholders(from text: String) -> String {
        let placeholderPattern = #"^((etwas|jemanden|jemandem|jemand|etw\.|jdn\.|jdm\.)\s*/?\s*)+(?=\S)"#
        return text.replacingOccurrences(of: placeholderPattern, with: "", options: [.regularExpression, .caseInsensitive])
    }

    private static func removingBracketedText(from text: String) -> String {
        text.replacingOccurrences(of: #"\([^)]*\)|\[[^\]]*\]"#, with: "", options: .regularExpression)
            .components(separatedBy: .whitespaces)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}
