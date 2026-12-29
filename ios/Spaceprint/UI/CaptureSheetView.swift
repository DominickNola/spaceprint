import SwiftUI
import UniformTypeIdentifiers

struct CaptureSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var captureEngine: AudioCaptureEngine
    let mode: CaptureMode
    let onComplete: (_ name: String, _ location: String, _ mode: CaptureMode, _ passes: Int, _ result: ProcessedIRResult) -> Void

    @State private var spaceName: String = ""
    @State private var locationName: String = "New Orleans, LA"
    @State private var r05IsTransient: Bool = false
    @State private var showingFileImporter: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 20) {
                // Header Badge
                HStack {
                    Text(mode.rawValue)
                        .font(SpaceprintTheme.mono(12, weight: .bold))
                        .foregroundStyle(SpaceprintTheme.safetyOrange)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(SpaceprintTheme.ink)
                        .clipShape(Capsule())

                    Text(mode.subtitle)
                        .font(SpaceprintTheme.sans(14, weight: .medium))
                        .foregroundStyle(SpaceprintTheme.mutedInk)
                }

                // Space Name & Location
                VStack(alignment: .leading, spacing: 12) {
                    Text("SPACE METADATA")
                        .font(SpaceprintTheme.mono(10.5, weight: .semibold))
                        .foregroundStyle(SpaceprintTheme.mutedInk)

                    TextField("e.g. Royal St. Courtyard, St. Roch Chapel", text: $spaceName)
                        .textFieldStyle(.roundedBorder)
                    TextField("Location", text: $locationName)
                        .textFieldStyle(.roundedBorder)
                }

                // Mode-Specific Controls
                if mode == .sweep {
                    VStack(alignment: .leading, spacing: 10) {
                        Picker("Noise Rejection Passes", selection: $captureEngine.noiseRejectPasses) {
                            Text("1x Quick Sweep").tag(1)
                            Text("3x Urban Median Clean (Recommended)").tag(3)
                        }
                        .pickerStyle(.segmented)

                        Text("3x mode plays three sweeps and takes the sample-wise median to reject passing cars, voices, and New Orleans street transients.")
                            .font(SpaceprintTheme.sans(12, weight: .regular))
                            .foregroundStyle(SpaceprintTheme.mutedInk)
                    }
                } else if mode == .r05Import {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("ROLAND R-05 SPLIT-DEVICE WORKFLOW")
                            .font(SpaceprintTheme.mono(10.5, weight: .bold))
                            .foregroundStyle(SpaceprintTheme.ink)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("1. Set R-05 to WAV 24-bit / 48 kHz (Limiter OFF, Low-Cut OFF) and press REC across the room.")
                            Text("2. Tap Play Pilot Sweep below so this iPad (or a Bluetooth speaker) excites the room with clock-sync markers.")
                            Text("3. Plug the R-05 SD card into your iPad and tap Import R-05 WAV.")
                        }
                        .font(SpaceprintTheme.sans(12.5, weight: .regular))
                        .foregroundStyle(SpaceprintTheme.mutedInk)

                        Toggle("R-05 recording is a Clap / Balloon transient (skip deconvolution)", isOn: $r05IsTransient)
                            .font(SpaceprintTheme.sans(13, weight: .medium))

                        if !r05IsTransient {
                            Picker("Sweep Passes", selection: $captureEngine.noiseRejectPasses) {
                                Text("1x Sweep").tag(1)
                                Text("3x Median Clean").tag(3)
                            }
                            .pickerStyle(.segmented)
                        }
                    }
                    .padding(14)
                    .background(SpaceprintTheme.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(SpaceprintTheme.border, lineWidth: 1))
                } else {
                    Text("Tip: Popping a 14\" balloon or striking wooden claves gives fuller bass and a cleaner transient than hand claps. Recording runs for 5 seconds.")
                        .font(SpaceprintTheme.sans(13, weight: .regular))
                        .foregroundStyle(SpaceprintTheme.mutedInk)
                        .padding(12)
                        .background(SpaceprintTheme.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                if captureEngine.isCapturing || captureEngine.isEmittingR05Sweep {
                    VStack(alignment: .leading, spacing: 8) {
                        ProgressView(value: captureEngine.progress)
                            .tint(SpaceprintTheme.safetyOrange)
                        Text(captureEngine.statusMessage)
                            .font(SpaceprintTheme.mono(11.5, weight: .semibold))
                            .foregroundStyle(SpaceprintTheme.ink)
                    }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(SpaceprintTheme.mono(11, weight: .medium))
                        .foregroundStyle(SpaceprintTheme.safetyOrange)
                }

                Spacer()

                // Action Buttons
                HStack(spacing: 12) {
                    if mode == .r05Import {
                        Button {
                            Task { await triggerR05PilotSweep() }
                        } label: {
                            Label("Play Pilot Sweep", systemImage: "speaker.wave.3.fill")
                                .font(SpaceprintTheme.mono(12.5, weight: .bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(SpaceprintTheme.ink)
                                .foregroundStyle(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .disabled(captureEngine.isEmittingR05Sweep || r05IsTransient)

                        Button {
                            showingFileImporter = true
                        } label: {
                            Label("Import R-05 WAV", systemImage: "sdcard.fill")
                                .font(SpaceprintTheme.mono(12.5, weight: .bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(SpaceprintTheme.safetyOrange)
                                .foregroundStyle(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .disabled(captureEngine.isEmittingR05Sweep)
                    } else {
                        Button {
                            Task { await runDirectCapture() }
                        } label: {
                            Label(
                                mode == .sweep ? "Start Sweep Capture" : "Record 5s Transient",
                                systemImage: "record.circle.fill"
                            )
                            .font(SpaceprintTheme.mono(13, weight: .bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(SpaceprintTheme.safetyOrange)
                            .foregroundStyle(Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .disabled(captureEngine.isCapturing)
                    }
                }
            }
            .padding(24)
            .background(SpaceprintTheme.background)
            .navigationTitle("New Space Capture")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .fileImporter(
                isPresented: $showingFileImporter,
                allowedContentTypes: [UTType.wav, UTType.audio],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    if let url = urls.first {
                        Task { await handleR05Import(url: url) }
                    }
                case .failure(let err):
                    errorMessage = err.localizedDescription
                }
            }
        }
    }

    private func triggerR05PilotSweep() async {
        errorMessage = nil
        do {
            try await captureEngine.playR05PilotSweep()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func handleR05Import(url: URL) async {
        errorMessage = nil
        do {
            let processed = try await captureEngine.importRolandR05WAV(from: url, isTransient: r05IsTransient)
            let fallbackName = url.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ")
            let finalName = spaceName.trimmingCharacters(in: .whitespaces).isEmpty ? fallbackName : spaceName
            onComplete(finalName, locationName, .r05Import, r05IsTransient ? 1 : captureEngine.noiseRejectPasses, processed)
            dismiss()
        } catch {
            errorMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    private func runDirectCapture() async {
        errorMessage = nil
        do {
            let processed: ProcessedIRResult
            if mode == .sweep {
                processed = try await captureEngine.runSweepCapture()
            } else {
                processed = try await captureEngine.runTransientCapture()
            }
            let defaultTitle = mode == .sweep ? "Captured Room" : "Transient Space"
            let finalName = spaceName.trimmingCharacters(in: .whitespaces).isEmpty ? defaultTitle : spaceName
            onComplete(finalName, locationName, mode, mode == .sweep ? captureEngine.noiseRejectPasses : 1, processed)
            dismiss()
        } catch {
            errorMessage = "Capture failed: \(error.localizedDescription)"
        }
    }
}

struct BeamSettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var beamer: AbletonBeamer
    @ObservedObject var store: SpaceLibraryStore
    let onBatchSync: () -> Void

    @State private var hostText: String = ""
    @State private var portText: String = "9742"

    var body: some View {
        NavigationStack {
            Form {
                Section("Ableton Live 12 Receiver (Bonjour)") {
                    HStack {
                        Text("Service Type")
                        Spacer()
                        Text("_spaceprint._tcp")
                            .font(SpaceprintTheme.mono(12))
                            .foregroundStyle(SpaceprintTheme.mutedInk)
                    }
                    Button("Rescan Local Wi-Fi") {
                        beamer.startDiscovery()
                    }
                }

                Section("Manual Mac Mini Override (Optional)") {
                    TextField("Mac mini IP or hostname (e.g. 192.168.1.42)", text: $hostText)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    TextField("Port", text: $portText)
                        .keyboardType(.numberPad)
                    Button("Connect & Ping Receiver") {
                        Task {
                            await beamer.connectManual(host: hostText, port: portText)
                        }
                    }
                }

                Section("Library Batch Sync") {
                    Button {
                        onBatchSync()
                        dismiss()
                    } label: {
                        Label("Sync All \(store.captures.count) Captures to Mac Mini", systemImage: "arrow.triangle.2.circlepath")
                    }
                }
            }
            .navigationTitle("Ableton LAN Beam")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .onAppear {
                hostText = beamer.manualHost
                portText = beamer.manualPort
            }
        }
    }
}
