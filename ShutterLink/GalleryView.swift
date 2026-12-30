import AVKit
import ImageIO
import LeeoKit
import SwiftUI

/// 갤러리에 쌓인 장수가 이만큼일 때 응원을 부탁한다. 큰 것부터.
enum ShutterLinkTipMoments {
    static let shots = [500, 200, 50]

    static func reached(shots total: Int) -> [LeeoTipMoment] {
        shots.filter { total >= $0 }.map { threshold in
            LeeoTipMoment(id: "shots.\(threshold)",
                          message: String(localized: "Your gallery holds \(total) shots from ShutterLink",
                                          comment: "Tip ask card: number of photos and videos kept in the ShutterLink gallery"))
        }
    }
}

/// Shots taken with ShutterLink. Bursts are grouped by their best frame; share sends files via AirDrop etc.
struct GalleryView: View {
    @ObservedObject var store: ShotStore
    /// 아이폰 듀오를 펴서 결과 쪽 판에 늘 서 있을 때는 닫을 것이 없다.
    var showsClose = true
    @Environment(\.dismiss) private var dismiss
    @State private var filter: Filter = .all
    @State private var selecting = false
    @State private var selection = Set<UUID>()
    @State private var confirmDelete = false
    @State private var viewing: Shot?

    enum Filter: CaseIterable, Identifiable {
        case all
        case best
        case videos

        var id: Self { self }
        var title: String {
            switch self {
            case .all: return String(localized: "All")
            case .best: return String(localized: "Best shots")
            case .videos: return String(localized: "Videos")
            }
        }
    }

    private var visible: [Shot] {
        switch filter {
        case .all: return store.shots
        case .best: return store.shots.filter(\.isBest)
        case .videos: return store.shots.filter { $0.kind == .video }
        }
    }

    private let columns = [GridItem(.adaptive(minimum: 110), spacing: 2)]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Filter", selection: $filter) {
                    ForEach(Filter.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding()

                Group {
                    if visible.isEmpty {
                        ContentUnavailableView("No shots yet", systemImage: "photo.on.rectangle.angled")
                    } else {
                        ScrollView {
                            // 찍은 것을 보러 온 자리. 쌓인 장수가 숫자로 보일 때만, 드물게 응원을 부탁한다.
                            if !selecting {
                                LeeoTipAskSlot<ShutterLinkSpec>(tipJar: ShutterLinkSpec.tipJar,
                                                                reached: ShutterLinkTipMoments.reached(shots: store.shots.count))
                                    .padding(.horizontal)
                                    .padding(.bottom, 12)
                            }
                            LazyVGrid(columns: columns, spacing: 2) {
                                ForEach(visible) { shot in
                                    cell(for: shot)
                                }
                            }
                        }
                    }
                }
                // 옆으로 돌리기: 전체 · 베스트 · 영상은 같은 갤러리의 옆자리다.
                .leeoPan(Filter.allCases.firstIndex(of: filter) ?? 0)
            }
            .navigationTitle("Gallery")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .sheet(item: $viewing) { shot in
                ShotDetailView(store: store, shot: shot)
            }
            .confirmationDialog("Delete selected shots?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    store.delete(selection)
                    selection.removeAll()
                    selecting = false
                }
            } message: {
                Text("They stay in your Photos library if they were saved there.")
            }
        }
        .preferredColorScheme(.dark)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if showsClose {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close", systemImage: "xmark") { dismiss() }
            }
        }
        ToolbarItem(placement: .primaryAction) {
            Button(selecting ? "Cancel" : "Select",
                   systemImage: selecting ? "xmark" : "checkmark.circle") {
                selecting.toggle()
                selection.removeAll()
            }
            .disabled(store.shots.isEmpty)
        }
        if selecting {
            ToolbarItemGroup(placement: .bottomBar) {
                ShareLink(items: selectedURLs) {
                    Label("Share", systemImage: "square.and.arrow.up")
                }
                .disabled(selection.isEmpty)
                Spacer()
                Text("\(selection.count) selected")
                    .font(.body)
                    .leeoRolling(selection.count)
                Spacer()
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                .disabled(selection.isEmpty)
            }
        }
    }

    private var selectedURLs: [URL] {
        store.shots.filter { selection.contains($0.id) }.map(store.fileURL(for:))
    }

    private func cell(for shot: Shot) -> some View {
        Button {
            if selecting {
                if selection.contains(shot.id) { selection.remove(shot.id) } else { selection.insert(shot.id) }
            } else {
                viewing = shot
            }
        } label: {
            Color.white.opacity(0.08)
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let image = UIImage(contentsOfFile: store.thumbnailURL(for: shot).path) {
                        Image(uiImage: image).resizable().scaledToFill()
                    }
                }
                .clipped()
                .overlay(alignment: .topLeading) {
                    if shot.isBest {
                        Image(systemName: "star.fill")
                            .font(.body)
                            .foregroundStyle(.yellow)
                            .padding(6)
                            .shadow(radius: 2)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if shot.kind == .video {
                        Image(systemName: "video.fill")
                            .font(.body)
                            .foregroundStyle(.white)
                            .padding(6)
                            .shadow(radius: 2)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if selecting {
                        Image(systemName: selection.contains(shot.id) ? "checkmark.circle.fill" : "circle")
                            .font(.title3)
                            .foregroundStyle(selection.contains(shot.id) ? Color.yellow : Color.white)
                            .padding(6)
                    }
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(shot.kind == .video ? String(localized: "Video") : String(localized: "Photo"))
        .accessibilityValue(shot.isBest ? String(localized: "Best shot") : "")
    }
}

private struct ShotDetailView: View {
    @ObservedObject var store: ShotStore
    let shot: Shot
    @Environment(\.dismiss) private var dismiss
    /// Full-size photos are tens of megapixels; decode a screen-sized copy off the main thread, once.
    @State private var photo: UIImage?
    /// 다른 장을 베스트로 고를 때마다 사진 위에서 별이 터진다.
    @State private var bestMarks = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Group {
                    switch shot.kind {
                    case .photo:
                        if let photo {
                            Image(uiImage: photo).resizable().scaledToFit()
                                .transition(.leeoBlur)
                        }
                    case .video:
                        VideoPlayer(player: AVPlayer(url: store.fileURL(for: shot)))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.easeOut(duration: 0.45), value: photo != nil)
                .leeoBurst(trigger: bestMarks, symbol: "star.fill", color: .yellow)

                if let burstID = shot.burstID {
                    burstStrip(burstID)
                }

                Text(shot.date.formatted(date: .abbreviated, time: .standard))
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .padding(.bottom)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    ShareLink(item: store.fileURL(for: shot)) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .task(id: shot.id) {
            guard shot.kind == .photo else { return }
            let url = store.fileURL(for: shot)
            photo = await Task.detached(priority: .userInitiated) {
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                          kCGImageSourceCreateThumbnailFromImageAlways: true,
                          kCGImageSourceCreateThumbnailWithTransform: true,
                          kCGImageSourceThumbnailMaxPixelSize: 2048
                      ] as CFDictionary) else { return nil }
                return UIImage(cgImage: image)
            }.value
        }
    }

    /// Other frames from the same group shot; tap one to make it the best.
    private func burstStrip(_ burstID: UUID) -> some View {
        VStack(spacing: 8) {
            Text("Group shot · tap a frame to mark it best")
                .font(.body)
                .foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(store.shots(inBurst: burstID).reversed()) { frame in
                        Button {
                            if !frame.isBest { bestMarks += 1 }
                            store.markBest(frame.id, inBurst: burstID)
                        } label: {
                            ZStack(alignment: .topLeading) {
                                if let image = UIImage(contentsOfFile: store.thumbnailURL(for: frame).path) {
                                    Image(uiImage: image).resizable().scaledToFill()
                                        .frame(width: 64, height: 64).clipped()
                                }
                                if frame.isBest {
                                    Image(systemName: "star.fill").font(.body).foregroundStyle(.yellow).padding(4)
                                }
                            }
                            .overlay(RoundedRectangle(cornerRadius: 6)
                                .stroke(frame.id == shot.id ? Color.white : Color.clear, lineWidth: 2))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)
            }
        }
    }
}
