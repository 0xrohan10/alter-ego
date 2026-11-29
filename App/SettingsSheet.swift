import SwiftUI
import UIKit
import AlterEgoCore

@MainActor struct SettingsSheet: View {
    @ObservedObject var manager: JobManager
    @Environment(\.dismiss) private var dismiss
    @State private var key = ""
    @State private var share: ExportBatch?
    @State private var preview: CardPreview?
    @State private var confirmRemove = false
    @State private var reprintJob: GuestJob?
    var body: some View {
        NavigationStack {
            List {
                if let problem = manager.storageProblem { Section("Could not save jobs") { Text(problem).foregroundStyle(.orange) } }
                if let message = manager.message { Section { HStack(alignment: .top) { Text(message).font(.subheadline); Spacer(); Button("Clear") { manager.message = nil }.buttonStyle(.borderless) } } }
                Section {
                    Toggle("Test mode", isOn: Binding(get: { manager.testMode }, set: { manager.setTestMode($0) }))
                        .disabled(manager.isPrinting)
                    Text("Tests cost money and never print.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Event API key") {
                    LabeledContent("Status", value: manager.keyConfigured ? "Stored in Keychain" : "Not configured")
                    SecureField("Paste your OpenAI API key", text: $key).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button("Save key") { manager.configureKey(key); key = "" }.disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if manager.keyConfigured { Button("Remove key", role: .destructive) { confirmRemove = true } }
                    Text("\(manager.generationAttempts)/90 generation attempts").font(.caption).foregroundStyle(.secondary)
                }
                Section("Printer") {
                    Text(manager.printerName)
                    Button("Choose printer") { manager.choosePrinter() }.disabled(manager.isPrinting || manager.isChoosingPrinter)
                    Button("Test print") { manager.testPrint() }.disabled(manager.testMode || !manager.printerConfigured || manager.isPrinting || manager.isChoosingPrinter)
                    Toggle("Pause printing", isOn: Binding(get: { manager.printPaused }, set: { manager.setPrintPaused($0) }))
                    Button("Export cards") {
                        do { let urls = try manager.exportPending(); if urls.isEmpty { manager.message = "No cards to export." } else { share = ExportBatch(urls: urls) } }
                        catch { manager.message = error.localizedDescription }
                    }.disabled(!manager.printPaused || manager.isPrinting)
                    if !manager.printPaused { Text("Pause printing to export cards.").font(.caption).foregroundStyle(.secondary) }
                }
                Section("Jobs · \(manager.jobs.count)") {
                    if manager.jobs.isEmpty { Text("No jobs yet.").foregroundStyle(.secondary) }
                    ForEach(manager.jobs.reversed()) { job in jobRow(job) }
                }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { key = ""; dismiss() } } }
            .confirmationDialog("Remove the stored API key?", isPresented: $confirmRemove, titleVisibility: .visible) { Button("Remove key", role: .destructive) { manager.removeKey() } }
            .confirmationDialog("Print another copy?", isPresented: Binding(get: { reprintJob != nil }, set: { if !$0 { reprintJob = nil } }), titleVisibility: .visible) {
                if let job = reprintJob { Button("Print card #\(job.number)") { manager.reprint(job.id); reprintJob = nil } }
            } message: { Text("Check whether this card has already printed.") }
            .sheet(item: $share) { batch in ActivityView(items: batch.urls) }
            .sheet(item: $preview) { card in
                NavigationStack {
                    Group {
                        if let image = UIImage(contentsOfFile: card.url.path) { Image(uiImage: image).resizable().scaledToFit().padding(20) }
                        else { Text("Could not open the card.") }
                    }
                    .navigationTitle("Card")
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { preview = nil } } }
                }
            }
        }.tint(Theme.brass)
    }
    private func jobRow(_ job: GuestJob) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(String(format: "%03d", job.number)).font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary).padding(.top, 4)
            VStack(alignment: .leading, spacing: 5) {
                Text(job.isTest ? "\(job.name) · Test" : job.name).font(.headline)
                Text(status(job)).font(.subheadline).foregroundStyle(job.generation == .failed || job.printing == .needsReview ? Color.orange : .secondary)
                if let error = job.generationError ?? job.printError { Text(error).font(.caption).foregroundStyle(.orange).lineLimit(3) }
                if job.isTest && job.generation == .ready {
                    Button("View card") { if let url = manager.cardURL(job.id) { preview = CardPreview(url: url) } }
                        .buttonStyle(.borderless)
                }
            }
            Spacer()
            if !(job.isTest && job.generation == .ready) {
                Menu {
                    if job.generation == .failed { Button("Retry generation", systemImage: "arrow.clockwise") { manager.retryGeneration(job.id) } }
                    if [.queued,.failed].contains(job.generation) { Button(role: .destructive) { manager.cancelGeneration(job.id) } label: { Label("Cancel generation", systemImage: "xmark") } }
                    if job.generation == .ready {
                        Button("View card", systemImage: "photo") { if let url = manager.cardURL(job.id) { preview = CardPreview(url: url) } }
                        if !job.isTest && job.printing != .submitting {
                            if job.printing != .queued { Button("Print another copy", systemImage: "printer") { reprintJob = job } }
                            if job.printing != .printed { Button("Mark as printed", systemImage: "checkmark") { manager.markPrinted(job.id) } }
                            if job.printing == .queued { Button(role: .destructive) { manager.cancelPrint(job.id) } label: { Label("Cancel print", systemImage: "xmark") } }
                        }
                    }
                } label: { Image(systemName: "ellipsis.circle").font(.title2).frame(width: 44, height: 38) }
                .disabled(job.generation == .generating || job.generation == .cancelled)
            }
        }.padding(.vertical, 4)
    }
    private func status(_ job: GuestJob) -> String {
        switch job.generation {
        case .queued: return "Waiting to generate"
        case .generating: return "Creating artwork"
        case .failed: return "Generation failed"
        case .cancelled: return "Cancelled"
        case .ready:
            if job.isTest { return "Ready" }
            switch job.printing {
            case .waiting, .queued: return "Ready to print"
            case .submitting: return "Sending to AirPrint"
            case .submitted: return "Sent to printer"
            case .needsReview, .failed: return "Check printer before retrying"
            case .printed: return "Printed"
            case .cancelled: return "Print cancelled"
            }
        }
    }
    private struct ExportBatch: Identifiable { let id = UUID(); let urls: [URL] }
    private struct CardPreview: Identifiable { let id = UUID(); let url: URL }
}
struct ActivityView: UIViewControllerRepresentable {
    let items: [URL]
    func makeUIViewController(context: Context) -> UIActivityViewController { UIActivityViewController(activityItems: items, applicationActivities: nil) }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
