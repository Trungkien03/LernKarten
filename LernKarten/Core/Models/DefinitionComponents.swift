import Foundation

/// Splits a raw definition such as `"ngân hàng — VD: Er arbeitet in einer Bank."`
/// into the meaning (`"ngân hàng"`) and the example sentence.
struct DefinitionComponents: Equatable {
    static let exampleMarkers = ["— VD:", "- VD:", "VD:"]

    let meaning: String
    let exampleSentence: String?

    init(rawDefinition: String) {
        for marker in Self.exampleMarkers {
            guard let markerRange = rawDefinition.range(of: marker) else { continue }
            let meaningPart = rawDefinition[..<markerRange.lowerBound]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let examplePart = rawDefinition[markerRange.upperBound...]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !meaningPart.isEmpty else { break }
            meaning = meaningPart
            exampleSentence = examplePart.isEmpty ? nil : examplePart
            return
        }
        meaning = rawDefinition.trimmingCharacters(in: .whitespacesAndNewlines)
        exampleSentence = nil
    }
}
