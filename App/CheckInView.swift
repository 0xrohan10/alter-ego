import SwiftUI
import AVFoundation
import PhotosUI
import UIKit
import AlterEgoCore

@MainActor struct CheckInView: View {
    @ObservedObject var manager: JobManager
    @StateObject private var speech = SpeechService()
    @State private var step = 0
    @State private var name = ""
    @State private var photo: UIImage?
    @State private var capturedPhoto: UIImage?
    @State private var cameraOpen = false
    @State private var cameraError: String?
    @State private var settingsOpen = false
    @State private var submissionNotice = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title) private var nameSize = 34
    @State private var submitError: String?
    @State private var selectedPhoto: PhotosPickerItem?
    @FocusState private var nameFocused: Bool
    @FocusState private var factFocused: Bool
    private var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var cleanFact: String { speech.transcript.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ZStack {
            StarryNightBackdrop(isPaused: settingsOpen || cameraOpen)
            VStack(spacing: 0) {
                masthead.padding(.horizontal, 32).padding(.top, 8)
                GeometryReader { geometry in
                    let compact = geometry.size.height < 650 || dynamicTypeSize.isAccessibilitySize
                    let width = min(560, geometry.size.width - 64)
                    ScrollView {
                        Group {
                            if submissionNotice {
                                confirmation.transition(.opacity)
                            } else {
                                checkInInteraction(width: max(260, width), compact: compact)
                                    .transition(.opacity)
                            }
                        }
                        .animation(.easeInOut(duration: 0.16), value: submissionNotice)
                        .frame(maxWidth: .infinity, minHeight: max(0, geometry.size.height - 48))
                        .padding(.horizontal, 24).padding(.vertical, 24)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
            }
        }
        .foregroundStyle(Theme.cream)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $settingsOpen) { SettingsSheet(manager: manager).presentationDetents([.large]) }
        .fullScreenCover(isPresented: $cameraOpen, onDismiss: {
            if let capturedPhoto { photo = capturedPhoto; cameraError = nil }
            capturedPhoto = nil
        }) {
            CameraView { image in
                capturedPhoto = image
                cameraOpen = false
            }.ignoresSafeArea()
        }
        .onChange(of: selectedPhoto) { _, item in
            guard let item else { return }
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                guard selectedPhoto == item else { return }
                if let data, let normalized = try? SelfieFraming.jpeg(from: data), let image = UIImage(data: normalized) { photo = image; cameraError = nil }
                else { cameraError = "Could not load the photo." }
            }
        }
        .onChange(of: name) { _, value in if !value.isEmpty { submissionNotice = false }; if value.count > 40 { name = String(value.prefix(40)) } }
        .onChange(of: speech.transcript) { _, value in if value.count > 600 { speech.transcript = String(value.prefix(600)) } }
        .onChange(of: scenePhase) { _, phase in if phase != .active { speech.cancel() } }
        .task(id: submissionNotice) {
            guard submissionNotice else { return }
            do { try await Task.sleep(for: .seconds(3)) }
            catch { return }
            submissionNotice = false
        }
    }
    private var masthead: some View {
        HStack(spacing: 20) {
            Spacer()
            if let status = kioskStatus {
                Text(status).font(.caption.weight(.semibold)).foregroundStyle(Theme.brass)
            }
            Button { nameFocused = false; factFocused = false; speech.cancel(); settingsOpen = true } label: {
                Image(systemName: "gearshape").font(.system(size: 20))
                    .frame(width: 48, height: 48).foregroundStyle(Theme.muted)
            }.buttonStyle(.plain).accessibilityLabel("Settings")
        }
    }
    private var kioskStatus: String? {
        if manager.testMode { return "TEST MODE" }
        if !manager.printerConfigured { return "No printer selected" }
        let needsReview = manager.jobs.contains {
            !$0.isTest && ($0.printing == .needsReview || $0.printing == .failed)
        }
        if manager.printPaused { return needsReview ? "Printing paused · check printer" : "Printing paused" }
        return needsReview ? "Check printer" : nil
    }
    private func checkInInteraction(width: CGFloat, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Group {
                switch step {
                case 0: nameStep
                case 1: factStep(compact: compact)
                default: selfieStep(photoWidth: compact ? 140 : 240)
                }
            }
            .id(step)
            .transition(.opacity)
            if step > 0 { actions }
        }
        .frame(width: width)
        .animation(.easeInOut(duration: 0.16), value: step)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Step \(step + 1) of 3")
        .accessibilityIdentifier("check-in-card")
    }
    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 16) {
                TextField("First name", text: $name, prompt: Text("First name").foregroundColor(Theme.cream.opacity(0.65)))
                    .font(.system(size: nameSize, weight: .medium)).foregroundStyle(Theme.cream)
                    .tint(Theme.cream)
                    .textContentType(.givenName).textInputAutocapitalization(.words).submitLabel(.next).focused($nameFocused)
                    .frame(minHeight: 80)
                    .modifier(NightInputStyle(focused: nameFocused))
                    .accessibilityLabel("First name")
                    .onSubmit { if !cleanName.isEmpty && manager.canSubmit { advance() } }
                nextArrow
            }
            if !manager.canSubmit { Text(manager.storageProblem ?? "Host setup needed.").font(.footnote).foregroundStyle(Theme.brass) }
        }
    }
    private var confirmation: some View {
        VStack(spacing: 24) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 48, weight: .light))
                .modifier(ConfirmationEntrance())
            VStack(spacing: 12) {
                Text("You're all set").font(.largeTitle.weight(.semibold))
                Text("Your card is being made.\nCollect it when it prints.")
                    .font(.title3).multilineTextAlignment(.center)
            }
            Button("Next guest") { submissionNotice = false }
                .buttonStyle(PrimaryButtonStyle())
        }
        .foregroundStyle(Theme.cream)
        .frame(maxWidth: 560)
    }
    private func factStep(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 16) {
            Text("One fact about you").font(.title2.weight(.semibold))
            Button {
                factFocused = false
                if speech.isRecording { speech.stop() } else { Task { await speech.start() } }
            } label: {
                HStack(spacing: 10) {
                    if speech.isPreparing || speech.isFinishing { ProgressView().tint(Theme.cream) }
                    else { Image(systemName: speech.isRecording ? "stop.fill" : "mic") }
                    Text(speech.isRecording ? "Stop · \(speech.seconds)s" : speech.isFinishing ? "Finishing…" : speech.isPreparing ? "Preparing…" : "Record")
                        .monospacedDigit()
                    if speech.isRecording {
                        Circle().fill(Theme.brass).frame(width: 8, height: 8)
                            .phaseAnimator([false, true]) { indicator, bright in
                                indicator.scaleEffect(bright ? 1 : 0.85)
                                    .opacity(bright ? 1 : 0.5)
                            } animation: { _ in .easeInOut(duration: 0.8) }
                    }
                }
                .font(.headline).frame(minHeight: 48)
                .foregroundStyle(speech.isRecording ? Theme.brass : Theme.cream)
            }.buttonStyle(.plain).disabled(speech.isPreparing || speech.isFinishing)
                .accessibilityLabel(speech.isRecording ? "Stop recording" : "Record your fact")
            HStack(alignment: .bottom, spacing: 16) {
                TextField("Or type your fact", text: $speech.transcript, prompt: Text("Or type your fact").foregroundColor(Theme.cream.opacity(0.65)), axis: .vertical)
                    .font(.title3).lineLimit(compact ? 1...2 : 2...4).focused($factFocused)
                    .disabled(speech.isRecording || speech.isFinishing || speech.isPreparing)
                    .modifier(NightInputStyle(focused: factFocused))
                nextArrow
            }
            if let error = speech.error { Text(error).font(.footnote).foregroundStyle(Theme.brass) }
        }
        .foregroundStyle(Theme.cream)
    }
    private func selfieStep(photoWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { openCamera() } label: {
                ZStack {
                    Rectangle().fill(Theme.deep.opacity(0.7))
                    if let photo {
                        Image(uiImage: photo).resizable().scaledToFit()
                            .id(ObjectIdentifier(photo))
                            .transition(.opacity)
                        VStack { Spacer(); HStack { Spacer(); Text("Retake").font(.subheadline.weight(.medium)).padding(10).background(Theme.deep) } }.padding(8)
                    } else {
                        VStack(spacing: 12) {
                            Image(systemName: "camera").font(.system(size: 30, weight: .light))
                            Text("Take a selfie").font(.body)
                        }
                    }
                }
                .animation(.easeInOut(duration: 0.16), value: photo.map { ObjectIdentifier($0) })
                .aspectRatio(SelfieFraming.aspectRatio, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.cream.opacity(0.3), lineWidth: 1))
            }.buttonStyle(.plain).foregroundStyle(Theme.cream).frame(width: photoWidth).frame(maxWidth: .infinity)
            #if targetEnvironment(simulator)
            PhotosPicker(selection: $selectedPhoto, matching: .images) { Label("Choose a test photo", systemImage: "photo") }.foregroundStyle(Theme.action)
            #endif
            if let cameraError { Text(cameraError).font(.footnote).foregroundStyle(Theme.brass) }
            if let submitError { Text(submitError).font(.footnote).foregroundStyle(Theme.brass) }
        }
    }
    private var actions: some View {
        HStack(spacing: 16) {
            if step > 0 {
                Button {
                    if step == 1 { speech.reset() }
                    step -= 1
                } label: { Text("Back").font(.body).frame(minWidth: 48, minHeight: 48) }
                    .buttonStyle(.plain).foregroundStyle(Theme.cream.opacity(0.8))
            }
            Spacer(minLength: 0)
            if step == 2 {
                Button(manager.testMode ? "Generate test card" : "Create my card", action: advance)
                    .buttonStyle(PrimaryButtonStyle()).disabled(actionDisabled)
            }
        }
    }
    private var nextArrow: some View {
        Button(action: advance) {
            Image(systemName: "arrow.right").font(.system(size: 20, weight: .semibold)).frame(width: 20, height: 20)
        }
        .buttonStyle(PrimaryButtonStyle()).disabled(actionDisabled)
        .accessibilityLabel("Next")
    }
    private var actionDisabled: Bool {
        switch step {
        case 0: return cleanName.isEmpty || !manager.canSubmit
        case 1: return cleanFact.isEmpty || speech.isRecording || speech.isPreparing || speech.isFinishing
        default: return photo == nil || !manager.canSubmit
        }
    }
    private func advance() {
        guard !actionDisabled else { return }
        nameFocused = false; factFocused = false
        if step < 2 { step += 1 } else { submit() }
    }
    private func openCamera() {
        guard AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) != nil else { cameraError = "Front camera unavailable. Check this iPad's camera."; return }
        Task {
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if granted { cameraError = nil; cameraOpen = true }
            else { cameraError = "Camera permission is disabled. Enable it in iPad Settings." }
        }
    }
    private func submit() {
        guard let photo, let data = CameraView.jpeg(photo) else { submitError = "Please take another photo."; return }
        do {
            let job = try manager.add(name: cleanName, fact: cleanFact, selfie: data)
            reset(); submissionNotice = true
            if job.isTest { submissionNotice = false; settingsOpen = true }
        } catch { submitError = error.localizedDescription }
    }
    private func reset() { speech.reset(); name = ""; photo = nil; selectedPhoto = nil; submitError = nil; cameraError = nil; step = 0 }
}

private struct ConfirmationEntrance: ViewModifier {
    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(appeared ? 1 : 0.9)
            .opacity(appeared ? 1 : 0)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.16)) { appeared = true }
            }
    }
}
