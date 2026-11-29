import Foundation
import OSLog

public struct PipelineMetrics: Codable, Sendable {
    public var conceptSeconds: Double = 0
    public var imageSeconds: Double = 0
    public var renderingSeconds: Double = 0
    public var totalSeconds: Double = 0
    public var textModel: String
    public var imageModel: String
    public var quality: String
    public var demo: Bool
}

public enum PipelineStage: String, Sendable { case concept, portrait, card }

// Each job owns an actor. Synchronous decoding, disk I/O and rendering stay off the UI actor.
public actor CharacterPipeline {
    private enum ArtworkInput {
        case saved(Data)
        case selfie(Data)
    }

    public let client: OpenAIClient
    public let config: PipelineConfig
    public init(client: OpenAIClient, config: PipelineConfig = .init()) { self.client = client; self.config = config }
    public func run(name: String, fact: String, number: Int, directory: URL, demo: Bool = false, through stage: PipelineStage = .card, requireCardMetrics: Bool = true) async throws -> PipelineMetrics {
        let clock = Date()
        var metrics = PipelineMetrics(textModel: config.textModel, imageModel: config.imageModel, quality: config.quality, demo: demo)
        let conceptURL = directory.appendingPathComponent("concept.json")
        let avatarURL = directory.appendingPathComponent("avatar.jpg")
        let selfieURL = directory.appendingPathComponent("selfie.jpg")
        let encoder = JSONEncoder(); encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        func finish() throws -> PipelineMetrics {
            metrics.totalSeconds = Date().timeIntervalSince(clock)
            do {
                try encoder.encode(metrics).write(to: directory.appendingPathComponent("metrics.json"), options: .atomic)
            } catch {
                if stage != .card || requireCardMetrics { throw error }
                Logger(subsystem: "io.southwindlabs.alterego", category: "generation").warning("Could not save card timing metrics.")
            }
            return metrics
        }

        let recovery = "Check whether the card already printed before starting a new check-in."
        let savedConcept: CharacterConcept?
        let conceptReadStart = Date()
        if let data = try readCheckpoint(at: conceptURL) {
            guard let value = try? JSONDecoder().decode(CharacterConcept.self, from: data),
                  !value.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !value.imagePrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw AlterEgoError.invalid("The saved character concept is damaged. \(recovery)")
            }
            savedConcept = value
        } else {
            savedConcept = nil
        }
        metrics.conceptSeconds = Date().timeIntervalSince(conceptReadStart)

        let artworkReadStart = Date()
        let savedArtwork = stage == .concept && savedConcept != nil ? nil : try readCheckpoint(at: avatarURL)
        if savedArtwork != nil && savedConcept == nil {
            throw AlterEgoError.invalid("The saved artwork has no matching character concept. \(recovery)")
        }
        let artworkInput: ArtworkInput?
        if stage == .concept {
            artworkInput = nil
        } else if let data = savedArtwork {
            guard CardRenderer.canDecodeArtwork(data) else {
                throw AlterEgoError.invalid("The saved artwork is damaged. \(recovery)")
            }
            artworkInput = .saved(data)
        } else {
            guard let data = try readCheckpoint(at: selfieURL) else {
                throw AlterEgoError.invalid("The original selfie is missing. \(recovery)")
            }
            artworkInput = .selfie(data)
        }
        if artworkInput != nil {
            metrics.imageSeconds = Date().timeIntervalSince(artworkReadStart)
        }

        let conceptStart = Date()
        let concept: CharacterConcept
        if let savedConcept {
            concept = savedConcept
        } else {
            if demo { concept = .init(title: "Keeper of Borrowed Tuesdays", imagePrompt: "A clockmaker winds a pocket watch large enough to hold a winter garden. A tiny fox collects the loose minutes in a teacup.") }
            else { concept = try await client.concept(fact: fact, model: config.textModel, usageURL: directory.appendingPathComponent("concept-usage.json")) }
            try encoder.encode(concept).write(to: conceptURL, options: .atomic)
        }
        metrics.conceptSeconds += Date().timeIntervalSince(conceptStart)
        guard let artworkInput else { return try finish() }
        let prompt = config.houseStyle + "\nCharacter concept: " + concept.imagePrompt
        try Data(prompt.utf8).write(to: directory.appendingPathComponent("prompt.txt"), options: .atomic)
        try Task.checkCancellation()
        let imageStart = Date()
        let avatar: Data
        switch artworkInput {
        case .saved(let data):
            avatar = data
        case .selfie(let selfie):
            avatar = demo ? selfie : try await client.portrait(selfie: selfie, prompt: prompt, config: config, usageURL: directory.appendingPathComponent("image-usage.json"))
            guard CardRenderer.canDecodeArtwork(avatar) else {
                throw AlterEgoError.invalid("Could not read the new artwork. Retry generation.")
            }
            try avatar.write(to: avatarURL, options: .atomic)
        }
        metrics.imageSeconds += Date().timeIntervalSince(imageStart)
        if stage == .portrait { return try finish() }
        try Task.checkCancellation()
        let t3 = Date()
        try CardRenderer.render(name: name, title: concept.title, number: number, artwork: avatar, directory: directory)
        metrics.renderingSeconds = Date().timeIntervalSince(t3)
        return try finish()
    }

    private func readCheckpoint(at url: URL) throws -> Data? {
        do { return try Data(contentsOf: url) }
        catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return nil
        }
    }
}
