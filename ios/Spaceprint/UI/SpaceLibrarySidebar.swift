import SwiftUI
import PhotosUI

struct SpaceLibrarySidebar: View {
    @ObservedObject var store: SpaceLibraryStore
    let onNewCapture: () -> Void

    @State private var photoPickerItem: PhotosPickerItem?
    @State private var photoTargetCaptureID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("CAPTURE LIBRARY")
                .font(SpaceprintTheme.mono(11, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(SpaceprintTheme.mutedInk)
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 12)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(store.captures) { item in
                        let isSelected = item.id == store.selectedCapture?.id
                        Button {
                            store.selectedID = item.id
                        } label: {
                            HStack(spacing: 12) {
                                SpaceThumbnailView(
                                    photoURL: store.photoURL(for: item),
                                    mode: item.captureMode
                                )

                                VStack(alignment: .leading, spacing: 6) {
                                    Text(item.name)
                                        .font(SpaceprintTheme.sans(14, weight: isSelected ? .semibold : .medium))
                                        .foregroundStyle(SpaceprintTheme.ink)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)

                                    HStack(spacing: 8) {
                                        Text(item.shortRT60)
                                            .font(SpaceprintTheme.mono(10.5, weight: .semibold))
                                            .foregroundStyle(isSelected ? SpaceprintTheme.safetyOrange : SpaceprintTheme.ink)
                                            .padding(.horizontal, 7)
                                            .padding(.vertical, 2.5)
                                            .background(SpaceprintTheme.surfaceElevated)
                                            .clipShape(Capsule())
                                            .overlay(
                                                Capsule().stroke(
                                                    isSelected ? SpaceprintTheme.safetyOrange.opacity(0.6) : SpaceprintTheme.border,
                                                    lineWidth: 1
                                                )
                                            )

                                        Spacer()

                                        Text(item.formattedTime)
                                            .font(SpaceprintTheme.mono(10, weight: .regular))
                                            .foregroundStyle(SpaceprintTheme.mutedInk)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(isSelected ? SpaceprintTheme.surfaceElevated.opacity(0.85) : Color.clear)
                            .overlay(alignment: .leading) {
                                if isSelected {
                                    Rectangle()
                                        .fill(SpaceprintTheme.safetyOrange)
                                        .frame(width: 3)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button {
                                photoTargetCaptureID = item.id
                            } label: {
                                Label("Attach Space Photo", systemImage: "photo")
                            }
                            Button(role: .destructive) {
                                store.delete(item)
                            } label: {
                                Label("Delete Capture", systemImage: "trash")
                            }
                        }

                        Rectangle()
                            .fill(SpaceprintTheme.border.opacity(0.7))
                            .frame(height: 1)
                            .padding(.horizontal, 16)
                    }
                }
            }

            Divider().overlay(SpaceprintTheme.border)

            Button(action: onNewCapture) {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                    Text("New Capture")
                        .font(SpaceprintTheme.sans(14, weight: .semibold))
                }
                .foregroundStyle(SpaceprintTheme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
            }
            .buttonStyle(.plain)
        }
        .frame(width: 248)
        .background(SpaceprintTheme.background)
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(SpaceprintTheme.border)
                .frame(width: 1)
        }
        .photosPicker(
            isPresented: Binding(
                get: { photoTargetCaptureID != nil },
                set: { if !$0 { photoTargetCaptureID = nil } }
            ),
            selection: $photoPickerItem,
            matching: .images
        )
        .onChange(of: photoPickerItem) { _, newItem in
            guard let newItem, let targetID = photoTargetCaptureID else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let img = UIImage(data: data) {
                    store.attachPhoto(img, to: targetID)
                }
                photoPickerItem = nil
                photoTargetCaptureID = nil
            }
        }
    }
}

private struct SpaceThumbnailView: View {
    let photoURL: URL?
    let mode: CaptureMode

    var body: some View {
        Group {
            if let url = photoURL, let uiImage = UIImage(contentsOfFile: url.path) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(
                        colors: [SpaceprintTheme.surface, SpaceprintTheme.border.opacity(0.65)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Image(systemName: iconName)
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(SpaceprintTheme.mutedInk)
                }
            }
        }
        .frame(width: 56, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(SpaceprintTheme.border, lineWidth: 1)
        )
    }

    private var iconName: String {
        switch mode {
        case .r05Import: return "building.columns"
        case .sweep: return "waveform.path.ecg"
        case .transient: return "hands.clap"
        }
    }
}
