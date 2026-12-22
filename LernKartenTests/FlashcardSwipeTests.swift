import Testing
@testable import LernKarten

struct FlashcardSwipeTests {
    @Test func aLongDragTurnsThePage() {
        #expect(FlashcardSwipe(translation: -120, predictedTranslation: -120, cardWidth: 800) == .left)
        #expect(FlashcardSwipe(translation: 120, predictedTranslation: 120, cardWidth: 800) == .right)
    }

    @Test func aShortSlowDragSlidesBack() {
        #expect(FlashcardSwipe(translation: -40, predictedTranslation: -60, cardWidth: 800) == nil)
    }

    @Test func aQuickFlickTurnsThePage() {
        #expect(FlashcardSwipe(translation: -40, predictedTranslation: -500, cardWidth: 800) == .left)
    }

    @Test func aFlickBackTheOtherWayCancels() {
        #expect(FlashcardSwipe(translation: -40, predictedTranslation: 500, cardWidth: 800) == nil)
    }
}
