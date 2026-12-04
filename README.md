# LernKarten

Ứng dụng học từ vựng phong cách Quizlet, viết bằng SwiftUI + SwiftData, chạy native trên **iOS / iPadOS 17+** và **macOS 14+** (một target đa nền tảng).

Lần chạy đầu tiên app tự nạp dữ liệu mẫu: **1.192 thẻ Đức – Việt (Lektion 01–62)** từ `Resources/SampleData/SampleVocabulary.txt`.

## Tính năng

| Chế độ | Mô tả |
| --- | --- |
| Thư mục | Gom học phần vào thư mục, thư mục lồng nhau không giới hạn; tạo / đổi tên / di chuyển / xóa (nội dung được chuyển ra thư mục cha), kéo-thả trên Mac và iPad, vuốt để thao tác nhanh trên iPhone/iPad |
| Sắp xếp thẻ | Chọn nhiều thẻ → di chuyển / sao chép sang học phần khác (hoặc tạo học phần mới để tách bộ), gắn sao, xóa; nhân bản học phần |
| Duyệt (Browse) | Danh sách thẻ, tìm kiếm, lọc theo sao / tiến độ, thêm / sửa / xóa thẻ |
| Thẻ ghi nhớ | Lật 3D, vuốt, trộn thẻ, chỉ thẻ gắn sao, theo dõi "Đã biết / Đang học", phím tắt (Space, ← →, L / ⌘L); **nhớ vị trí** từng học phần (kể cả khi trộn), thống kê đã xem / còn lại / lần trước, đồng bộ qua iCloud |
| Học | Thuật toán thích ứng: trắc nghiệm → tự luận, theo vòng, lưu tiến độ trên từng thẻ |
| Viết chính tả | Gõ đáp án cho từng thẻ, chấm lỗi gõ (ä = ae, ß = ss), "Tôi đã trả lời đúng", viết lại thẻ sai |
| Ghép thẻ | 6 cặp, bấm giờ, phạt +1 giây khi sai, lưu kỷ lục |
| Kiểm tra | Đề trộn Đúng/Sai, Trắc nghiệm, Ghép thẻ, Tự luận; nộp bài và xem lại kết quả |
| Phát âm | Tự nhận diện phần tiếng Đức (bỏ qua ghi chú tiếng Việt), chạm từng từ để nghe, tô sáng từ đang đọc, đọc câu ví dụ, tự động phát âm |
| Nhập / Xuất | Giống Quizlet: dán văn bản hoặc chọn tệp .txt/.csv, chọn ký tự phân tách (Tab / phẩy / tùy chỉnh — dòng mới / chấm phẩy / tùy chỉnh), xem trước; cập nhật học phần đã có bằng *Thêm vào cuối*, *Cập nhật & thêm mới* hoặc *Thay thế toàn bộ*; xuất ra clipboard, Share Sheet hoặc tệp |

## Ngôn ngữ

Giao diện có **Tiếng Việt** (ngôn ngữ gốc) và **English**, quản lý bằng String Catalog `Resources/Localizable.xcstrings` (có số ít / số nhiều cho tiếng Anh). Đổi trong **Cài đặt → Ngôn ngữ** (Theo hệ thống / Tiếng Việt / English): áp dụng ngay, giao diện tải lại tại chỗ, không cần mở lại app. SwiftUI dùng `locale` của môi trường; chuỗi tạo trong code dùng `String(localized: …, bundle: .appLanguage)`. Nội dung thẻ không bị dịch.

Thêm chuỗi mới: viết chuỗi tiếng Việt trong `Text("…")`, `Button("…")`… hoặc `String(localized: "…", bundle: .appLanguage)`, build trong Xcode để chuỗi xuất hiện trong catalog, rồi điền bản tiếng Anh.

## Đồng bộ iCloud

Học phần, tiến độ từng thẻ, thẻ gắn sao và kỷ lục Ghép thẻ đồng bộ giữa iPhone, iPad và Mac qua **SwiftData + CloudKit** (private database `iCloud.com.trungkien.LernKarten`). Các thiết bị chỉ cần đăng nhập cùng Apple ID và bật iCloud; trạng thái hiển thị ở **Cài đặt → Đồng bộ**.

- Model tuân theo yêu cầu CloudKit: mọi thuộc tính có giá trị mặc định, quan hệ là optional, không dùng `unique`.
- Nếu iCloud không khả dụng, app tự chuyển sang lưu cục bộ.
- Bộ từ vựng mẫu được tạo riêng trên mỗi máy mang cùng `sourceIdentifier`; khi đồng bộ, `StudySetDeduplicator` gộp chúng lại và giữ tiến độ cao nhất của từng thẻ.
- Cài đặt (UserDefaults) được lưu riêng trên từng thiết bị.
- **Trước khi phát hành TestFlight/App Store:** mở CloudKit Console → container `iCloud.com.trungkien.LernKarten` → **Deploy Schema Changes** lên Production (bản Debug tự tạo schema ở môi trường Development).

## Design system

- **Spacing** theo lưới 4/8 pt của Human Interface Guidelines (`Core/DesignSystem/Spacing.swift`): `xxSmall 4 · xSmall 8 · small 12 · medium 16 · large 20 · xLarge 24 · xxLarge 32`. Lề màn hình dùng `scenePadding()` để khớp lề hệ thống trên từng thiết bị.
- **Typography** dùng Dynamic Type (`.largeTitle`, `.title2`, `.body`…), kích thước ô dùng `@ScaledMetric`; vùng chạm tối thiểu 44 × 44 pt.
- **Motion** (`AppAnimation`): spring chung cho cả app, câu hỏi trượt vào/ra, phản hồi trượt lên, số đếm `numericText`, lật thẻ 3D, thẻ bay ra khi vuốt, lắc khi chọn sai. Mọi animation tự tắt khi bật *Giảm chuyển động* (Reduce Motion).
- **Responsive**: `NavigationSplitView` hai cột trên iPad / Mac / màn hình lớn của máy gập, một cột trên iPhone; thẻ ghi nhớ chuyển sang bố cục ngang khi chiều cao hẹp; lưới tự giãn số cột; chiều rộng nội dung giới hạn để dễ đọc.

## Haptics

| Sự kiện | Phản hồi |
| --- | --- |
| Trả lời đúng, ghép đúng cặp | `success` |
| Trả lời sai, ghép sai cặp | `error` (kèm hiệu ứng lắc) |
| Gõ gần đúng (sai chính tả nhẹ) | `warning` |
| Lật thẻ | impact mềm |
| Chọn đáp án trong bài kiểm tra, gắn sao, lùi thẻ, "Đang học" | `selection` |
| Vuốt "Đã biết" | `success` |
| Hết vòng Học, xong Ghép thẻ, xong bộ thẻ, điểm kiểm tra ≥ 80% | impact mạnh (ăn mừng) |
| Nhập dữ liệu / sao chép xuất thành công | `success` |

Có thể tắt trong **Cài đặt → Phản hồi**.

## Cài đặt

iOS/iPadOS: nút ⚙︎ ở Thư viện. macOS: menu ứng dụng → Settings (⌘,). Gồm giao diện Sáng/Tối/Hệ thống, hướng trả lời mặc định, mặt trước thẻ, số thẻ mỗi vòng Học, trộn thẻ mặc định, tự động đọc, tốc độ đọc, haptics, thêm lại dữ liệu mẫu, đặt lại toàn bộ tiến độ.

## Cấu trúc thư mục

```
LernKarten/
├── App/                    # Entry point, root NavigationSplitView
├── Core/
│   ├── Models/             # SwiftData models (StudySet, Flashcard) + value types
│   ├── Persistence/        # ModelContainer (CloudKit), sample-data seeder, duplicate merging
│   ├── ImportExport/       # Parser, exporter, importer (strategies), file reading
│   ├── Study/              # AnswerEvaluator, question models & factory
│   ├── Speech/             # Language detection, speakable text, TTS service
│   ├── DesignSystem/       # Spacing, corner radii, motion, haptic events
│   ├── Settings/           # AppSettings (UserDefaults keys & defaults)
│   ├── Services/           # Clipboard
│   └── Extensions/         # Cross-platform View / Color helpers
├── Features/               # One folder per screen: View + @Observable session/view model
│   ├── Library/  StudySetDetail/  Flashcards/  Learn/
│   ├── Write/    Match/           Test/        ImportExport/   Settings/
├── Shared/Components/      # Reusable UI (option buttons, feedback, flow layout…)
└── Resources/              # Assets, sample vocabulary
LernKartenTests/            # Swift Testing unit tests
Config/                     # Entitlements (iCloud, sandbox) and extra iOS Info.plist keys
```

Kiến trúc: **MVVM** — View SwiftUI mỏng, logic nằm trong các lớp `@Observable` (`LearnSession`, `TestSession`, `MatchGame`, `FlashcardDeck`, `ImportViewModel`…) và các service thuần (`CardTextParser`, `AnswerEvaluator`, `QuestionFactory`) có unit test.

## Chạy

Mở `LernKarten.xcodeproj` trong Xcode, chọn scheme **LernKarten**, chọn đích *My Mac* hoặc một iPhone/iPad simulator rồi Run. Muốn chạy trên thiết bị thật: đặt *Team* ở tab Signing & Capabilities.

```bash
xcodebuild -scheme LernKarten -destination 'platform=macOS' test
```

## Định dạng nhập

Mặc định giống Quizlet: mỗi dòng là một thẻ, thuật ngữ và định nghĩa cách nhau bằng Tab. Thêm `— VD: …` vào cuối định nghĩa để kèm câu ví dụ (câu ví dụ được ẩn khi làm câu hỏi để không lộ đáp án).
