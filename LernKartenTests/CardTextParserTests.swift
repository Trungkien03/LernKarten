import Testing
@testable import LernKarten

struct CardTextParserTests {
    @Test func parsesQuizletTabSeparatedText() {
        let rawText = "der Mann, die Männer\tNgười đàn ông\r\ngut\tTốt, khỏe\n\n"
        let parsedCards = CardTextParser.parse(rawText, separators: .quizletDefault)

        #expect(parsedCards == [
            ParsedCard(term: "der Mann, die Männer", definition: "Người đàn ông"),
            ParsedCard(term: "gut", definition: "Tốt, khỏe"),
        ])
    }

    @Test func splitsOnFirstTermSeparatorOnly() {
        let parsedCards = CardTextParser.parse("Hallo,Xin chào, bạn", termSeparator: ",", cardSeparator: "\n")
        #expect(parsedCards == [ParsedCard(term: "Hallo", definition: "Xin chào, bạn")])
    }

    @Test func supportsCustomSeparators() {
        var separators = CardSeparators()
        separators.termOption = .custom
        separators.customTermSeparator = " - "
        separators.cardOption = .semicolon

        let parsedCards = CardTextParser.parse("eins - một;zwei - hai;", separators: separators)
        #expect(parsedCards.map(\.term) == ["eins", "zwei"])
        #expect(parsedCards.map(\.definition) == ["một", "hai"])
    }

    @Test func exportRoundTripsThroughParser() {
        let cards = [ParsedCard(term: "das Bad, die Bäder", definition: "phòng tắm — VD: Das Bad ist groß.")]
        let exportedText = CardTextExporter.exportText(for: cards, separators: .quizletDefault)
        #expect(CardTextParser.parse(exportedText, separators: .quizletDefault) == cards)
    }
}
