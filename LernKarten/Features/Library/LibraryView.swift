import SwiftData
import SwiftUI

/// Lists all study sets and offers creating / importing new ones.
struct LibraryView: View {
    @Binding var selectedStudySet: StudySet?

    @Environment(\.modelContext) private var modelContext
    @Query(sort: \StudySet.updatedAt, order: .reverse) private var studySets: [StudySet]

    @State private var isShowingImportSheet = false
    @State private var isShowingNewSetSheet = false
    @State private var studySetPendingDeletion: StudySet?
    @State private var isShowingSettings = false

    var body: some View {
        List(selection: $selectedStudySet) {
            ForEach(studySets) { studySet in
                NavigationLink(value: studySet) {
                    StudySetRow(studySet: studySet)
                }
                .contextMenu {
                    Button("Xóa học phần", systemImage: "trash", role: .destructive) {
                        studySetPendingDeletion = studySet
                    }
                }
            }
            .onDelete { offsets in
                studySetPendingDeletion = offsets.first.map { studySets[$0] }
            }
        }
        .navigationTitle("Thư viện")
        .overlay {
            if studySets.isEmpty {
                emptyLibraryView
            }
        }
        .toolbar {
            #if os(iOS)
            ToolbarItem(placement: .navigation) {
                Button("Cài đặt", systemImage: "gearshape") { isShowingSettings = true }
            }
            #endif
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Tạo học phần mới", systemImage: "square.and.pencil") {
                        isShowingNewSetSheet = true
                    }
                    Button("Nhập từ văn bản / tệp", systemImage: "square.and.arrow.down") {
                        isShowingImportSheet = true
                    }
                } label: {
                    Label("Thêm", systemImage: "plus")
                }
            }
        }
        .sheet(isPresented: $isShowingSettings) {
            SettingsView()
        }
        .sheet(isPresented: $isShowingImportSheet) {
            ImportView(target: .newStudySet) { importedSet in
                selectedStudySet = importedSet
            }
        }
        .sheet(isPresented: $isShowingNewSetSheet) {
            StudySetInfoEditor(studySet: nil) { createdSet in
                selectedStudySet = createdSet
            }
        }
        .confirmationDialog(
            "Xóa học phần này?",
            isPresented: isShowingDeleteConfirmation,
            titleVisibility: .visible,
            presenting: studySetPendingDeletion
        ) { studySet in
            Button("Xóa \"\(studySet.title)\"", role: .destructive) {
                delete(studySet)
            }
        } message: { studySet in
            Text("\(studySet.cardList.count) thẻ và toàn bộ tiến độ học sẽ bị xóa vĩnh viễn.")
        }
    }

    private var emptyLibraryView: some View {
        ContentUnavailableView {
            Label("Chưa có học phần", systemImage: "books.vertical")
        } description: {
            Text("Nhập từ vựng giống Quizlet hoặc tải bộ từ vựng mẫu.")
        } actions: {
            Button("Nhập dữ liệu") { isShowingImportSheet = true }
                .buttonStyle(.borderedProminent)
            Button("Tải dữ liệu mẫu") {
                selectedStudySet = SampleDataSeeder.insertSampleSet(into: modelContext)
            }
        }
    }

    private var isShowingDeleteConfirmation: Binding<Bool> {
        Binding(
            get: { studySetPendingDeletion != nil },
            set: { isPresented in
                if !isPresented { studySetPendingDeletion = nil }
            }
        )
    }

    private func delete(_ studySet: StudySet) {
        if selectedStudySet == studySet {
            selectedStudySet = nil
        }
        modelContext.delete(studySet)
        studySetPendingDeletion = nil
    }
}
