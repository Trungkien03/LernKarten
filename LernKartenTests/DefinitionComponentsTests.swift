import Foundation
import Testing
@testable import LernKarten

struct DefinitionComponentsTests {
    @Test func splitsMeaningAndExample() {
        let components = DefinitionComponents(rawDefinition: "Ngân hàng — VD: Er arbeitet in einer Bank.")
        #expect(components.meaning == "Ngân hàng")
        #expect(components.exampleSentence == "Er arbeitet in einer Bank.")
    }

    @Test func keepsDefinitionWithoutExample() {
        let components = DefinitionComponents(rawDefinition: "Tốt, khỏe")
        #expect(components.meaning == "Tốt, khỏe")
        #expect(components.exampleSentence == nil)
    }
}

struct SpeakableTextTests {
    @Test func skipsVietnameseNotesInGermanText() {
        let speakableText = SpeakableText("der Streit (thường dùng số ít)", language: .german)
        #expect(speakableText.speechText == "der Streit")
        #expect(speakableText.words.filter(\.isSpeakable).map(\.text) == ["der", "Streit"])
    }

    @Test func keepsGermanNotesInGermanText() {
        let speakableText = SpeakableText("umziehen (er zieht um, ist umgezogen)", language: .german)
        #expect(speakableText.speechText == "umziehen (er zieht um, ist umgezogen)")
    }

    @Test func recordsSpeechRangesForHighlighting() {
        let speakableText = SpeakableText("das Bad, die Bäder", language: .german)
        let lastWord = speakableText.words.last
        #expect(lastWord?.speechRange == NSRange(location: 13, length: 5))
        #expect(lastWord?.spokenForm == "Bäder")
    }
}
