# Đưa LernKarten lên App Store (iOS / iPadOS)

Thông tin app: bundle ID `com.trungkien.LernKarten` · team `7WWD56Z85U` · iCloud container `iCloud.com.trungkien.LernKarten` · phiên bản `1.0`.

Ảnh đã làm sẵn:

| Thư mục | Kích thước | Dùng cho ô |
|---|---|---|
| `AppStore/iPhone-6.9/` (10 ảnh) | 1320 × 2868 | **iPhone 6.9"** (Apple tự thu nhỏ cho các iPhone khác) |
| `AppStore/iPhone-6.3/` (10 ảnh) | 1206 × 2622 | **iPhone 6.1" / 6.3"** (nếu App Store Connect hiện ô này) |
| `AppStore/iPad/` (7 ảnh) | 2064 × 2752 | **iPad 13"** (bắt buộc vì app chạy trên iPad) |
| `AppStore/Mac/` (9 ảnh) | 2880 × 1800 | **Mac** (trang macOS App) |

---

## Bước 0 — Bật trang web (privacy policy & support)

Trang web nằm trong thư mục `docs/` của repo. Bật một lần:

1. GitHub → repo **LernKarten** → **Settings** → **Pages**.
2. **Source:** Deploy from a branch · **Branch:** `main` · thư mục **`/docs`** → **Save**.
3. Sau 1–2 phút các trang sẽ chạy:
   - https://trungkien03.github.io/LernKarten/privacy.html (Privacy Policy URL)
   - https://trungkien03.github.io/LernKarten/support.html (Support URL)
   - https://trungkien03.github.io/LernKarten/ (Marketing URL)

Sửa nội dung: chỉnh file trong `docs/`, commit và push — trang tự cập nhật.

## Bước 1 — Deploy schema iCloud lên Production (bắt buộc, làm trước)

Bản trên App Store / TestFlight dùng môi trường **Production** của CloudKit. Nếu chưa deploy, app vẫn chạy nhưng **không đồng bộ** được.

1. Chạy app bản Debug từ Xcode trên iPhone thật (đăng nhập iCloud), **học vài thẻ** ở Học / Kiểm tra để app tạo đủ các loại bản ghi (gồm `StudyActivityLog` mới).
2. Mở https://icloud.developer.apple.com → **CloudKit Database** → chọn `iCloud.com.trungkien.LernKarten`.
3. Môi trường **Development** → kiểm tra **Record Types** có `CD_StudyFolder`, `CD_StudySet`, `CD_Flashcard`, `CD_StudyActivityLog`.
4. Bấm **Deploy Schema Changes…** → **Deploy**.

> Mỗi lần thêm thuộc tính/model mới vào SwiftData, lặp lại bước này trước khi upload build mới.

## Bước 2 — Tạo app trong App Store Connect

1. https://appstoreconnect.apple.com → **Apps** → **+** → **New App**.
2. Điền:
   - **Platforms:** iOS (thêm macOS sau cũng được — cùng một bản ghi app).
   - **Name:** `LernKarten` (nếu bị trùng, thử `LernKarten – Từ vựng tiếng Đức`).
   - **Primary Language:** Vietnamese.
   - **Bundle ID:** `com.trungkien.LernKarten`.
   - **SKU:** `lernkarten-ios-001` (mã nội bộ, tuỳ ý).
   - **User Access:** Full Access.

## Bước 3 — Archive và upload từ Xcode

1. Tăng **Build** mỗi lần upload: target LernKarten → **General** → **Build** `1` → `2` → … (giữ **Version** `1.0` cho lần phát hành đầu).
2. Thanh chọn thiết bị → **Any iOS Device (arm64)**.
3. **Product → Archive** (bản Release; dữ liệu demo chụp ảnh không có trong bản này).
4. Organizer mở ra → chọn archive → **Distribute App** → **App Store Connect** → **Upload** → để mặc định (tự quản lý signing) → **Upload**.
5. Câu hỏi mã hoá đã được trả lời sẵn trong Info.plist (`ITSAppUsesNonExemptEncryption = NO`), nên không phải khai.

Chờ 5–30 phút để Apple xử lý build (có email báo).

## Bước 4 — TestFlight (nên làm)

1. App Store Connect → app → **TestFlight** → build vừa upload.
2. **Internal Testing** → tạo nhóm → thêm Apple ID của bạn → cài **TestFlight** trên iPhone để thử.
3. Kiểm tra: mở app, học vài thẻ, mở app trên thiết bị thứ hai cùng Apple ID xem có đồng bộ không (đây là lúc phát hiện nếu quên Bước 1).

## Bước 5 — Thông tin trang App Store

### App Information
- **Subtitle:** `Học từ vựng tiếng Đức`
- **Category:** Primary **Education**, Secondary **Reference**.
- **Content Rights:** xem lưu ý về bản quyền ở cuối tài liệu trước khi trả lời.
- **Age Rating:** trả lời "None/No" cho tất cả → **4+**.

### Pricing and Availability
- **Price:** Free · chọn các quốc gia muốn phát hành.

### App Privacy
- **Privacy Policy URL:** `https://trungkien03.github.io/LernKarten/privacy.html`
- **Get Started** → "Do you or your third-party partners collect data from this app?" → **No, we do not collect data from this app** → **Publish**.

### Trang phiên bản 1.0 (iOS App → 1.0 Prepare for Submission)
- **Screenshots:** kéo toàn bộ ảnh trong `AppStore/iPhone-6.9/` vào ô **iPhone 6.9" Display** (hoặc `AppStore/iPhone-6.3/` vào ô **iPhone 6.1"/6.3"**), ảnh trong `AppStore/iPad/` vào ô **iPad 13" Display**. Kéo để sắp xếp thứ tự (3 ảnh đầu quan trọng nhất).
- **Promotional Text** (170 ký tự, sửa được bất cứ lúc nào không cần duyệt):
  > Học từ vựng tiếng Đức với thẻ ghi nhớ, trắc nghiệm, viết chính tả, ghép thẻ và kiểm tra. Có phát âm, thống kê tiến độ và đồng bộ iCloud.
- **Description:**
  > LernKarten giúp bạn học từ vựng tiếng Đức (và bất kỳ ngôn ngữ nào) bằng thẻ ghi nhớ — nhanh, gọn, không quảng cáo.
  >
  > 5 CHẾ ĐỘ HỌC
  > • Thẻ ghi nhớ: lật, vuốt, trộn thẻ; tự nhớ thẻ bạn đang xem dở.
  > • Học: trắc nghiệm rồi tự gõ, lặp lại thẻ sai cho tới khi thuộc.
  > • Viết chính tả: chấp nhận ä/ö/ü/ß và cách gõ ae/oe/ue/ss, nhận ra lỗi gõ nhầm.
  > • Ghép thẻ: ghép cặp nhanh nhất có thể, phá kỷ lục của chính bạn.
  > • Kiểm tra: đề tổng hợp đúng/sai, trắc nghiệm, ghép cặp và tự luận.
  >
  > PHÁT ÂM
  > • Chạm vào từ hoặc câu ví dụ để nghe giọng Đức chuẩn.
  > • Tự đọc từ vựng mỗi khi bạn trả lời đúng.
  >
  > THEO DÕI TIẾN ĐỘ
  > • Biểu đồ hoạt động, chuỗi ngày học, độ chính xác và thời gian học.
  > • Số liệu riêng cho từng thẻ, danh sách thẻ cần ôn thêm.
  >
  > SẮP XẾP LINH HOẠT
  > • Thư mục lồng nhau, kéo thả, di chuyển và sao chép thẻ giữa các học phần.
  > • Nhập nhanh bằng cách dán văn bản hoặc chọn tệp .txt/.csv, cập nhật và xuất lại dễ dàng.
  >
  > ĐỒNG BỘ & RIÊNG TƯ
  > • Đồng bộ iPhone, iPad và Mac qua iCloud của chính bạn.
  > • Không tài khoản, không quảng cáo, không thu thập dữ liệu.
  > • Giao diện tiếng Việt và tiếng Anh, hỗ trợ Dark Mode.
  >
  > Có sẵn bộ 1.192 từ vựng tiếng Đức kèm câu ví dụ để bắt đầu ngay.
- **Keywords** (≤ 100 ký tự, cách nhau bằng dấu phẩy, không cách):
  `tiếng Đức,từ vựng,flashcard,thẻ ghi nhớ,học tiếng Đức,German,Deutsch,vocabulary,ngoại ngữ,A1,B1`
  > Không đưa tên app khác (ví dụ Quizlet) vào keywords — Apple sẽ từ chối.
- **Support URL:** `https://trungkien03.github.io/LernKarten/support.html`
- **Marketing URL:** `https://trungkien03.github.io/LernKarten/` (tuỳ chọn).
- **Version:** `1.0` · **Copyright:** `2026 <họ tên của bạn>`.
- **Build:** bấm **Add Build** → chọn build đã qua TestFlight.

### App Review Information
- **Sign-in required:** tắt (app không có đăng nhập).
- **Contact:** họ tên, số điện thoại, email của bạn.
- **Notes** (gợi ý):
  > LernKarten is a flashcard app. No account is needed. Sample German vocabulary is preloaded. iCloud sync uses the user's private CloudKit database. Speech uses AVSpeechSynthesizer on device.

### Version Release
- **Manually release** (bạn tự bấm phát hành sau khi được duyệt) hoặc **Automatically**.

## Bước 6 — Gửi duyệt

Bấm **Add for Review** → **Submit to App Review**. Thường duyệt trong 24–48 giờ. Nếu bị từ chối, đọc mục **Resolution Center**, sửa, tăng Build, upload lại và gửi lại.

---

## Lưu ý quan trọng trước khi gửi

1. **Bản quyền nội dung có sẵn (Guideline 5.2):** app đi kèm thư mục **"Deutschtrainer"** (15 bài) và bộ **1.192 từ Lektion 01–62**. Nếu các danh sách này chép từ ứng dụng/giáo trình của bên khác (ví dụ ứng dụng Deutschtrainer của Goethe-Institut, hoặc sách giáo khoa), Apple có thể từ chối vì nội dung/tên thương hiệu của bên thứ ba. An toàn nhất: chỉ giữ nội dung bạn tự soạn hoặc có quyền dùng, và đổi tên thư mục thành tên chung chung (ví dụ "Tiếng Đức giao tiếp A1"). Ở mục **Content Rights**, chỉ chọn "Yes, I have the rights" khi đúng là như vậy.
2. **Chữ "Quizlet" trong app:** màn Nhập dữ liệu có dòng gợi ý "Dán dữ liệu từ Quizlet, Word…" (thấy trong ảnh iPhone số 10 và ảnh iPad số 7). Thường không sao vì chỉ mô tả định dạng tương thích, nhưng nếu reviewer yêu cầu bỏ tên app khác, chỉ cần sửa dòng đó và bỏ ảnh nhập dữ liệu.
3. **Ảnh chụp** dùng dữ liệu demo (tiến độ, biểu đồ) được tạo bởi chế độ chụp ảnh chỉ có trong bản Debug — hợp lệ vì đó là giao diện thật của app.
4. **macOS:** nếu muốn phát hành bản Mac cùng lúc, thêm nền tảng macOS trong App Store Connect (**+** cạnh "iOS App" ở thanh bên), archive với đích **Any Mac (Apple Silicon, Intel)** và upload như Bước 3, rồi kéo ảnh trong `AppStore/Mac/` vào ô screenshots của trang macOS. Phần mô tả, từ khoá… có thể dán giống bản iOS.
5. **Mỗi lần cập nhật:** tăng Version (1.0.1, 1.1…) và Build, deploy schema CloudKit nếu đổi model, upload, điền "What's New", gửi duyệt.

## Tạo lại ảnh chụp

```bash
# Chụp màn hình thô (simulator đã boot, status bar 9:41):
#   app chạy với -ScreenshotDemo YES -ScreenshotScreen <màn hình>
#   các màn hình: library detail flashcards flashcardBack learn write match testResult
#                 statistics statisticsBottom cardStatistics settings storage importText
# Ghép nền, khung máy, tiêu đề và badge (sửa chữ trong captions-*.tsv:
#   *chữ* = tô màu nổi bật, \n = xuống dòng, cột 4–5 = icon SF Symbol + chữ badge, cột 6 = vị trí badge):
swift AppStore/compose.swift AppStore/captions-iphone.tsv AppStore/raw AppStore/iPhone-6.9 1320 2868
swift AppStore/compose.swift AppStore/captions-iphone.tsv AppStore/raw AppStore/iPhone-6.3 1206 2622
swift AppStore/compose.swift AppStore/captions-ipad.tsv AppStore/raw AppStore/iPad 2064 2752
swift AppStore/compose.swift AppStore/captions-mac.tsv AppStore/raw AppStore/Mac 2880 1800
# Ảnh Mac thô: app Mac bản Debug tự chụp cửa sổ của nó (không cần quyền Screen Recording), in PNG ra stdout dạng base64:
#   LernKarten.app/Contents/MacOS/LernKarten -ScreenshotDemo YES -ScreenshotScreen detail \
#     -ScreenshotOutput x.png -ScreenshotWindowSize 1200x800 | grep '^SCREENSHOT' | awk '{print $3}' | base64 -d > AppStore/raw/mac-detail.png
#   Chế độ chụp ảnh dùng dữ liệu tạm trong bộ nhớ, không đụng tới dữ liệu học thật.
```
