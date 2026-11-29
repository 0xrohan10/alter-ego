import Foundation

public struct JobStore: Sendable {
    private static let stagingPrefix = ".new-job-"
    public let root: URL
    public init(root: URL) throws {
        self.root = root
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }
    public func directory(_ id: UUID) -> URL { root.appendingPathComponent(id.uuidString, isDirectory: true) }
    public func file(_ id: UUID, _ name: String) -> URL { directory(id).appendingPathComponent(name) }
    public func create(_ job: GuestJob, selfie: Data) throws {
        let fm = FileManager.default
        let staging = root.appendingPathComponent(Self.stagingPrefix + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: staging, withIntermediateDirectories: false)
        do {
            try selfie.write(to: staging.appendingPathComponent("selfie.jpg"), options: .atomic)
            try writeManifest(job, to: staging.appendingPathComponent("job.json"))
            try fm.moveItem(at: staging, to: directory(job.id))
        } catch {
            try? fm.removeItem(at: staging)
            throw error
        }
    }
    public func save(_ job: GuestJob) throws {
        try writeManifest(job, to: file(job.id, "job.json"))
    }
    private func writeManifest(_ job: GuestJob, to url: URL) throws {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(job).write(to: url, options: .atomic)
    }
    public func load() throws -> (jobs: [GuestJob], warnings: [String]) {
        let fm = FileManager.default
        var jobs: [GuestJob] = []; var warnings: [String] = []
        // The app loads once, before it can accept any new jobs.
        for dir in try fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) {
            let name = dir.lastPathComponent
            if name.hasPrefix(Self.stagingPrefix),
               UUID(uuidString: String(name.dropFirst(Self.stagingPrefix.count))) != nil,
               let values = try? dir.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
               values.isDirectory == true, values.isSymbolicLink == false {
                try? fm.removeItem(at: dir)
                continue
            }
            guard let id = UUID(uuidString: name) else { continue }
            do {
                var job = try JSONDecoder().decode(GuestJob.self, from: Data(contentsOf: file(id, "job.json")))
                guard job.id == id else { throw AlterEgoError.invalid("Job ID mismatch") }
                let previous = job
                job.recover(cardExists: CardRenderer.isValidCard(at: file(id, "card.jpg")))
                if job != previous { try save(job) }
                if job.generation == .ready || job.generation == .cancelled {
                    try? fm.removeItem(at: file(id, "selfie.jpg"))
                }
                jobs.append(job)
            } catch { warnings.append("Could not recover \(id.uuidString.prefix(8)): \(error.localizedDescription)") }
        }
        return (jobs.sorted { $0.number < $1.number }, warnings)
    }
}
