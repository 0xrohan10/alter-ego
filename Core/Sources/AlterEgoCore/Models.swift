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
    Paint a whimsical character as a traditional oil portrait. Use the treatment of an old formal commissioned portrait: warm directional light, deep soft shadows, rich muted colors, visible brushwork, glazed paint and a subtle canvas texture. Render the face with lifelike painted detail, not a cartoon, flat poster, photograph or glossy 3D illustration. Use restrained antique gold, dark blue, warm brown and ivory where they fit the subject. Keep the background simple and atmospheric, with dark paneling or loosely painted surroundings rather than a busy scene.

    Keep the formal portrait treatment while making the character's situation gently absurd. Preserve the role, activity, equipment and setting in the character concept. Show one clear impossible prop or visual joke, not several competing jokes. Do not replace the concept with an unrelated occupation. Clothing must fit this person's concept. Do not dress everyone as an admiral or add medals simply because the painting is formal. Military clothing is appropriate when the concept calls for it. Keep the scene non-graphic.

    Preserve the person's face, skin tone, age, hair, glasses and facial hair from the selfie. Do not age them to match an antique portrait. Exaggerate the props, not their facial anatomy. Show the person waist-up in a vertical 2:3 composition. Keep their face large, near the upper center, with room above the head and clear space around it.

    Christmas is optional and understated: at most one small detail, such as a sprig of holly on a lapel. No piles of presents, garlands, bauble clusters, strings of lights, snowfall overlays or Santa costumes. Do not turn equipment into Christmas decorations. Paint the artwork only. Do not include letters, numbers, logos, an ornate picture frame, card frames or borders.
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
