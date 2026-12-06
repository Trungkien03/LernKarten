# Trả lời App Review (Guideline 2.1 – Information Needed)

Dán phần **Reply** bên dưới vào Resolution Center (App Store Connect → app → App Review → tin nhắn của Apple → Reply), đính kèm video quay màn hình.
Dán phần **Notes** vào **App Review Information → Notes** của cả trang iOS và trang macOS.

> Gửi sau khi build 2 (đã đổi tên dữ liệu mẫu) đã upload và được chọn cho bản 1.0. Xem ghi chú ở cuối.

---

## Reply

Hello,

Thank you for reviewing LernKarten. Please find the requested information below. A screen recording made on a physical iPhone running the latest iOS is attached. We have also uploaded a new build (1.0 (2)) and selected it for this submission.

**1. Screen recording**
The attached video starts by launching the app and shows the typical flow: browsing the library and folders, opening a study set, studying with Flashcards, Learn, Write, Match and Test, viewing statistics, creating a study set by pasting text, and the Settings screen.
The app has no account registration or login, no user-generated content that is shared with other people, and no paid content.

**2. Purpose and target audience**
LernKarten is a flashcard app for learning vocabulary in any language. Users create their own study sets (a term and its definition on each card) and practise them with five study modes: Flashcards, Learn (multiple choice, then typing), Write (spelling), Match (a timed matching game) and Test. The app tracks progress for every card and shows statistics such as accuracy, study streak and study time.
It is meant for students and self-learners who want a simple, private, ad-free way to memorise words. It is not limited to one language: the content is whatever the user chooses to study. Some German sample study sets are included so a new user can try the study modes right away; users can delete them at any time.

**3. How to access the main features**
No login, demo account or special setup is required.
- Launch the app. The library already contains the sample study sets.
- Tap a study set, then choose Flashcards, Learn, Write, Match or Test.
- Tap the chart button in the toolbar to see statistics.
- To create your own set, tap "+" in the library, choose "Import", paste lines in the form `term<Tab>definition` (for example `der Bahnhof<Tab>train station`) and tap "Import N Cards". A .txt or .csv file can be used instead.
- Settings (gear button on iPhone/iPad, LernKarten > Settings on Mac) contains appearance, language (Vietnamese/English), speech, iCloud sync status and storage management.

**4. External services**
- Apple iCloud (CloudKit private database), used only to sync the user's own study sets and progress between their devices signed in with the same Apple ID. The developer cannot access this data.
- Apple's on-device speech synthesis (AVSpeechSynthesizer) to read terms aloud.
The app uses no third-party SDKs, analytics, advertising, authentication, payment or AI services, and collects no data.

**5. Regional differences**
The app works the same way in all regions. There is no region-specific content or features. The interface is available in Vietnamese and English.

**6. Regulated industry / third-party material**
The app does not operate in a regulated industry. The included sample study sets contain common, basic German words and everyday phrases (greetings, numbers, days of the week, shopping, travel and so on) organized by topic, with Vietnamese or English translations. They are sample data only and can be deleted by the user. The app does not use any third-party brand names, logos or protected content.

**7. In-App Purchase**
The app has no In-App Purchases. It is free with no ads and no subscriptions.

Thank you,
<Họ tên của bạn>

---

## Notes (App Review Information)

LernKarten is a flashcard app for learning vocabulary in any language; users study their own content. No account or login is needed. Sample study sets are preloaded: open one and choose Flashcards, Learn, Write, Match or Test. To create a set: "+" > Import, paste "term<Tab>definition" lines. No user-generated content is shared with others. No In-App Purchases. External services: Apple iCloud (CloudKit private database) for syncing the user's own data, and on-device AVSpeechSynthesizer for pronunciation. No third-party SDKs, analytics or ads. Works the same in all regions; UI in Vietnamese and English.

---

## Ghi chú cho bạn trước khi gửi

- **Build 2:** dữ liệu mẫu đã đổi tên thành "Tiếng Đức theo chủ đề" (35 bài). Build number đã tăng lên 2. Archive và upload bản iOS và bản Mac, sau đó ở mỗi trang phiên bản 1.0 bấm vào build cũ → xoá → **+** → chọn build 2.
- **Mục 6:** câu trả lời chỉ nói những gì có trong app (từ vựng cơ bản theo chủ đề, không dùng tên/logo của bên khác). Đừng ghi là do bạn tự soạn nếu không đúng như vậy.
- **Ảnh chụp:** ảnh App Store hiện tại vẫn hiện tên thư mục cũ "Deutschtrainer" ở thanh bên (iPad, Mac) và màn Thư viện (iPhone). Nếu reviewer hỏi về tên này, chụp lại các ảnh đó từ build 2.
