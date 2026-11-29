import Foundation

public enum GenerationState: String, Codable, Sendable { case queued, generating, ready, failed, cancelled }
public enum PrintState: String, Codable, Sendable { case waiting, queued, submitting, submitted, needsReview, failed, printed, cancelled }

public struct CharacterConcept: Codable, Sendable, Equatable {
    public let title: String
    public let imagePrompt: String
    public init(title: String, imagePrompt: String) { self.title = title; self.imagePrompt = imagePrompt }
}

public struct GuestJob: Codable, Identifiable, Sendable, Equatable {
    public let id: UUID
    public let number: Int
    public let name: String
    public let fact: String
    public let createdAt: Date
    // Optional on disk so manifests from before test mode remain event submissions.
    private let testSubmission: Bool?
    public var isTest: Bool { testSubmission == true }
    public var generation: GenerationState = .queued
    public var printing: PrintState = .waiting
    public var generationAttempts = 0
    public var printAttempts = 0
    public var readyAt: Date?
    public var printQueuedAt: Date?
    public var generationError: String?
    public var printError: String?
    public init(id: UUID = UUID(), number: Int, name: String, fact: String, createdAt: Date = Date(), isTest: Bool = false) {
        self.id = id; self.number = number; self.name = name; self.fact = fact; self.createdAt = createdAt
        self.testSubmission = isTest ? true : nil
    }
    public mutating func recover(cardExists: Bool) {
        if generation == .generating {
            if cardExists { generation = .ready; queueInitialPrint(); readyAt = readyAt ?? Date(); printQueuedAt = printQueuedAt ?? readyAt }
            else { generation = .failed; generationError = "Generation stopped. Retry to continue from the saved files." }
        }
        if printing == .submitting {
            printing = .needsReview; printError = "Interrupted print; check the printer before reprinting."
        }
        if generation == .ready && !cardExists {
            generation = .failed; generationError = "The card file is missing or damaged. Retry to restore it. The app will keep its previous print status."
        }
    }
    public mutating func queueInitialPrint() {
        // Restoring a missing card must not repeat a submitted, cancelled or confirmed print.
        if !isTest && printing == .waiting { printing = .queued }
    }
}

public enum AlterEgoError: LocalizedError {
    case invalid(String), api(Int, String), missingOutput, unsupported(String)
    public var errorDescription: String? {
        switch self {
        case .invalid(let s), .unsupported(let s): return s
        case .api(let code, let message): return "API \(code): \(message)"
        case .missingOutput: return "The model returned no usable output."
        }
    }
}

public struct PipelineConfig: Sendable {
    public var textModel = "gpt-6-luna"
    public var imageModel = "gpt-image-2.6-flare"
    public var quality = "medium"
    public var houseStyle = """
    Draw a whimsical character illustration for a Southwind Labs Christmas party card. Combine mid-century science-fiction illustration with the humor of a picture book. Build the scene around one impossible thing from the character concept. It could be a handmade contraption that cannot work, a hobby taken to an absurd scale or a small creature with a job of its own. Pick what fits this person. Include a smaller visual joke that rewards a closer look. Leave clear space around the face. Avoid generic astronauts, military uniforms and solemn hero poses.

    Use midnight blue, warm ivory, cranberry red and gold, with printed texture and clear shapes. Preserve the person's face, skin tone, age, hair, glasses and facial hair from the selfie. Exaggerate the props and surroundings, not the face. Show the person waist-up in a vertical 2:3 composition. Keep their face large, near the upper center, with room above the head. Add small Christmas details without putting everyone in a Santa costume. Draw the artwork only. Do not include letters, numbers, logos, card frames or borders.
    """
    public init() {}
}

public enum QueuePolicy {
    public static func nextGeneration(_ jobs: [GuestJob], active: Int, limit: Int = 3) -> [GuestJob] {
        Array(jobs.filter { $0.generation == .queued }.sorted { $0.number < $1.number }.prefix(max(0, limit - active)))
    }
    public static func nextPrint(_ jobs: [GuestJob]) -> GuestJob? {
        jobs.filter { !$0.isTest && $0.generation == .ready && $0.printing == .queued }.sorted {
            let a = $0.printQueuedAt ?? $0.readyAt ?? $0.createdAt
            let b = $1.printQueuedAt ?? $1.readyAt ?? $1.createdAt
            return a == b ? $0.number < $1.number : a < b
        }.first
    }
}
