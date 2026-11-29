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
                        checkInInteraction(width: max(260, width), compact: compact)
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
        .fullScreenCover(isPresented: $cameraOpen) {
            CameraView { image in
                cameraOpen = false
                if let image { photo = image; cameraError = nil }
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
    }
    private var masthead: some View {
        HStack(spacing: 20) {
            Spacer()
            if manager.testMode { Text("TEST MODE").font(.caption.weight(.semibold)).foregroundStyle(Theme.brass) }
            Button { nameFocused = false; factFocused = false; speech.cancel(); settingsOpen = true } label: {
                Image(systemName: "gearshape").font(.system(size: 20))
                    .frame(width: 48, height: 48).foregroundStyle(Theme.muted)
            }.buttonStyle(.plain).accessibilityLabel("Settings")
        }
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
            if step == 0 {
                Text("OpenAI processes your selfie and fact.")
                    .font(.footnote).foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(width: width)
        .animation(.easeInOut(duration: 0.16), value: step)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Step \(step + 1) of 3")
        .accessibilityIdentifier("check-in-card")
    }
    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 12) {
            if submissionNotice {
                Label("Submitted", systemImage: "checkmark.circle")
                    .font(.subheadline).foregroundStyle(Theme.cream)
            }
            HStack(spacing: 16) {
                TextField("First name", text: $name, prompt: Text("First name").foregroundColor(Theme.ink.opacity(0.55)))
                    .font(.system(size: nameSize, weight: .medium)).foregroundStyle(Theme.ink)
                    .tint(Theme.action)
                    .textContentType(.givenName).textInputAutocapitalization(.words).submitLabel(.next).focused($nameFocused)
                    .frame(minHeight: 80).padding(.leading, 24)
                    .accessibilityLabel("First name")
                    .onSubmit { if !cleanName.isEmpty && manager.canSubmit { advance() } }
                nextArrow.padding(.trailing, 14)
            }
            .background(Theme.cream, in: RoundedRectangle(cornerRadius: 8))
            if !manager.canSubmit { Text(manager.storageProblem ?? "Host setup needed.").font(.footnote).foregroundStyle(Theme.brass) }
        }
    }
    private func factStep(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 16) {
            Text("One fact about you").font(.title2.weight(.semibold))
            Button {
                factFocused = false
                if speech.isRecording { speech.stop() } else { Task { await speech.start() } }
            } label: {
                HStack(spacing: 10) {
                    if speech.isPreparing || speech.isFinishing { ProgressView().tint(Theme.ink) }
                    else { Image(systemName: speech.isRecording ? "stop.fill" : "mic") }
                    Text(speech.isRecording ? "Stop · \(speech.seconds)s" : speech.isFinishing ? "Finishing…" : speech.isPreparing ? "Preparing…" : "Record")
                        .monospacedDigit()
                }
                .font(.headline).frame(minHeight: 48)
                .foregroundStyle(speech.isRecording ? Theme.crimson : Theme.ink)
            }.buttonStyle(.plain).disabled(speech.isPreparing || speech.isFinishing)
                .accessibilityLabel(speech.isRecording ? "Stop recording" : "Record your fact")
            HStack(alignment: .bottom, spacing: 16) {
                TextField("Or type your fact", text: $speech.transcript, prompt: Text("Or type your fact").foregroundColor(Theme.ink.opacity(0.55)), axis: .vertical)
                    .font(.title3).lineLimit(compact ? 1...2 : 2...4).focused($factFocused)
                    .disabled(speech.isRecording || speech.isFinishing || speech.isPreparing)
                    .modifier(PaperInputStyle(focused: factFocused))
                nextArrow
            }
            if let error = speech.error { Text(error).font(.footnote).foregroundStyle(Theme.crimson) }
        }
        .padding(24).foregroundStyle(Theme.ink)
        .background(Theme.cream, in: RoundedRectangle(cornerRadius: 8))
    }
    private func selfieStep(photoWidth: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { openCamera() } label: {
                ZStack {
                    Rectangle().fill(Theme.cream)
                    if let photo {
                        Image(uiImage: photo).resizable().scaledToFit()
                        VStack { Spacer(); HStack { Spacer(); Text("Retake").font(.subheadline.weight(.medium)).padding(10).background(Theme.cream) } }.padding(8)
                    } else {
                        VStack(spacing: 12) {
                            Image(systemName: "camera").font(.system(size: 30, weight: .light))
                            Text("Take a selfie").font(.body)
                        }
                    }
                }.aspectRatio(SelfieFraming.aspectRatio, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 4))
            }.buttonStyle(.plain).foregroundStyle(Theme.ink).frame(width: photoWidth).frame(maxWidth: .infinity)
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
