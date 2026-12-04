import Testing
@testable import LernKarten

struct AnswerEvaluatorTests {
    @Test func acceptsExactAnswerIgnoringCaseAndPunctuation() {
        #expect(AnswerEvaluator.evaluate("guten morgen", expected: "Guten Morgen.") == .correct)
    }

    @Test func acceptsAlternativesAndAnswersWithoutAnnotations() {
        #expect(AnswerEvaluator.evaluate("der Mann", expected: "der Mann, die Männer") == .correct)
        #expect(AnswerEvaluator.evaluate("sehen", expected: "etwas/jemanden sehen (er sieht, hat gesehen)") == .correct)
        #expect(AnswerEvaluator.evaluate("umziehen", expected: "umziehen (er zieht um, ist umgezogen)") == .correct)
    }

    @Test func acceptsGermanTransliteration() {
        #expect(AnswerEvaluator.evaluate("die Maenner", expected: "die Männer") == .correct)
        #expect(AnswerEvaluator.evaluate("strasse", expected: "Straße") == .correct)
    }

    @Test func flagsTyposAsAlmostCorrect() {
        #expect(AnswerEvaluator.evaluate("die Manner", expected: "die Männer") == .almostCorrect)
        #expect(AnswerEvaluator.evaluate("Supermakt", expected: "Supermarkt") == .almostCorrect)
    }

    @Test func rejectsWrongOrEmptyAnswers() {
        #expect(AnswerEvaluator.evaluate("Frau", expected: "der Mann") == .incorrect)
        #expect(AnswerEvaluator.evaluate("   ", expected: "der Mann") == .incorrect)
    }
}
