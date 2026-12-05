import Darwin
import Foundation
import SwiftData

/// Disk usage of the app's local data, split into the database (study sets, cards, progress)
/// and disposable caches.
struct StorageUsage: Equatable {
    var databaseBytes: Int64 = 0
    var cacheBytes: Int64 = 0
    var temporaryBytes: Int64 = 0

    var disposableBytes: Int64 { cacheBytes + temporaryBytes }
    var totalBytes: Int64 { databaseBytes + disposableBytes }
}

enum StorageInspector {
    /// Folders inside Caches that belong to the system frameworks (iCloud sync); never deleted.
    private static let protectedCacheFolderNames: Set<String> = ["CloudKit", "com.apple.nsurlsessiond"]

    static func usage(of container: ModelContainer) async -> StorageUsage {
        let databaseFiles = databaseFiles(of: container)
        return await Task.detached(priority: .utility) {
            StorageUsage(
                databaseBytes: databaseFiles.map(Self.allocatedSize(of:)).reduce(0, +),
                cacheBytes: Self.removableCacheItems().map(Self.allocatedSize(of:)).reduce(0, +),
                temporaryBytes: Self.temporaryItems().map(Self.allocatedSize(of:)).reduce(0, +)
            )
        }.value
    }

    /// Deletes caches and temporary files. Returns how many bytes were freed.
    @discardableResult
    static func clearCaches() async -> Int64 {
        URLCache.shared.removeAllCachedResponses()
        return await Task.detached(priority: .utility) {
            let fileManager = FileManager.default
            var freedBytes: Int64 = 0
            for item in Self.removableCacheItems() + Self.temporaryItems() {
                let size = Self.allocatedSize(of: item)
                if (try? fileManager.removeItem(at: item)) != nil { freedBytes += size }
            }
            return freedBytes
        }.value
    }

    /// Memory the app currently uses (the figure iOS and Activity Monitor show), or `nil` if unavailable.
    static func memoryFootprint() -> Int64? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? Int64(info.phys_footprint) : nil
    }

    // MARK: - Files

    /// The SQLite store plus its write-ahead log and sync side files (`default.store`, `-wal`, `-shm`, …).
    static func databaseFiles(of container: ModelContainer) -> [URL] {
        container.configurations.flatMap { configuration -> [URL] in
            let storeURL = configuration.url
            let directory = storeURL.deletingLastPathComponent()
            let baseName = storeURL.deletingPathExtension().lastPathComponent
            let siblings = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
            return siblings.filter { $0.lastPathComponent.hasPrefix(baseName) || $0.lastPathComponent.hasPrefix(".\(baseName)") }
        }
    }

    private static func removableCacheItems() -> [URL] {
        guard let cachesDirectory = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return [] }
        return contents(of: cachesDirectory).filter { !protectedCacheFolderNames.contains($0.lastPathComponent) }
    }

    private static func temporaryItems() -> [URL] {
        contents(of: FileManager.default.temporaryDirectory)
    }

    private static func contents(of directory: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
    }

    /// Size of a file, or of everything inside a folder.
    static func allocatedSize(of url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey]
        guard let values = try? url.resourceValues(forKeys: keys) else { return 0 }
        guard values.isDirectory == true else {
            return Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? 0)
        }
        let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys))
        var total: Int64 = 0
        while let fileURL = enumerator?.nextObject() as? URL {
            let fileValues = try? fileURL.resourceValues(forKeys: keys)
            total += Int64(fileValues?.totalFileAllocatedSize ?? fileValues?.fileAllocatedSize ?? 0)
        }
        return total
    }
}
