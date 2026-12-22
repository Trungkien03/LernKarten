# Kiến trúc và kỹ thuật của LernKarten

Tài liệu này giải thích app được dựng như thế nào, dữ liệu chạy qua những đâu, và vì sao chọn cách đó thay vì cách khác. Viết cho người mới mở code lần đầu, hoặc cho chính bạn sau vài tháng quay lại. Tính năng nhìn từ phía người dùng nằm trong [README](README.md).

Nội dung khớp với code ở phiên bản 1.2 (tháng 12/2026).

> **Về các lý do trong tài liệu.** Lý do gắn nhãn **[code]** được ghi trong chú thích của mã nguồn hoặc lịch sử commit. Các lý do còn lại là phân tích rút ra từ cách code đang viết, không phải ghi chép quyết định lúc đầu.

## Mục lục

1. [Tổng quan](#1-tổng-quan)
2. [Công nghệ sử dụng và lý do chọn](#2-công-nghệ-sử-dụng-và-lý-do-chọn)
3. [Kiến trúc](#3-kiến-trúc)
4. [Cấu trúc thư mục](#4-cấu-trúc-thư-mục)
5. [Quản lý trạng thái](#5-quản-lý-trạng-thái)
6. [Mô hình dữ liệu](#6-mô-hình-dữ-liệu)
7. [Luồng khởi động và điều hướng](#7-luồng-khởi-động-và-điều-hướng)
8. [Luồng học](#8-luồng-học)
9. [Ghi tiến độ và thống kê](#9-ghi-tiến-độ-và-thống-kê)
10. [Nhớ phiên học dở](#10-nhớ-phiên-học-dở)
11. [Đồng bộ iCloud và gộp bản trùng](#11-đồng-bộ-icloud-và-gộp-bản-trùng)
12. [Nhập, xuất, sao lưu](#12-nhập-xuất-sao-lưu)
13. [Trang ghi chép](#13-trang-ghi-chép)
14. [Thư viện và kéo thả](#14-thư-viện-và-kéo-thả)
15. [Phát âm](#15-phát-âm)
16. [Đa ngôn ngữ](#16-đa-ngôn-ngữ)
17. [Giao diện, chuyển động, trợ năng](#17-giao-diện-chuyển-động-trợ-năng)
18. [Một codebase cho iPhone, iPad và Mac](#18-một-codebase-cho-iphone-ipad-và-mac)
19. [Concurrency](#19-concurrency)
20. [Hiệu năng](#20-hiệu-năng)
21. [Kiểm thử](#21-kiểm-thử)
22. [Cấu hình build và phát hành](#22-cấu-hình-build-và-phát-hành)
23. [Giới hạn và nợ kỹ thuật](#23-giới-hạn-và-nợ-kỹ-thuật)
24. [Muốn sửa gì thì bắt đầu ở đâu](#24-muốn-sửa-gì-thì-bắt-đầu-ở-đâu)

---

## 1. Tổng quan

LernKarten là app học từ vựng kiểu Quizlet kèm trang ghi chép kiểu Notion. Một target SwiftUI duy nhất chạy trên iPhone, iPad và Mac. App không có server riêng, không có tài khoản và không dùng thư viện bên thứ ba: dữ liệu nằm trên máy và đồng bộ qua iCloud của chính người dùng.

```mermaid
flowchart TB
    subgraph UI["Giao diện (SwiftUI)"]
        App["App/<br/>AppRootView"]
        Features["Features/<br/>mỗi màn một thư mục"]
        Shared["Shared/Components"]
    end
    subgraph State["Trạng thái màn hình (@Observable)"]
        Sessions["FlashcardDeck, LearnSession, WriteSession,<br/>MatchGame, TestSession,<br/>ImportViewModel, PageEditorController"]
    end
    subgraph Core["Core"]
        Logic["Logic thuần<br/>AnswerEvaluator, QuestionFactory,<br/>CardTextParser, PageDocument, StudyStatistics"]
        Models["Model SwiftData"]
        Services["Dịch vụ<br/>SpeechService, StudyResumeStore,<br/>LibraryBackupService"]
    end
    subgraph Storage["Lưu trữ"]
        SQLite[("SwiftData store<br/>trên máy")]
        Files[("Tệp JSON<br/>phiên học dở")]
        Defaults[("UserDefaults<br/>cài đặt")]
        Cloud[("CloudKit<br/>private database")]
    end
    App --> Features
    Features --> Shared
    Features --> Sessions
    Features -- "@Query" --> Models
    Sessions --> Logic
    Sessions --> Models
    Sessions --> Services
    Models --> SQLite
    SQLite <--> Cloud
    Services --> Files
    Features --> Defaults
```

Ba ý quan trọng nhất để đọc phần còn lại:

- **SwiftData là nguồn dữ liệu gốc.** View đọc model trực tiếp, không có lớp repository ở giữa.
- **Mỗi phiên học là một lớp `@Observable`** giữ trạng thái tạm và luật chơi. View chỉ hiển thị và gọi hàm.
- **Quy tắc khó nằm trong kiểu thuần** (chấm đáp án, sinh câu hỏi, sửa khối văn bản), không biết đến giao diện, nên test được mà không cần chạy app.

Quy mô: khoảng 16.500 dòng Swift trong 140 tệp, cùng 107 hàm test.

## 2. Công nghệ sử dụng và lý do chọn

| Công nghệ | Dùng để làm gì | Vì sao chọn | Phương án khác và lý do không dùng |
| --- | --- | --- | --- |
| **SwiftUI** | Toàn bộ giao diện | Một codebase cho ba nền tảng; giao diện tự cập nhật theo dữ liệu; có sẵn Dark Mode, Dynamic Type | UIKit + AppKit: phải viết giao diện hai lần. Mac Catalyst đã tắt (`SUPPORTS_MACCATALYST = NO`) vì app chạy như app Mac thật |
| **SwiftData** | Cơ sở dữ liệu | Khai báo model bằng Swift thuần với `@Model`; `@Query` làm mới view tự động; đồng bộ CloudKit chỉ cần cấu hình | Core Data: nhiều mã khuôn mẫu hơn. SQLite/GRDB, Realm: thêm thư viện và phải tự lo đồng bộ |
| **CloudKit** (private database) | Đồng bộ giữa các máy | Không cần server, không cần đăng ký tài khoản; dữ liệu thuộc iCloud của người dùng | Firebase/Supabase: cần tài khoản, tốn chi phí và phải thu thập dữ liệu |
| **Observation** (`@Observable`) | Trạng thái của từng màn | View chỉ vẽ lại khi đúng thuộc tính nó đọc thay đổi | `ObservableObject` + `@Published`: mọi thay đổi đều làm mới mọi view đang theo dõi |
| **Swift Concurrency** | Trễ, tác vụ nền | `Task` gắn với vòng đời view, huỷ được | Combine: không được import ở đâu trong app |
| **AVFoundation** (`AVSpeechSynthesizer`) | Đọc từ và câu ví dụ | Chạy trên máy, miễn phí, báo được đang đọc tới từ nào | TTS qua mạng: hay hơn nhưng cần Internet, tốn tiền và gửi nội dung thẻ ra ngoài |
| **NaturalLanguage** | Phân biệt tiếng Đức với ghi chú tiếng Việt | Có sẵn, chạy trên máy | Bắt người dùng tự đánh dấu ngôn ngữ từng thẻ |
| **Swift Charts** | Biểu đồ thống kê | Hợp SwiftUI, hỗ trợ sẵn trợ năng | Tự vẽ hoặc thêm thư viện |
| **UIKit / AppKit text view** (TextKit 1) | Ô soạn văn bản của trang ghi chép | Cần bắt phím Return, Backspace, Tab, vị trí con trỏ và định dạng từng đoạn | `TextEditor` của SwiftUI trên iOS 17 không cho kiểm soát tới mức này |
| **CoreTransferable** | Kéo thả trong thư viện | API kéo thả chuẩn của SwiftUI | `NSItemProvider`: dài dòng hơn |
| **String Catalog** | Bốn ngôn ngữ giao diện | Một tệp cho mọi bản dịch, Xcode tự thu thập key | Nhiều tệp `.strings` rời |
| **Swift Testing** | Unit test | Test có tham số, cú pháp `#expect` gọn | XCTest vẫn dùng được nhưng dài hơn |
| **OSLog** | Ghi lỗi lưu trữ và âm thanh | Xem được trong Console, lọc theo category | `print` không có mức độ và category |

**Vì sao tối thiểu là iOS 17 và macOS 14?** SwiftData và Observation chỉ có từ hai phiên bản này. Đổi lại, máy chạy iOS 16 trở xuống không cài được. API mới hơn được bọc bằng `#available`, ví dụ `pageSheetSizing()` chỉ dùng `presentationSizing` từ iOS 18.

**Vì sao không dùng thư viện ngoài?** Những gì app cần đều có trong SDK. Không có dependency nghĩa là không phải theo dõi cập nhật, không lo bên thứ ba thu thập dữ liệu, và khai báo quyền riêng tư đơn giản: `PrivacyInfo.xcprivacy` chỉ khai việc đọc `UserDefaults`.

## 3. Kiến trúc

### 3.1. Kiểu kiến trúc

App đi theo hướng **MVVM rút gọn, chia theo tính năng**. Nói chính xác hơn, đây là kiểu "Model–View" của SwiftUI, chỉ thêm view model ở nơi thật sự có trạng thái phức tạp.

```mermaid
flowchart LR
    V["View<br/>struct SwiftUI"] -- "gọi hàm" --> S["Session / ViewModel<br/>@MainActor @Observable class"]
    S -- "thuộc tính đổi,<br/>view vẽ lại" --> V
    S -- "hỏi" --> L["Logic thuần<br/>enum / struct"]
    S -- "ghi" --> M["@Model<br/>SwiftData"]
    M -- "@Query / @Bindable" --> V
```

| Lớp | Được làm | Không nên làm |
| --- | --- | --- |
| **View** | Bố cục, chuyển động, phím tắt, rung, đọc to, gọi hàm của session | Tự chấm đáp án, tự đổi mức ghi nhớ của thẻ |
| **Session / ViewModel** | Thứ tự câu hỏi, pha hiện tại, điểm, lưu phiên dở | Biết màu sắc, animation, bố cục |
| **Logic thuần** | Tính toán từ đầu vào ra kết quả | Phụ thuộc view hay session. Phần lớn cũng không đụng tới database |
| **Model** | Lưu dữ liệu và thuộc tính suy ra từ chính nó | Biết màn hình nào đang mở |

### 3.2. Vì sao không đặt ViewModel cho mọi màn

Các màn danh sách như `LibraryView`, `StudySetDetailView`, `StatisticsView` dùng thẳng `@Query` và `@Bindable`. Với SwiftData, `@Query` đã là một nguồn dữ liệu tự cập nhật. Đặt thêm ViewModel ở giữa sẽ phải tự đồng bộ lại đúng những gì SwiftData đang làm.

Ngược lại, một phiên học có hàng đợi câu hỏi, pha trả lời, điểm và luật chuyển câu. Để những thứ này trong `@State` của view sẽ rất rối và không test được, nên chúng nằm trong session.

### 3.3. Vì sao không dùng VIPER, Clean Architecture hay TCA

- **VIPER / Clean Architecture** cần protocol, use case và repository cho mỗi màn. App do ít người phát triển và chỉ có một nguồn dữ liệu, nên lợi ích thay thế từng tầng không bù được số tệp tăng thêm.
- **TCA** (The Composable Architecture) mạnh về test và luồng một chiều, nhưng là thư viện ngoài, và model SwiftData là class có thể đổi tại chỗ nên không hợp với state dạng giá trị của TCA.

**Cái giá phải trả:** view gắn chặt với SwiftData. Nếu sau này đổi sang cơ sở dữ liệu khác, phải sửa cả những màn đang dùng `@Query`.

### 3.4. Các mẫu thiết kế trong code

| Mẫu | Ở đâu | Tác dụng |
| --- | --- | --- |
| Máy trạng thái bằng `enum` | `LearnPhase`, `WriteSession.Phase`, `MatchGame.Phase` | Không thể rơi vào trạng thái vô lý như "đang trả lời" và "đã xong" cùng lúc |
| Enum có giá trị kèm theo | `LearnQuestion`, `TestItem`, `SidebarItem`, `StudySource.Kind` | Trình biên dịch buộc xử lý đủ mọi trường hợp |
| Factory | `QuestionFactory`, `ModelContainerFactory` | Gom cách tạo câu hỏi và database về một chỗ |
| Strategy bằng enum | `ImportStrategy`: thêm, cập nhật, thay toàn bộ | Thêm cách nhập mới mà không đụng phần đọc văn bản |
| Namespace bằng `enum` không có case | `AnswerEvaluator`, `LibraryOrganizer`, `StudyResumeStore` | Nhóm hàm tĩnh, không thể tạo đối tượng nhầm |
| Delegate | `BlockTextViewDelegate` | Text view của UIKit/AppKit báo sự kiện mà không biết controller cụ thể |
| Coordinator | `BlockTextCoordinator` | Phần dùng chung giữa iOS và macOS của ô soạn văn bản |
| Nhóm closure truyền xuống | `LibraryActions` | Dòng nằm sâu trong cây thư mục gọi được hành động mà không cần sheet riêng |
| Singleton | `SpeechService.shared`, `LanguageController.shared` | Chỉ có một giọng đọc và một ngôn ngữ giao diện trong cả app |
| Snapshot | `Snapshot` trong từng session | Lưu và dựng lại phiên dở |

## 4. Cấu trúc thư mục

```
LernKarten/
├── App/                  Điểm khởi động, màn gốc, lệnh trên menu
├── Core/                 Dùng chung, không thuộc riêng màn nào
│   ├── Models/           Model SwiftData + kiểu giá trị (RichText, PageDocument…)
│   ├── Persistence/      Container, sao lưu, phiên dở, gộp trùng, sắp xếp thư viện
│   ├── Study/            Chấm đáp án, sinh câu hỏi, ghi tiến độ, thống kê
│   ├── Speech/           Nhận diện ngôn ngữ và đọc to
│   ├── ImportExport/     Đọc/ghi văn bản, tạo thẻ từ trang
│   ├── Services/         Clipboard, trạng thái iCloud, dung lượng
│   ├── DesignSystem/     Khoảng cách, animation, rung
│   ├── Settings/         Khoá cài đặt, ngôn ngữ
│   └── Extensions/       Khác biệt nhỏ giữa iOS và macOS
├── Features/             Mỗi tính năng một thư mục: view + session của nó
├── Shared/Components/    Thành phần giao diện dùng ở nhiều tính năng
└── Resources/            Asset, bản dịch, privacy manifest, dữ liệu mẫu cho Debug
```

**Vì sao chia theo tính năng (`Features/Learn/`) chứ không theo loại (`Views/`, `ViewModels/`)?** Sửa chế độ Học thì chỉ mở một thư mục: `LearnView`, `LearnSession`, `LearnOptions` và `LearnOptionsSheet` nằm cạnh nhau. Chia theo loại sẽ rải bốn tệp đó ra nhiều nơi.

Quy tắc đặt tệp:

- Chỉ một tính năng dùng: để trong thư mục của tính năng đó.
- Từ hai tính năng dùng và là giao diện: `Shared/Components/`.
- Không phải giao diện và dùng chung: `Core/`.

Hướng phụ thuộc mong muốn là `App → Features → Shared → Core`. Đây chỉ là **quy ước**: tất cả nằm trong một module nên trình biên dịch không chặn. Hiện có vài chỗ đi ngược, chẳng hạn `Core/Study` dùng `StudyMode` ở `Features/StudySetDetail`, và `Core/Settings` dùng `LearnOptions`, `TestConfiguration` ở `Features`. Muốn tách module bằng Swift Package thì phải chuyển các kiểu này vào `Core` trước.

Project dùng thư mục đồng bộ với hệ thống tệp của Xcode 16 (`objectVersion 77`). Thêm tệp vào thư mục là Xcode tự nhận, tệp `project.pbxproj` không đổi nên ít xung đột khi merge.

## 5. Quản lý trạng thái

### 5.1. Bảng chọn công cụ

| Loại trạng thái | Công cụ | Ví dụ |
| --- | --- | --- |
| Tạm thời của một view | `@State` | Sheet đang mở, ô đang chọn |
| Trạng thái và luật của một màn | Lớp `@Observable` giữ trong `@State` | `LearnSession`, `PageEditorController` |
| Dữ liệu lâu dài, dạng danh sách | `@Query` | Học phần trong thư viện, thẻ gắn sao |
| Sửa trực tiếp một model | `@Bindable` | `StudySetDetailView`, tiêu đề trong `PageEditorView` |
| Nhận và sửa giá trị của view cha | `@Binding` | `selection` của `LibraryView` |
| Cài đặt của người dùng | `@AppStorage` | Giao diện sáng/tối, rung |
| Trạng thái chỉ sống trong một cử chỉ | `@GestureState` | `isDragging` trong `FlashcardPager` |
| Con trỏ bàn phím | `@FocusState` | Tiêu đề trang, ô trong bảng |
| Giá trị của hệ thống hoặc view cha | `@Environment` | `modelContext`, `scenePhase`, `horizontalSizeClass` |
| Hành động của cửa sổ đang dùng | `@FocusedValue` | ⌘L đọc từ của màn đang mở |
| Phiên dở giữa hai lần mở app | Tệp JSON qua `StudyResumeStore` | Vòng Học thứ 3, còn 4 thẻ |

### 5.2. Vì sao là `@Observable`

Với `ObservableObject`, gõ một chữ vào `writtenAnswer` sẽ báo cho mọi view đang theo dõi session. Với `@Observable`, SwiftUI ghi nhận từng view đã đọc thuộc tính nào và chỉ làm mới view đó. Màn học có thanh tiến độ, thẻ câu hỏi và ô nhập cùng nhìn vào một session, nên khác biệt này đáng kể.

Mọi session đều có `@MainActor`. Chúng đọc và ghi model của `mainContext`, vốn chỉ an toàn trên main thread.

Phần lớn thuộc tính là `private(set)`: view đọc được nhưng muốn đổi phải gọi hàm như `selectOption(at:)`. Nhờ đó mọi đường thay đổi đều đi qua luật của session.

Trong `PageEditorController`, những thứ không ảnh hưởng giao diện (tác vụ lưu, text view đang dùng) được đánh dấu `@ObservationIgnored` để không gây vẽ lại.

### 5.3. Session chỉ được tạo một lần

Đây là bài học lớn nhất của dự án. **[code]** Trước đây session được tạo trong `init` của view. SwiftUI chạy lại `init` mỗi lần màn cha vẽ lại, nên xảy ra vòng lặp:

```mermaid
flowchart LR
    A["Màn cha vẽ lại"] --> B["init của FlashcardsView<br/>tạo FlashcardDeck mới"]
    B --> C["FlashcardDeck ghi<br/>vị trí đang học vào StudySet"]
    C --> D["StudySet thay đổi"]
    D --> A
```

Trên macOS, vòng lặp layout này làm app crash (sửa ở commit `f6e1d7a`). Cách sửa là `CreatedOnAppear` trong `StudyModeDestination`: tạo session đúng một lần khi màn hình xuất hiện, giữ trong `@State`, rồi truyền vào view.

**Quy tắc rút ra:** không tạo đối tượng có tác dụng phụ trong `init` của view. `PageEditorView` cũng tạo controller trong `onAppear` vì lý do này.

### 5.4. Cài đặt

`AppSettings` và `StudyModeSettings` gom mọi khoá `UserDefaults` và giá trị mặc định về một chỗ, có hai cách đọc:

- View dùng `@AppStorage(AppSettings.Keys.…)` để tự cập nhật khi cài đặt đổi.
- Session đọc thuộc tính tĩnh, ví dụ `StudyModeSettings.learnOptions`. Giá trị ngoài phạm vi cho phép tự quay về mặc định.

Phiên mới lấy giá trị từ Cài đặt. Tuỳ chọn đổi trong lúc học chỉ áp dụng cho phiên đó.

## 6. Mô hình dữ liệu

### 6.1. Sơ đồ

```mermaid
erDiagram
    StudyFolder ||--o{ StudyFolder : "parent / subfolders"
    StudyFolder ||--o{ StudySet : "studySets"
    StudyFolder ||--o{ NotePage : "pages"
    StudySet ||--o{ Flashcard : "cards (cascade)"
    StudySet ||--o{ NotePage : "linkedPages"
    NotePage ||--o{ NotePage : "childPages (cascade)"

    StudyFolder {
        String name
        String contentKindRawValue
        String sourceIdentifier
    }
    StudySet {
        String title
        Double bestMatchDuration
        Int flashcardLastPosition
        Int flashcardShuffleSeed
        String sourceIdentifier
    }
    Flashcard {
        String term
        String definition
        Int position
        Bool isStarred
        Int learnStageRawValue
        Int correctStreak
        Date lastStudiedAt
    }
    NotePage {
        String title
        String icon
        Data contentData
        String searchText
        Double position
    }
    StudyActivityLog {
        Date day
        String modeRawValue
        Int answerCount
        Double studySeconds
    }
```

`StudyActivityLog` không nối với model nào: mỗi dòng là tổng hoạt động của một ngày trong một chế độ.

### 6.2. Các quyết định trong model

- **Thuộc tính nào cũng có giá trị mặc định, quan hệ nào cũng optional.** [code] CloudKit bắt buộc như vậy. Vì `cards` là optional, code dùng `cardList` và `orderedCards` thay vì đọc `cards` trực tiếp.
- **Enum lưu dưới dạng raw value** (`learnStageRawValue`), kèm thuộc tính tính toán `learnStage`. Giá trị lạ từ phiên bản mới hơn quay về mặc định thay vì làm hỏng bản ghi.
- **Thứ tự thẻ là số `position`.** Quan hệ của SwiftData không giữ thứ tự, nên phải tự lưu.
- **Tiến độ nằm ngay trên `Flashcard`.** Thẻ chuyển sang học phần khác thì tiến độ đi theo, và không cần bảng phụ. Đổi lại, một thẻ có nhiều trường.
- **Xoá học phần xoá luôn thẻ (`cascade`), xoá thư mục thì không (`nullify`).** `LibraryOrganizer.deleteFolder` còn chuyển nội dung lên thư mục cha trước khi xoá, để người dùng không mất dữ liệu. Muốn xoá cả nội dung phải chọn riêng `deleteFolderAndContents`.
- **Thư mục học phần và thư mục trang dùng chung `StudyFolder`**, phân biệt bằng `contentKindRawValue`. Giá trị rỗng là thư mục học phần, nên thư mục tạo trước khi có trang ghi chép không cần chuyển đổi. [code]
- **Câu ví dụ nằm trong `definition`** sau dấu `— VD:`, được `DefinitionComponents` tách ra khi hiển thị. Nhờ vậy định dạng nhập xuất vẫn là hai cột đơn giản. Phần `meaning` không chứa câu ví dụ, vì câu ví dụ thường lộ đáp án. [code]

### 6.3. Tạo container

`ModelContainerFactory.makeContainer` thử theo thứ tự:

1. SwiftData + CloudKit private database.
2. Nếu CloudKit lỗi (ví dụ bản build chưa ký), dùng store chỉ trên máy và ghi log.
3. Nếu store trên máy cũng lỗi, `fatalError`: không có database thì app không làm được gì.

Test, SwiftUI preview và chế độ chụp ảnh dùng store trong bộ nhớ (`inMemory: true`), không bao giờ đụng dữ liệu thật.

### 6.4. Khi nào dữ liệu được ghi xuống đĩa

App chủ yếu dựa vào **autosave** của `mainContext`. `save()` chỉ được gọi rõ ràng khi cần ngay:

- Trước khi mở chế độ học (`StudySource.savePendingChanges`). [code] Thẻ mới tạo chỉ có ID tạm, ID này đổi sau lần lưu đầu, trong khi phiên dở cần ID ổn định.
- Sau khi gộp bản trùng, dọn dẹp dung lượng, sao lưu và khôi phục.

## 7. Luồng khởi động và điều hướng

### 7.1. Khởi động

```mermaid
sequenceDiagram
    participant iOS as Hệ thống
    participant App as LernKartenApp
    participant F as ModelContainerFactory
    participant Root as AppRootView
    participant D as StudySetDeduplicator

    iOS->>App: mở app
    App->>F: makeContainer()
    F-->>App: ModelContainer (CloudKit hoặc cục bộ)
    App->>Root: hiện cửa sổ, gắn ngôn ngữ và giao diện sáng/tối
    App->>App: ProgressMigration.migrateIfNeeded (chỉ một lần)
    Root->>D: mergeDuplicates()
    Root->>Root: iPad/Mac: mở học phần gần nhất
```

`ProgressMigration` sửa tiến độ của các phiên bản cũ, khi chưa phải chế độ nào cũng cập nhật mức ghi nhớ. Cờ `didMigrateCardProgress.v2` bảo đảm nó chỉ chạy một lần.

App Store build khởi động với **thư viện trống**. Dữ liệu mẫu chỉ tự nạp trong chế độ chụp ảnh của bản Debug.

### 7.2. Điều hướng

```mermaid
flowchart TB
    Tab["TabView"] --> S1["NavigationSplitView: Học phần"]
    Tab --> S2["NavigationSplitView: Trang"]
    S1 --> L["LibraryView (sidebar)"]
    S1 --> D["StudySetDetailView hoặc ReviewListView"]
    D --> M["StudyModeDestination"]
    M --> F["Thẻ ghi nhớ"] & H["Học"] & W["Viết"] & G["Ghép thẻ"] & T["Kiểm tra"]
    S2 --> PL["PagesLibraryView (sidebar)"]
    S2 --> PE["PageEditorView"]
    PE -- "mở học phần liên kết" --> D
```

- **`NavigationSplitView`** hiện hai cột trên iPad và Mac, tự gộp thành một chồng màn hình trên iPhone. Không phải viết hai kiểu điều hướng.
- **Mỗi tab giữ lựa chọn riêng** (`selection`, `pageSelection`), nên chuyển tab không mất chỗ đang xem.
- **`SidebarItem`** là enum `review` / `studySet` / `page`. Đích đến là dữ liệu, không phải chuỗi đường dẫn.
- **`.id(persistentModelID)`** ở cột chi tiết buộc tạo màn mới khi đổi học phần. Thiếu dòng này, ô tìm kiếm và chế độ chọn của học phần trước sẽ còn lại ở học phần sau.
- Trên iPhone, thanh tab ẩn trong màn chi tiết để không che bàn phím và nút học (`CompactTabBarHider`). [code]

## 8. Luồng học

### 8.1. Đường đi chung

```mermaid
sequenceDiagram
    actor U as Người dùng
    participant D as StudySetDetailView
    participant R as StudyModeDestination
    participant S as Session
    participant V as View của chế độ
    participant C as Flashcard

    U->>D: chọn chế độ
    D->>D: savePendingChanges (thẻ có ID cố định)
    D->>R: mode + StudySource
    R->>S: tạo một lần, nạp phiên dở nếu có
    R->>V: truyền session
    U->>V: trả lời
    V->>S: selectOption / submitAnswer
    S->>C: recordAnswer(isCorrect, mode)
    S-->>V: phase = showingFeedback
    V->>U: màu, rung, đọc to
    S->>S: lưu phiên dở
```

**`StudySource`** là lớp trừu tượng cho "bộ thẻ đang học": một học phần, hoặc danh sách Ôn tập gồm mọi thẻ gắn sao. Cả năm chế độ nhận `StudySource`, nên Ôn tập dùng được cả năm mà không viết thêm chế độ nào. Ôn tập đọc cờ `isStarred` sẵn có, nên cũng không cần thêm bảng.

**`StudyDirection`** quyết định mặt nào là câu hỏi, mặt nào là đáp án. Mọi chế độ có hỏi đáp dùng chung, trừ Thẻ ghi nhớ (dùng `FlashcardFrontSide`) và Ghép thẻ (hiện cả hai mặt).

### 8.2. Thẻ ghi nhớ — `FlashcardDeck`

- **Thứ tự trộn bằng seed.** Thay vì lưu danh sách hàng nghìn ID, app chỉ lưu một số `flashcardShuffleSeed`. Cùng seed cho cùng thứ tự, nên học tiếp đúng chỗ, kể cả trên máy khác. App dùng `SeededRandomNumberGenerator` (SplitMix64) vì bộ sinh ngẫu nhiên của hệ thống không nhận seed.
- **Vị trí được nhớ trên `StudySet`** nên đồng bộ qua iCloud. Riêng Ôn tập nhớ trong `UserDefaults` của từng máy. `FlashcardMemory` che khác biệt này.
- Lượt học chỉ gồm thẻ gắn sao hoặc thẻ "đang học" không ghi đè vị trí của cả bộ.

**Hiệu ứng lật trang — `FlashcardPager`:**

- Chỉ dựng tối đa ba thẻ: trước, hiện tại, sau. Bộ 1.000 thẻ vẫn nhẹ.
- Mỗi thẻ được nhận diện bằng ID, nên khi sang thẻ sau, thẻ cũ thật sự trượt ra và thẻ mới trượt vào, thay vì đổi chữ tại chỗ.
- `FlashcardSwipe` quyết định thả tay thì có lật không: kéo quá 90 pt hoặc 25% bề rộng (lấy số nhỏ hơn), hoặc hất nhanh. Đây là kiểu thuần nên có test riêng.
- Hướng kéo được chốt ngay lúc bắt đầu, để cuộn nội dung dọc không làm thẻ lệch ngang. [code]
- Trên Mac dùng `highPriorityGesture`, vì các từ trên thẻ là nút bấm và sẽ nuốt mất thao tác kéo. [code]
- Khi bật theo dõi tiến độ, kéo phải là "đã thuộc", kéo trái là "đang học". Thẻ bay ra 1,6 lần bề rộng vì thẻ nghiêng có góc nhô ra xa hơn.

### 8.3. Học — `LearnSession`

```mermaid
stateDiagram-v2
    [*] --> answering
    answering --> showingFeedback: trả lời
    showingFeedback --> answering: còn thẻ trong vòng
    showingFeedback --> roundSummary: hết vòng, còn thẻ chưa thuộc
    showingFeedback --> completed: thuộc hết
    roundSummary --> answering: vòng tiếp theo
    completed --> [*]
```

- Mỗi vòng lấy một nhóm nhỏ (mặc định 7 thẻ). Thẻ đang học dở được ưu tiên trước thẻ mới. [code]
- Thẻ chưa học được hỏi trắc nghiệm. Đúng thì lên "đang học" và lần sau phải tự gõ. Gõ đúng thì "đã thuộc". Nhận ra dễ hơn nhớ lại, nên độ khó tăng dần.
- Thẻ sai quay lại cuối hàng đợi của **cùng vòng**.
- Trả lời đúng thì tự sang câu sau 1 giây, bằng `.task(id: session.feedback)`. Rời màn hoặc đổi câu thì tác vụ tự huỷ.

### 8.4. Viết chính tả — `WriteSession`

Đi hết bộ thẻ, cuối vòng cho làm lại các thẻ sai. Việc chấm nằm ở `AnswerEvaluator`:

```mermaid
flowchart TD
    A["Câu trả lời"] --> N["Bỏ hoa/thường, khoảng trắng thừa,<br/>dấu câu ở hai đầu"]
    N --> E{"Trùng một đáp án<br/>chấp nhận được?"}
    E -- "có" --> OK["correct"]
    E -- "không" --> T{"Trùng khi đổi<br/>ä→ae, ö→oe, ü→ue, ß→ss?"}
    T -- "có" --> OK
    T -- "không" --> F{"Chỉ thiếu dấu, hoặc sai<br/>tối đa max(1, độ dài/8) ký tự?"}
    F -- "có" --> AL["almostCorrect"]
    F -- "không" --> NO["incorrect"]
```

- Đáp án chấp nhận được gồm bản đầy đủ, bản bỏ phần trong ngoặc, và từng phần tách bởi `/`, `;`, `,`. Ví dụ `"sehen (er sieht, hat gesehen)"` chấp nhận `"sehen"`.
- `Maenner` cho `Männer` là **đúng**, vì đó là giới hạn bàn phím chứ không phải lỗi chính tả. [code]
- Khoảng cách Levenshtein đếm số ký tự phải sửa, chỉ áp dụng cho đáp án từ 4 ký tự: với từ quá ngắn, sai một chữ có thể đã thành từ khác.
- `almostCorrect` mặc định tính là sai nhưng hiện nút "Tôi đã đúng". Có thể đổi thành đúng luôn trong Cài đặt.

### 8.5. Ghép thẻ — `MatchGame`

- Mỗi ván mặc định 6 cặp, lấy thẻ **chưa chơi** trước, nên chơi nhiều ván sẽ đi hết bộ. Danh sách thẻ đã chơi được nhớ lại.
- Sai cộng 1 giây (tắt được). Kỷ lục lưu ở `bestMatchDuration`.
- Đồng hồ là `TimelineView(.periodic)` tính từ `startDate`. Session không có timer nào phải nhớ huỷ, và thời gian không bị trôi.
- Ghép sai chỉ tăng số lần sai, không hạ mức ghi nhớ, vì có thể do chạm nhầm. [code] Ghép đúng cũng không bao giờ đưa thẻ lên "đã thuộc".

### 8.6. Kiểm tra — `TestSession`

- Chia đều số câu cho các dạng đang bật, rồi `QuestionFactory` sinh câu hỏi. Đáp án nhiễu lấy từ các thẻ khác trong bộ và không trùng nhau.
- Nhóm ghép cặp tối đa 5 thẻ. Nhóm chỉ có một thẻ được đổi thành trắc nghiệm.
- Cả đề sinh từ **một seed**. Khi mở lại chỉ cần seed, cấu hình và danh sách thẻ là dựng lại đúng đề cũ, sau đó gắn lại câu trả lời **theo vị trí câu**, vì ID câu hỏi được tạo mới mỗi lần dựng.
- Tiến độ chỉ ghi lên thẻ khi **nộp bài**. Câu bỏ trống tính là sai.
- Nếu một thẻ trong đề đã bị xoá, đề không dựng lại được và bắt đầu đề mới.

## 9. Ghi tiến độ và thống kê

### 9.1. Một cửa ghi điểm

Mọi chế độ đều gọi `Flashcard.recordAnswer(isCorrect:in:updatesStage:)` trong `StudyProgress.swift`:

```mermaid
flowchart LR
    A["recordAnswer"] --> B["Số đúng / sai,<br/>chuỗi đúng liên tiếp"]
    A --> C["Số câu theo chế độ"]
    A --> D["Lần học đầu / gần nhất"]
    A --> E["Mức ghi nhớ"]
    A --> F["StudyActivityLog<br/>của hôm nay"]
```

Luật mức ghi nhớ:

```mermaid
stateDiagram-v2
    direction LR
    notStudied: Chưa học
    learning: Đang học
    mastered: Đã thuộc
    notStudied --> learning: trả lời hoặc lật thẻ
    learning --> mastered: đúng 2 lần liên tiếp
    mastered --> learning: trả lời sai
```

Hai ngoại lệ: chế độ **Học** tự quản lý mức theo luật riêng (`updatesStage: false`), và **Ghép thẻ** như đã nói ở 8.5.

**Vì sao không dùng thuật toán lặp lại ngắt quãng như SM-2 của Anki?** App đi theo mô hình của Quizlet: học đến khi thuộc rồi kiểm tra, không có lịch ôn theo ngày. Luật "đúng hai lần" dễ hiểu và dễ giải thích trên giao diện. Dữ liệu cho lịch ôn (chuỗi đúng, lần học gần nhất, số lần sai) đã có sẵn trên thẻ nếu sau này muốn thêm.

### 9.2. Thống kê

- `StudyStatistics` nhận thẻ và log, trả về toàn bộ số liệu. Nó nhận `now` và `calendar` từ ngoài, nên test chuỗi ngày học không phụ thuộc hôm nay là ngày nào.
- Chuỗi ngày vẫn giữ nếu hôm qua có học và hôm nay chưa: ngày chưa kết thúc thì chưa mất chuỗi. [code]
- `.tracksStudyTime(for:)` đo thời gian, dừng khi app xuống nền, bỏ qua phiên dưới 3 giây và tính tối đa 45 phút mỗi lần mở, để màn hình mở qua đêm không làm sai biểu đồ. [code]
- Log gom theo **ngày và chế độ** thay vì từng câu trả lời: ít bản ghi, đồng bộ nhẹ. Đổi lại không xem được theo giờ.

## 10. Nhớ phiên học dở

Có hai nơi lưu:

| Dữ liệu | Nơi lưu | Đồng bộ? |
| --- | --- | --- |
| Vị trí và thứ tự Thẻ ghi nhớ của học phần | Trường trên `StudySet` | Có |
| Vòng Học, Viết, Ghép thẻ, Kiểm tra | Tệp `Application Support/StudyResume/<chế độ>-<nguồn>.json` | Không |

**Vì sao tách ra?** Vị trí thẻ chỉ là hai con số và học tiếp trên máy khác rất hữu ích. Snapshot của Học hay Kiểm tra lớn hơn, đổi sau mỗi câu, và nếu đưa lên CloudKit thì phải thêm vào schema (đã deploy thì không xoá được) cùng nhiều lượt đồng bộ.

**`StableID`** biến `PersistentIdentifier` thành chuỗi ngắn: mã hoá JSON với khoá đã sắp xếp, rồi băm FNV-1a 64-bit. Không dùng `hashValue` của Swift vì giá trị này đổi mỗi lần chạy app.

Khi nạp lại, thẻ đã bị xoá được bỏ qua (trừ Kiểm tra). Snapshot không đọc được thì bắt đầu phiên mới, không báo lỗi. Ô chế độ học hiện "Tiếp tục…" nhờ `StudyModeResumeSummary`.

## 11. Đồng bộ iCloud và gộp bản trùng

### 11.1. Luồng đồng bộ

```mermaid
sequenceDiagram
    participant A as iPhone
    participant CK as CloudKit (iCloud của người dùng)
    participant B as Mac

    A->>A: ghi vào store trên máy
    A->>CK: SwiftData tự đẩy lên
    CK-->>B: silent push
    B->>CK: tải thay đổi
    B->>B: NSPersistentStoreRemoteChange
    B->>B: mergeDuplicates(), @Query vẽ lại
```

App luôn đọc ghi trên máy trước, nên **dùng được khi không có mạng**. Phần truyền dữ liệu do SwiftData lo, app không gọi API CloudKit nào để đồng bộ. `CKContainer` chỉ dùng trong `ICloudSyncStatus` để hiện trạng thái tài khoản trong Cài đặt.

Cấu hình cần có: entitlement iCloud + push, `UIBackgroundModes: remote-notification` trên iOS để được đánh thức, và quyền mạng ra ngoài trong sandbox của macOS.

### 11.2. Vì sao cần gộp trùng

CloudKit không hỗ trợ ràng buộc `unique`. Nếu cùng một bộ từ có sẵn được tạo trên hai máy trước khi chúng đồng bộ, iCloud giữ cả hai. `StudySetDeduplicator` xử lý, chạy khi app mở, khi quay lại app, khi số học phần thay đổi, và khi có thay đổi từ xa.

Nguyên tắc quan trọng nhất: **mọi máy phải tự chọn cùng một bản để giữ**, không cần trao đổi với nhau. Nếu mỗi máy giữ một bản và xoá bản kia thì cả hai cùng mất. [code] Vì vậy luật chọn chỉ dựa vào dữ liệu đã đồng bộ: cũ nhất trước, rồi đến số thẻ, rồi tên.

- Chỉ gộp bộ có `sourceIdentifier`, tức là bộ đi kèm app. **Học phần người dùng tự tạo không bao giờ bị gộp**, kể cả khi trùng tên.
- Tiến độ lấy mức cao hơn của từng thẻ. Bộ đếm dùng `max` chứ không cộng, để gộp lại nhiều lần không làm số tăng mãi.
- Thẻ chỉ có ở bản trùng được chuyển sang bản giữ lại.
- iCloud có thể đưa học phần về trước khi đủ thẻ, nên chỉ gộp khi đã đủ số thẻ dự kiến. [code] Xem giới hạn của việc này ở mục 23.

### 11.3. Xung đột

Khi hai máy sửa cùng một trường lúc offline, CloudKit giữ bản ghi đến sau. App không có bước hỏi người dùng. Với thẻ học, hậu quả nhỏ (lệch vài lượt đếm). Với trang ghi chép, **bản sửa sau thay toàn bộ nội dung trang**, vì cả trang là một trường.

## 12. Nhập, xuất, sao lưu

### 12.1. Nhập văn bản

```mermaid
flowchart LR
    A["Dán / chọn tệp"] --> B["TextFileReader<br/>quyền truy cập, bảng mã"]
    B --> C["ImportViewModel.rawText"]
    C --> D["MultiSetTextParser<br/>tách theo dòng # Tiêu đề"]
    D --> E["CardTextParser<br/>tách từ và nghĩa"]
    E --> F["Xem trước (100 thẻ đầu)"]
    F --> G["StudySetImporter<br/>ghi vào SwiftData"]
```

- `rawText` và `separators` có `didSet` gọi đọc lại, nên bản xem trước luôn khớp với tuỳ chọn.
- Chỉ tách ở dấu phân cách **đầu tiên**, vì nghĩa có thể chứa chính ký tự đó. [code]
- `TextFileReader` thử lần lượt UTF-8, UTF-16, Windows-1252, ISO Latin 1, vì tệp từ Excel trên Windows thường không phải UTF-8.
- `startAccessingSecurityScopedResource` là bắt buộc khi đọc tệp người dùng chọn trong môi trường sandbox.
- Cách nhập vào học phần có sẵn: thêm vào cuối, cập nhật thẻ trùng (giữ tiến độ), hoặc thay toàn bộ (mất tiến độ).

Định dạng văn bản tương thích với Quizlet và dán được từ Excel. `CardTextExporter` xuất ra đúng định dạng đó, và có test bảo đảm xuất rồi nhập lại cho kết quả như cũ.

### 12.2. Sao lưu và khôi phục

`LibraryBackup` là một tệp JSON chứa **toàn bộ**: thư mục, học phần, thẻ cùng tiến độ, trang, lịch sử hoạt động và phiên học dở.

- **Vì sao cần khi đã có iCloud?** Đồng bộ không chuyển được dữ liệu sang tài khoản iCloud khác, hay từ môi trường Development sang Production. [code]
- **Vì sao JSON mà không chép thẳng tệp SQLite?** JSON đọc được bằng mắt, không phụ thuộc định dạng nội bộ của SwiftData, và thêm được trường mới mà vẫn đọc bản cũ.
- **ID được ánh xạ lại.** Khôi phục tạo bản ghi mới với ID mới, nên ID trong phiên dở và tên tệp được thay từ cũ sang mới (`replacingIDs`, `mappedFileName`). Nhờ đó vòng Học dở vẫn tiếp tục được sau khi khôi phục.
- **Phiên bản định dạng.** Tệp có `formatVersion` lớn hơn app hỗ trợ sẽ bị từ chối. Trường thêm sau, như `pages`, là optional nên bản sao lưu cũ vẫn mở được mà không phải tăng số phiên bản.
- Khôi phục có hai cách: thay toàn bộ, hoặc thêm vào thư viện. Cách thêm **không** lọc trùng học phần của người dùng.

## 13. Trang ghi chép

Đây là phần phức tạp nhất của app.

### 13.1. Các lớp

```mermaid
flowchart TB
    PV["PageEditorView<br/>ScrollView + LazyVStack"] --> BR["BlockRowView<br/>một dòng cho mỗi khối"]
    BR --> TV["BlockTextView<br/>UITextView / NSTextView"]
    BR --> TB["TableBlockView"]
    TV -- "BlockTextViewDelegate" --> PC["PageEditorController<br/>@Observable"]
    TB --> PC
    PV --> PC
    PC -- "perform { }" --> PD["PageDocument<br/>struct, logic thuần"]
    PC -- "lưu sau 600 ms" --> NP["NotePage.contentData<br/>JSON"]
```

### 13.2. Vì sao lưu cả trang thành một khối JSON

| | Một JSON cho cả trang (đang dùng) | Mỗi khối một `@Model` |
| --- | --- | --- |
| Đồng bộ | Trang luôn đến trọn vẹn | Có thể đến thiếu khối hoặc sai thứ tự |
| Sửa một trang | Đổi một bản ghi | Đổi nhiều bản ghi |
| Thêm loại khối | Không đổi schema CloudKit | Có thể phải đổi schema |
| Hai máy cùng sửa | Mất bản sửa trước | Gộp được theo khối |
| Tìm kiếm | Cần thêm trường `searchText` | Truy vấn trực tiếp |

Với app cá nhân, một người hiếm khi sửa cùng trang trên hai máy cùng lúc, nên ưu tiên trang luôn nguyên vẹn.

Loại khối lạ do phiên bản mới hơn tạo ra được mở thành văn bản thường, để chữ không bị mất. [code]

### 13.3. Khối lồng nhau là danh sách phẳng

Khối không có mảng con. Mỗi khối có mức `indent`, và thuộc về khối gần nhất phía trên có mức nhỏ hơn, giống dàn ý. Chuyển, thụt lề hay ẩn khối con chỉ là thao tác trên một đoạn liền nhau của mảng (`subtreeRange`). Cấu trúc cây sẽ khiến mỗi thao tác phải đệ quy.

### 13.4. Luồng gõ một phím

```mermaid
sequenceDiagram
    actor U as Người dùng
    participant TV as UITextView / NSTextView
    participant Co as BlockTextCoordinator
    participant PC as PageEditorController
    participant PD as PageDocument

    U->>TV: gõ dấu thăng rồi dấu cách
    TV->>Co: textDidChange
    Co->>Co: đổi sang RichText
    Co->>PC: blockTextDidChange(id, text)
    PC->>PD: setText, applyMarkdownShortcut
    PD-->>PC: khối đã thành Tiêu đề 1
    PC->>PC: hẹn lưu sau 600 ms
    PC-->>Co: khối mới
    Co->>TV: hiện chữ và kiểu mới ngay
```

- **Mọi thay đổi khối đi qua `perform`.** Nó sửa một bản sao của `PageDocument`, so sánh, rồi mới gán. Không đổi thì không vẽ lại và không lưu.
- **`BlockFocus`** nói con trỏ phải tới khối nào, vị trí nào. Logic trả về yêu cầu, text view tương ứng tự nhận.
- **Bộ gõ tiếng Việt và tiếng Nhật.** Khi đang ghép ký tự (Telex, kana), app không áp dụng gõ tắt và không ghi đè văn bản, nếu không chữ sẽ bị hỏng. [code]
- **Gõ nhanh hơn con trỏ.** Ngay sau Return, phím tiếp theo có thể rơi vào khối cũ. `blockShouldRedirectTyping` chuyển nó sang khối mới, chỉ trong 0,5 giây.
- **Vị trí tính bằng UTF-16**, vì `NSRange` của UIKit/AppKit dùng đơn vị này. Dùng `String.count` sẽ lệch khi có emoji.
- **Lưu trễ 600 ms** sau lần gõ cuối, và lưu ngay khi rời khối, rời trang hoặc app xuống nền.

### 13.5. Định dạng trong dòng

`RichText` là danh sách `TextRun` (chữ + kiểu), do app tự định nghĩa thay vì lưu `NSAttributedString`. JSON nhờ đó gọn, giống nhau trên iOS và macOS, và không dính phông hay màu.

Trong text view, kiểu được đánh dấu bằng thuộc tính riêng như `lk.bold`. Phông và màu được suy ra từ đó. [code] Vì vậy tiêu đề vốn in đậm sẽ không bị hiểu nhầm là người dùng đã bôi đậm.

### 13.6. Vì sao mỗi khối là một text view, dùng TextKit 1

- Mỗi khối một text view giúp kiểu khối, tay cầm, ô đánh dấu và bảng dễ làm bằng SwiftUI. Đổi lại, **không bôi chọn được văn bản qua nhiều khối**, và phải tự xử lý phím mũi tên giữa các khối trên Mac.
- `usingTextLayoutManager: false` chọn TextKit 1, vì code cần `NSLayoutManager` để đo chiều cao và biết con trỏ đang ở dòng đầu hay cuối.
- Trên macOS, chiều cao được đo bằng một bộ layout riêng. [code] SwiftUI có lúc đề nghị bề rộng 0, và ghi giá trị đó vào text view từng làm trang hiện trắng.

### 13.7. Từ trang sang thẻ

`PageCardExtractor` đọc bảng (cột 1 là thuật ngữ, cột còn lại là nghĩa) và dòng dạng `Wort — nghĩa`, rồi trả về `ParsedCard`: cùng kiểu với phần nhập văn bản, nên dùng lại được `StudySetImporter`.

## 14. Thư viện và kéo thả

- `FolderTreeRow` tự gọi lại chính nó để vẽ thư mục lồng nhau không giới hạn.
- `LibraryOrganizer` giữ mọi luật tạo, chuyển, xoá, nhân bản. View không tự sửa quan hệ. Chuyển thư mục vào chính nó hoặc thư mục con ném `MoveError`, vì sẽ tạo vòng lặp. `ancestors` cũng tự dừng nếu gặp vòng do đồng bộ tạo ra.
- Khi chọn nhiều mục, mục nằm trong thư mục cũng được chọn sẽ đi theo thư mục đó, không bị tách ra.
- `LibraryItemTransfer` chỉ mang loại và ID khi kéo thả, không mang cả nội dung. Nơi nhận tìm lại model trong database.
- Tên sắp bằng `localizedStandardCompare` nên "2 - …" đứng trước "10 - …". [code]

## 15. Phát âm

```mermaid
flowchart LR
    A["der Streit (thường dùng số ít)"] --> B["SpeakableText<br/>tách phần trong ngoặc"]
    B --> C["LanguageDetector<br/>phần nào là tiếng Đức?"]
    C --> D["speechText: der Streit"]
    D --> E["SpeechService<br/>AVSpeechSynthesizer"]
    E -- "vị trí từ đang đọc" --> F["SpeakableWordsView<br/>tô sáng từ"]
```

- Nhận diện hai bước: có chữ cái tiếng Việt thì chắc chắn không phải tiếng Đức; không có thì hỏi `NLLanguageRecognizer`. Bước một nhanh và đáng tin hơn với chuỗi ngắn.
- Phiên âm thanh iOS đặt là `.playback` + `.spokenAudio`. [code] Mặc định, công tắc im lặng của iPhone sẽ làm app câm dù âm lượng tối đa. Nhạc đang phát được giảm nhỏ rồi trả lại sau khi đọc xong.
- Session **không** gọi đọc to. View theo dõi kết quả rồi gọi `SpeechService`, nên test session không phát ra tiếng.
- Kiểm tra không tự đọc đáp án. Ở chế độ khác, ⌘L bị tắt khi đọc lên sẽ lộ đáp án. [code]

## 16. Đa ngôn ngữ

- Giao diện có tiếng Việt, Anh, Đức, Nhật, nằm trong `Localizable.xcstrings` (569 key). Tiếng Việt là ngôn ngữ gốc.
- **Key là mã định danh** như `library.newFolder`, không phải câu chữ. Sửa câu tiếng Việt không làm hỏng ba bản dịch kia, và hai chỗ cùng câu nhưng khác nghĩa có thể dịch khác nhau. `LocalizationTests` báo lỗi khi key là câu chữ hoặc thiếu bản dịch.
- **Đổi ngôn ngữ ngay, không cần mở lại app:** `Text("key")` theo `\.locale` đặt ở view gốc, còn chuỗi tạo trong code dùng `String(localized:bundle: .appLanguage)`. Khi đổi, `.id(resolvedLanguageCode)` dựng lại toàn bộ cây view. Hệ quả: đổi ngôn ngữ sẽ đưa người dùng về màn gốc. Chấp nhận được vì hiếm khi đổi.

Quy ước thêm bản dịch nằm trong [README](README.md#thêm-bản-dịch).

## 17. Giao diện, chuyển động, trợ năng

**Design system** ở `Core/DesignSystem`:

- `Spacing`, `CornerRadius`, `ContentWidth`, `HitTarget`: dùng tên thay cho số rời rạc. Khoảng cách theo lưới 4/8 pt, vùng chạm tối thiểu 44 pt theo hướng dẫn của Apple.
- `AppAnimation`: các đường cong dùng chung, để cả app chuyển động cùng nhịp.
- `HapticEvent`: rung theo **ý nghĩa** (`success`, `failure`, `cardFlip`), không theo kiểu rung. `HapticTrigger` có bộ đếm để hai lần đúng liên tiếp vẫn rung hai lần. [code]

**Reduce Motion** được xử lý ở một chỗ: dùng `withMotionAwareAnimation` và `.motionAwareAnimation` thay cho API gốc của SwiftUI. View không phải tự kiểm tra.

**Trợ năng:** thẻ ghi nhớ có hành động VoiceOver "lật", "tiếp", "trước", vì thao tác kéo không dùng được với VoiceOver. Thẻ nằm ngoài màn hình bị ẩn khỏi VoiceOver.

**Bố cục:** `StudyModeContainer` giới hạn bề rộng nội dung 720 pt để dòng chữ không kéo dài hết màn hình Mac. `FlowLayout` là `Layout` tự viết, xếp từng từ thành hàng và tự xuống dòng, để mỗi từ là một nút bấm được.

## 18. Một codebase cho iPhone, iPad và Mac

| Khác biệt | Cách xử lý |
| --- | --- |
| Một hoặc hai cột | `NavigationSplitView` tự lo |
| Modifier chỉ có trên iOS | Bọc trong `View+Platform.swift`, macOS không làm gì |
| Màu nền hệ thống | `Color+Theme.swift` |
| Clipboard | `Clipboard` che `UIPasteboard` / `NSPasteboard` |
| Ô soạn văn bản | Hai bản `BlockTextView`, chung `BlockTextCoordinator` |
| Định dạng trong trang | Thanh trên bàn phím ở iOS, toolbar ở macOS |
| Cài đặt | Sheet mở từ thư viện; macOS có thêm cửa sổ Settings (⌘,) |
| Phím tắt | Space, ← →, L ở Thẻ ghi nhớ; số ở trắc nghiệm; ⌘L để nghe |

Mục tiêu là dồn `#if os` vào các tệp tiện ích, để view chính đọc như chỉ có một nền tảng. Vẫn còn `#if` trong view ở chỗ hành vi thật sự khác, như cử chỉ của `FlashcardPager`.

## 19. Concurrency

- Session, service và mọi thao tác với `ModelContext` chạy trên **`@MainActor`**. Dữ liệu cá nhân cỡ vài nghìn thẻ, nên một luồng là đủ và tránh hẳn lỗi tranh chấp.
- Việc nặng về tệp (đo dung lượng, xoá cache) chạy trong `Task.detached(priority: .utility)`. Danh sách tệp lấy trước, nên không mang model sang luồng khác.
- Delegate của `AVSpeechSynthesizer` là `nonisolated`, chuyển về main bằng `Task { @MainActor in }`.
- Việc có hạn giờ dùng `Task.sleep`, và kiểm tra `Task.isCancelled` nơi tác vụ có thể bị thay.
- `DispatchQueue.main.async` còn ở phần text view, nơi phải đợi UIKit/AppKit xong vòng cập nhật hiện tại rồi mới đặt con trỏ.

Project đang ở **Swift 5 language mode**. `LocalizationBundle` dùng `nonisolated(unsafe)`, là một trong những chỗ cần xem lại khi chuyển sang Swift 6.

## 20. Hiệu năng

| Vấn đề | Cách xử lý |
| --- | --- |
| Trang dài hàng trăm khối | `LazyVStack` chỉ dựng khối trên màn hình |
| Gõ một khối làm vẽ lại mọi khối | `BlockRowView` là `Equatable` và dùng `.equatable()` |
| Đánh số danh sách tốn O(n²) | `visibleRows` tính số và khối con trong một lượt |
| Bảng có hàng trăm ô nhập | Ô là `Text`, chỉ thành `TextField` khi đang sửa |
| Đo chiều cao văn bản nhiều lần trên Mac | Nhớ kết quả theo bề rộng, xoá khi chữ đổi |
| Bộ thẻ lớn ở Thẻ ghi nhớ | Chỉ dựng ba thẻ |
| Thanh tiến độ đếm nhiều lần | `progressCounts` đếm trong một lượt |
| Ghi database liên tục khi gõ | Lưu trễ 600 ms |

Chưa tối ưu: màn Thống kê đọc **toàn bộ** thẻ và log rồi tính lại mỗi lần vẽ. Với vài nghìn thẻ thì ổn; nếu lên tới hàng chục nghìn, đây là chỗ nên đo đầu tiên.

## 21. Kiểm thử

Có 107 hàm test bằng Swift Testing, chia 12 tệp:

| Nhóm | Bảo vệ điều gì |
| --- | --- |
| `AnswerEvaluatorTests`, `CardTextParserTests`, `DefinitionComponentsTests` | Chấm đáp án, đọc văn bản, tách câu ví dụ |
| `StudyProgressTests`, `StudyFeaturesTests`, `FlashcardSwipeTests` | Mức ghi nhớ, chuỗi ngày, học tiếp phiên dở, thao tác kéo thẻ |
| `LibraryOrganizerTests`, `PageLibraryTests` | Chuyển, xoá, nhân bản, không mất dữ liệu |
| `StudySetDeduplicatorTests`, `LibraryBackupTests` | Gộp trùng, khôi phục giống hệt bản gốc |
| `PageDocumentTests` | Mọi thao tác trên khối |
| `LocalizationTests` | Đủ bốn ngôn ngữ |

Vì sao tập trung ở đây: đó là những chỗ sai sẽ **mất dữ liệu hoặc tiến độ**, mà nhìn giao diện khó phát hiện. Test cần database dùng container trong bộ nhớ; thời điểm hiện tại, seed và thư mục phiên dở của phần sao lưu truyền được từ ngoài vào, nên kết quả ổn định.

Chưa có UI test. Bố cục, animation và thao tác bàn phím vẫn phải kiểm tra bằng tay.

```bash
xcodebuild -project LernKarten.xcodeproj -scheme LernKarten -destination 'platform=macOS' test
```

## 22. Cấu hình build và phát hành

- **Info.plist sinh tự động** từ build settings. `Config/LernKarten-iOS-Info.plist` chỉ chứa phần không khai được ở đó.
- **Entitlements tách riêng** cho iOS và macOS, vì chỉ macOS cần khai sandbox và quyền tệp.
- **Debug và Release dùng chung bundle ID**, nhưng CloudKit có hai môi trường khác nhau: Debug chạy từ Xcode dùng Development, TestFlight và App Store dùng Production.
- **Release loại `SampleVocabulary.txt` và `GermanByTopic.json`** để app phát hành không kèm nội dung mẫu.
- **Chế độ chụp ảnh** (`-ScreenshotDemo YES`, chỉ Debug) dùng database trong bộ nhớ và `UserDefaults` riêng, nên không đụng dữ liệu thật.

Trước khi phát hành:

1. Tăng `MARKETING_VERSION` hoặc `CURRENT_PROJECT_VERSION`.
2. Chạy toàn bộ test, thử trên iPhone, iPad và Mac.
3. Nếu có model hoặc thuộc tính mới: CloudKit Console → *Deploy Schema Changes to Production*. Quên bước này thì đồng bộ sẽ lỗi trên bản phát hành dù Debug vẫn chạy tốt.
4. Kiểm tra bản archive có `aps-environment` là `production`. Tệp trong `Config/` ghi `development`; Xcode thường tự đổi khi ký để phân phối.

**Schema CloudKit chỉ thêm được, không xoá hay đổi kiểu** sau khi đã lên Production. Vì vậy thuộc tính mới phải có giá trị mặc định, và không đổi tên thuộc tính cũ.

## 23. Giới hạn và nợ kỹ thuật

| Giới hạn | Ảnh hưởng | Hướng xử lý |
| --- | --- | --- |
| Bản Release không có dữ liệu mẫu, nên `BundledContent` không biết số thẻ dự kiến | Bộ có `sourceIdentifier` có thể bị gộp khi iCloud chưa tải đủ thẻ, và bước lọc thẻ trùng không chạy. Chỉ ảnh hưởng bộ mẫu cũ được đồng bộ hoặc khôi phục sang | Đóng gói riêng bảng số thẻ dự kiến |
| Chưa khai báo `VersionedSchema` | SwiftData tự migrate khi chỉ thêm trường. Thay đổi lớn hơn chưa có đường đi | Thêm `SchemaMigrationPlan` trước khi đổi cấu trúc |
| Trang lưu một khối JSON | Hai máy sửa cùng trang khi offline thì mất một bản | Gộp theo ID khối |
| JSON trang bị hỏng mở ra thành trang trống | Nếu sửa tiếp, nội dung cũ bị ghi đè | Báo lỗi và khoá sửa thay vì trả về trang trống |
| Hai máy có thể cùng tăng một dòng `StudyActivityLog` | Thống kê có thể thiếu vài lượt | Thêm mã thiết bị vào mỗi dòng |
| Nhiều chỗ dùng `try?` | Lưu lỗi thì người dùng không biết | Ghi log và báo ở thao tác quan trọng |
| `StableID` dựa vào cách mã hoá `PersistentIdentifier` | Nếu Apple đổi cách mã hoá, phiên dở bị quên (không mất thẻ hay tiến độ) | Thêm UUID riêng cho thẻ |
| Phát âm mặc định là tiếng Đức | Thẻ có thuật ngữ tiếng khác được đọc bằng giọng Đức | Chọn ngôn ngữ cho từng học phần |
| Một module duy nhất | Ranh giới giữa các lớp chỉ là quy ước | Tách `Core` thành Swift Package |
| Chưa có UI test và CI | Lỗi giao diện chỉ thấy khi thử tay | Thêm vài UI test cho luồng chính |

## 24. Muốn sửa gì thì bắt đầu ở đâu

| Việc cần làm | Bắt đầu ở |
| --- | --- |
| Đổi luật chấm đáp án | `Core/Study/AnswerEvaluator.swift` và test của nó |
| Đổi khi nào thẻ là "đã thuộc" | `Core/Study/StudyProgress.swift`, và `LearnSession.promote` |
| Thêm chế độ học | `StudyMode`, một session + view mới trong `Features/`, một nhánh trong `StudyModeDestination`, một bộ đếm trên `Flashcard` |
| Thêm dạng câu Kiểm tra | `TestQuestionType`, `TestItem`, `QuestionFactory`, `TestQuestionCards.swift` |
| Thêm loại khối cho trang | `PageBlock.Kind`, `PageDocument`, `BlockRowView` |
| Thêm cài đặt | `AppSettings` hoặc `StudyModeSettings`, rồi màn trong `Features/Settings/` |
| Thêm trường vào model | Đặt giá trị mặc định, thêm vào `LibraryBackup` dạng optional, sửa `mergeProgress` nếu là tiến độ, deploy schema CloudKit |
| Thêm model mới | Như trên, và thêm vào `ModelContainerFactory.schema` |
| Đổi tốc độ chuyển động | `Core/DesignSystem/AppAnimation.swift` |
| Thêm câu chữ giao diện | `Resources/Localizable.xcstrings`, đủ bốn ngôn ngữ |
