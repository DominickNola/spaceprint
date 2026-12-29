import SwiftUI

struct ContentView: View {
    @StateObject private var store = SpaceLibraryStore()
    @StateObject private var captureEngine = AudioCaptureEngine()
    @StateObject private var auditionPlayer = AuditionPlayer()
    @StateObject private var beamer = AbletonBeamer()

    @State private var selectedMode: CaptureMode = .sweep
    @State private var showCaptureSheet: Bool = false
    @State private var showBeamSettings: Bool = false
    @State private var shareURL: URL?
    @State private var showShareSheet: Bool = false
    @State private var toastMessage: String?

    private var activeCapture: SpaceCapture? {
        store.selectedCapture
    }

    private var shapingBinding: Binding<IRShapingParams> {
        Binding(
            get: { activeCapture?.shaping ?? IRShapingParams() },
            set: { newVal in
                if let id = activeCapture?.id {
                    store.updateShaping(for: id, shaping: newVal)
                }
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBarView(
                captureEngine: captureEngine,
                beamer: beamer,
                activeCapture: activeCapture,
                onBeamTap: {
                    if case .connected = beamer.state {
                        Task { await beamCurrentCapture() }
                    } else {
                        showBeamSettings = true
                    }
                },
                onOpenSettings: { showBeamSettings = true },
                onExportWAV: { prepareShareWAV() }
            )

            HStack(spacing: 0) {
                SpaceLibrarySidebar(
                    store: store,
                    onNewCapture: { showCaptureSheet = true }
                )

                AcousticScopeView(
                    capture: activeCapture,
                    captureProgress: captureEngine.progress,
                    isBusy: captureEngine.isCapturing || captureEngine.isEmittingR05Sweep,
                    statusMessage: captureEngine.statusMessage
                )
            }

            ControlDeckView(
                selectedMode: $selectedMode,
                shaping: shapingBinding,
                isBusy: captureEngine.isCapturing || captureEngine.isEmittingR05Sweep,
                activeAudition: auditionPlayer.activeStimulus,
                onPrimaryCaptureTap: { showCaptureSheet = true },
                onAuditionTap: { stim in triggerAudition(stim) }
            )
        }
        .background(SpaceprintTheme.background.ignoresSafeArea())
        .overlay(alignment: .top) {
            if let toastMessage {
                Text(toastMessage)
                    .font(SpaceprintTheme.mono(11.5, weight: .semibold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(SpaceprintTheme.ink)
                    .clipShape(Capsule())
                    .shadow(radius: 6, y: 3)
                    .padding(.top, 64)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .onAppear {
            beamer.startDiscovery()
        }
        .sheet(isPresented: $showCaptureSheet) {
            CaptureSheetView(
                captureEngine: captureEngine,
                mode: selectedMode
            ) { name, location, mode, passes, result in
                if let saved = try? store.saveNewCapture(
                    name: name,
                    location: location,
                    mode: mode,
                    passes: passes,
                    result: result
                ) {
                    showToast("Captured \"\(saved.name)\" · RT60 \(saved.formattedRT60)")
                }
            }
        }
        .sheet(isPresented: $showBeamSettings) {
            BeamSettingsSheet(beamer: beamer, store: store) {
                Task { await batchSyncAll() }
            }
        }
        .sheet(isPresented: $showShareSheet) {
            if let shareURL {
                ShareSheet(activityItems: [shareURL])
            }
        }
    }

    private func triggerAudition(_ stimulus: AuditionStimulus) {
        if auditionPlayer.activeStimulus == stimulus {
            auditionPlayer.stop()
            return
        }
        guard let capture = activeCapture,
              let raw = store.loadAudio(for: capture) else { return }
        let shaped = IRDeconvolver.applyShaping(
            left: raw.left,
            right: raw.right,
            sampleRate: raw.sampleRate,
            shaping: capture.shaping
        )
        auditionPlayer.preview(
            stimulus: stimulus,
            irLeft: shaped.left,
            irRight: shaped.right,
            sampleRate: raw.sampleRate
        )
    }

    private func beamCurrentCapture() async {
        guard let capture = activeCapture else { return }
        do {
            let wavData = try store.exportShapedWAVData(for: capture)
            let ok = await beamer.beam(capture: capture, wavData: wavData, autoLoad: true)
            if ok {
                showToast("Beamed \"\(capture.name)\" → Ableton Live 12")
            } else {
                showToast("Could not reach Ableton receiver")
            }
        } catch {
            showToast("WAV export error: \(error.localizedDescription)")
        }
    }

    private func batchSyncAll() async {
        var sent = 0
        for (idx, capture) in store.captures.enumerated() {
            if let wav = try? store.exportShapedWAVData(for: capture) {
                let ok = await beamer.beam(capture: capture, wavData: wav, autoLoad: idx == 0)
                if ok { sent += 1 }
            }
        }
        showToast("Synced \(sent)/\(store.captures.count) IRs to Mac mini")
    }

    private func prepareShareWAV() {
        guard let capture = activeCapture,
              let data = try? store.exportShapedWAVData(for: capture) else { return }
        let safe = capture.name.replacingOccurrences(of: " ", with: "_")
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("\(safe).wav")
        try? data.write(to: tmp, options: .atomic)
        shareURL = tmp
        showShareSheet = true
    }

    private func showToast(_ msg: String) {
        withAnimation(.easeOut(duration: 0.2)) {
            toastMessage = msg
        }
        Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            withAnimation(.easeIn(duration: 0.2)) {
                if toastMessage == msg { toastMessage = nil }
            }
        }
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
