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
    @State private var submitError: String?
    @State private var selectedPhoto: PhotosPickerItem?
    @FocusState private var nameFocused: Bool
    @FocusState private var factFocused: Bool
    private var cleanName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var cleanFact: String { speech.transcript.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ZStack {
            OrbitalBackdrop()
            VStack(spacing: 0) {
                masthead.padding(.horizontal, 28).padding(.top, 16).padding(.bottom, 14)
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        KioskStepIndicator(step: step).padding(.bottom, 10)
                        switch step {
                        case 0: nameStep
                        case 1: factStep
                        default: selfieStep
                        }
                    }
                    .frame(maxWidth: 630, alignment: .leading)
                    .padding(.horizontal, 28).padding(.vertical, 35)
                    .frame(maxWidth: .infinity)
                }.scrollDismissesKeyboard(.interactively)
                if manager.testMode {
                    Text("TEST MODE").font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(Theme.brass).padding(.bottom, 24)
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
        HStack(alignment: .center) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().stroke(Theme.brass.opacity(0.7), lineWidth: 1).frame(width: 42, height: 42)
                    Image(systemName: "sparkle").font(.system(size: 22, weight: .light)).foregroundStyle(Theme.brass)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("SOUTHWIND LABS").font(.system(size: 12, weight: .bold, design: .monospaced)).tracking(2)
                    Text("CHRISTMAS 2026").font(.system(size: 10, weight: .medium, design: .monospaced)).tracking(0.7).foregroundStyle(Theme.muted)
                }
            }
            Spacer()
            Button { speech.cancel(); settingsOpen = true } label: {
                Image(systemName: "gearshape").font(.system(size: 23, weight: .regular))
                    .frame(width: 48, height: 48).foregroundStyle(Theme.muted)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
            }.buttonStyle(.plain).accessibilityLabel("Settings")
        }
    }
    private func heading(_ title: String) -> some View {
        Text(title).font(.system(size: 62, weight: .regular, design: .serif)).tracking(-2)
            .fixedSize(horizontal: false, vertical: true)
    }
    private var nameStep: some View {
        VStack(alignment: .leading, spacing: 24) {
            if submissionNotice {
                Label("Submitted", systemImage: "checkmark.circle")
                    .font(.body).foregroundStyle(Theme.brass).accessibilityAddTraits(.updatesFrequently)
            }
            heading("What's your name?")
            TextField("First name", text: $name)
                .font(.system(size: 32, weight: .medium)).textContentType(.givenName).textInputAutocapitalization(.words).submitLabel(.next).focused($nameFocused)
                .padding(20).background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
                .onSubmit { if !cleanName.isEmpty && manager.canSubmit { nameFocused = false; step = 1 } }
            Button { nameFocused = false; step = 1 } label: { HStack { Spacer(); Text("Next"); Spacer(); Image(systemName: "arrow.right") } }
                .buttonStyle(PrimaryButtonStyle()).disabled(cleanName.isEmpty || !manager.canSubmit)
            if !manager.canSubmit { Text(manager.storageProblem ?? "Host setup needed.").font(.subheadline).foregroundStyle(Theme.brass) }
            Text("OpenAI processes your selfie and fact.")
                .font(.system(size: 13)).foregroundStyle(Theme.muted).fixedSize(horizontal: false, vertical: true)
        }
    }
    private var factStep: some View {
        VStack(alignment: .leading, spacing: 22) {
            heading("One fact about you.")
            HStack(alignment: .center, spacing: 20) {
                Button {
                    factFocused = false
                    if speech.isRecording { speech.stop() } else { Task { await speech.start() } }
                } label: {
                    ZStack {
                        Circle().fill(speech.isRecording ? Theme.crimson : Theme.cream).frame(width: 86, height: 86)
                        if speech.isPreparing || speech.isFinishing { ProgressView().tint(Theme.midnight) }
                        else { Image(systemName: speech.isRecording ? "stop.fill" : "mic.fill").font(.system(size: 30, weight: .medium)).foregroundStyle(speech.isRecording ? Color.white : Theme.midnight) }
                    }
                }.buttonStyle(.plain).disabled(speech.isPreparing || speech.isFinishing)
                VStack(alignment: .leading, spacing: 6) {
                    Text(speech.isRecording ? "Listening · \(speech.seconds)s" : speech.isFinishing ? "Finishing…" : speech.isPreparing ? "Preparing…" : "Record")
                        .font(.system(size: 22, weight: .semibold))
                }
                Spacer(minLength: 0)
            }.padding(20).background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 16)).overlay(RoundedRectangle(cornerRadius: 16).stroke(Theme.line, lineWidth: 1))
            VStack(alignment: .leading, spacing: 9) {
                TextField("Or type your fact", text: $speech.transcript, axis: .vertical)
                    .font(.system(size: 21)).lineLimit(2...4).focused($factFocused).disabled(speech.isRecording || speech.isFinishing || speech.isPreparing)
                    .padding(16).background(Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line, lineWidth: 1))
                if let error = speech.error { Text(error).font(.subheadline).foregroundStyle(Theme.brass) }
            }
            Button { factFocused = false; step = 2 } label: { HStack { Spacer(); Text("Next"); Spacer(); Image(systemName: "arrow.right") } }
                .buttonStyle(PrimaryButtonStyle()).disabled(cleanFact.isEmpty || speech.isRecording || speech.isPreparing || speech.isFinishing)
            backButton { speech.reset(); step = 0 }
        }
    }
    private var selfieStep: some View {
        VStack(alignment: .leading, spacing: 19) {
            heading("Selfie")
            Button { openCamera() } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 18).fill(Color.white.opacity(0.055))
                    if let photo {
                        Image(uiImage: photo).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 18))
                        VStack { Spacer(); HStack { Spacer(); Label("Retake", systemImage: "camera.rotate").font(.system(size: 15, weight: .semibold)).padding(11).background(Theme.deep.opacity(0.9), in: Capsule()) } }.padding(14)
                    } else {
                        VStack(spacing: 14) {
                            ZStack {
                                Circle().stroke(Theme.brass.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4,6])).frame(width: 100,height: 100)
                                Image(systemName: "camera").font(.system(size: 40, weight: .light)).foregroundStyle(Theme.brass)
                            }
                            Text("Take a selfie").font(.system(size: 22, weight: .semibold))
                        }
                    }
                }.aspectRatio(SelfieFraming.aspectRatio, contentMode: .fit).overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.line, lineWidth: 1))
            }.buttonStyle(.plain).frame(maxWidth: 270).frame(maxWidth: .infinity)
            #if targetEnvironment(simulator)
            PhotosPicker(selection: $selectedPhoto, matching: .images) { Label("Choose a test photo", systemImage: "photo") }.foregroundStyle(Theme.brass)
            #endif
            if let cameraError { Text(cameraError).font(.subheadline).foregroundStyle(Theme.brass) }
            if let submitError { Text(submitError).font(.subheadline).foregroundStyle(Theme.brass) }
            Button { submit() } label: { HStack { Spacer(); Text(manager.testMode ? "Generate test card" : "Create my card"); Spacer(); Image(systemName: "sparkles") } }
                .buttonStyle(PrimaryButtonStyle()).disabled(photo == nil || !manager.canSubmit)
            backButton { step = 1 }
        }
    }
    private func backButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) { Label("Back", systemImage: "arrow.left").font(.system(size: 17, weight: .medium)).foregroundStyle(Theme.muted).frame(minHeight: 44) }.buttonStyle(.plain)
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
