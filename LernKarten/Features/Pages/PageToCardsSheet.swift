import SwiftData
import SwiftUI

/// Turns a page's tables and "term — meaning" lists into flashcards, in a new or an existing study set.
struct PageToCardsSheet: View {
    let page: NotePage
    let cards: [ParsedCard]
    let onCreated: (StudySet) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudySet.title) private var studySets: [StudySet]

    @State private var usesNewSet = true
    @State private var newSetTitle = ""
    @State private var existingSetID: PersistentIdentifier?
    @State private var linksPage = true
    @State private var didAppear = false

    var body: some View {
        NavigationStack {
            Form {
                if cards.isEmpty {
                    Section {
                        Text("Không tìm thấy thẻ nào. Dùng bảng (cột 1 là thuật ngữ) hoặc danh sách dạng \"Wort — nghĩa\".")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section {
                        Picker("Thêm vào", selection: $usesNewSet) {
                            Text("Học phần mới").tag(true)
                            Text("Học phần có sẵn").tag(false)
                        }
                        .pickerStyle(.segmented)
                        if usesNewSet {
                            TextField("Tên học phần", text: $newSetTitle)
                        } else {
                            Picker("Học phần", selection: $existingSetID) {
                                Text("Chọn…").tag(PersistentIdentifier?.none)
                                ForEach(studySets) { studySet in
                                    Text(studySet.title).tag(Optional(studySet.persistentModelID))
                                }
                            }
                        }
                        Toggle("Liên kết trang với học phần này", isOn: $linksPage)
                    } footer: {
                        Text("Thẻ trùng thuật ngữ trong học phần có sẵn được cập nhật thay vì thêm lần nữa.")
                    }
                    Section(String(localized: "\(cards.count) thẻ", bundle: .appLanguage)) {
                        ForEach(cards, id: \.self) { card in
                            VStack(alignment: .leading, spacing: Spacing.xxSmall / 2) {
                                Text(card.term).font(.headline)
                                Text(card.definition).font(.callout).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .navigationTitle("Tạo thẻ từ trang")
            .inlineNavigationTitleDisplay()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hủy") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Tạo", action: create)
                        .disabled(cards.isEmpty || (!usesNewSet && existingSetID == nil))
                }
            }
            .onAppear {
                guard !didAppear else { return }
                didAppear = true
                newSetTitle = page.displayTitle
                existingSetID = page.linkedStudySet?.persistentModelID
                if page.linkedStudySet != nil { usesNewSet = false }
            }
        }
        .macSheetFrame(minWidth: 460, minHeight: 520)
    }

    private func create() {
        let studySet: StudySet
        if usesNewSet {
            let title = newSetTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            studySet = StudySetImporter.createStudySet(title: title.isEmpty ? page.displayTitle : title, parsedCards: cards, in: modelContext)
        } else {
            guard let existingSetID, let existing = studySets.first(where: { $0.persistentModelID == existingSetID }) else { return }
            StudySetImporter.apply(cards, to: existing, strategy: .merge, in: modelContext)
            existing.markAsUpdated()
            studySet = existing
        }
        if linksPage { page.linkedStudySet = studySet }
        onCreated(studySet)
        dismiss()
    }
}
