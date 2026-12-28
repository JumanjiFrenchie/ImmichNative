import SwiftUI
import AVKit

private extension Color {
    static let immichBackground = Color(red: 0.035, green: 0.035, blue: 0.045)
    static let immichSurface = Color(red: 0.075, green: 0.075, blue: 0.09)
    static let immichSurfaceRaised = Color(red: 0.11, green: 0.11, blue: 0.13)
    static let immichBlue = Color(red: 0.31, green: 0.55, blue: 0.98)
}

struct ContentView: View {
    @EnvironmentObject private var model: LibraryViewModel
    @State private var viewMode = 0

    private var pageTitle: String { viewMode == 1 ? "Videos" : viewMode == 2 ? "Albums" : "Photos" }

    var body: some View {
        NavigationSplitView { sidebar } detail: {
            ZStack {
                Color.immichBackground.ignoresSafeArea()
                VStack(spacing: 0) {
                    topBar
                    Divider().overlay(Color.white.opacity(0.08))
                    gallery
                }
            }
            .searchable(text: $model.searchText, placement: .toolbar, prompt: "Search your photos")
            .task { if model.assets.isEmpty && model.client.hasCredentials { await model.load() } }
            .sheet(item: $model.selectedAsset) { asset in MediaDetailView(asset: asset).environmentObject(model) }
            .alert("Immich Error", isPresented: .constant(model.errorMessage != nil), presenting: model.errorMessage) { _ in
                Button("OK") { model.errorMessage = nil }
            } message: { Text($0) }
        }
        .preferredColorScheme(.dark)
        .tint(.immichBlue)
    }

    private var sidebar: some View {
        List(selection: $viewMode) {
            Section("Library") {
                Label("Photos", systemImage: "photo.on.rectangle.angled").tag(0)
                Label("Videos", systemImage: "play.rectangle").tag(1)
                Label("Albums", systemImage: "rectangle.stack").tag(2)
            }
            Section("Explore") {
                Label("Favorites", systemImage: "heart").tag(3)
                Label("Recently added", systemImage: "clock").tag(4)
            }
            Section {
                HStack(spacing: 10) {
                    Image(systemName: "server.rack").foregroundStyle(Color.immichBlue)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Immich server").font(.caption.bold())
                        Text(model.client.serverURL.replacingOccurrences(of: "http://", with: "").replacingOccurrences(of: "https://", with: ""))
                            .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("Immich")
        .frame(minWidth: 210)
        .scrollContentBackground(.hidden)
        .background(Color.immichSurface)
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(pageTitle).font(.system(size: 28, weight: .bold, design: .rounded))
                Text("Your memories, beautifully at home.").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if model.isLoading { ProgressView().controlSize(.small) }
            Button { Task { await model.load() } } label: { Image(systemName: "arrow.clockwise") }
                .buttonStyle(.bordered).help("Refresh library")
        }
        .padding(.horizontal, 26).padding(.vertical, 18)
        .background(Color.immichBackground)
    }

    private var gallery: some View {
        Group {
            if model.filteredAssets.isEmpty && !model.isLoading {
                ContentUnavailableView {
                    Label("No media loaded", systemImage: "photo.on.rectangle.angled")
                } description: {
                    Text("Open Settings to connect to your Immich server.")
                }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 24) {
                        ForEach(groupedAssets, id: \.key) { group in
                            VStack(alignment: .leading, spacing: 10) {
                                Text(group.key).font(.system(size: 15, weight: .semibold, design: .rounded)).foregroundStyle(.secondary)
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 168, maximum: 260), spacing: 7)], spacing: 7) {
                                    ForEach(group.value) { asset in
                                        AssetTile(asset: asset).onTapGesture { model.selectedAsset = asset }
                                    }
                                }
                            }
                        }
                    }.padding(26)
                }.scrollIndicators(.automatic)
            }
        }
    }

    private var groupedAssets: [(key: String, value: [ImmichAsset])] {
        let assets = model.filteredAssets.filter { viewMode == 1 ? $0.isVideo : true }
        let groups = Dictionary(grouping: assets) { asset -> String in
            guard let date = asset.date else { return "Recently added" }
            return date.formatted(.dateTime.month(.wide).year())
        }
        return groups.sorted { $0.key > $1.key }
    }
}

struct AssetTile: View {
    @EnvironmentObject private var model: LibraryViewModel
    let asset: ImmichAsset
    @State private var isHovering = false

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: model.client.thumbnailURL(for: asset)) { phase in
                switch phase {
                case .success(let image): image.resizable().scaledToFill()
                case .failure: placeholder
                default: Rectangle().fill(Color.immichSurfaceRaised).overlay { ProgressView().controlSize(.small) }
                }
            }
            .frame(minHeight: 150, maxHeight: 220).aspectRatio(1.15, contentMode: .fit).clipped()
            .overlay(alignment: .bottom) { LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom).frame(height: 60) }
            if asset.isVideo {
                Label(asset.duration ?? "Video", systemImage: "play.fill")
                    .font(.caption.bold()).padding(.horizontal, 9).padding(.vertical, 6)
                    .background(.black.opacity(0.68), in: Capsule()).padding(9)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).stroke(.white.opacity(isHovering ? 0.35 : 0.08), lineWidth: 1))
        .shadow(color: .black.opacity(isHovering ? 0.35 : 0.15), radius: isHovering ? 12 : 4, y: 3)
        .scaleEffect(isHovering ? 1.018 : 1).animation(.easeOut(duration: 0.16), value: isHovering)
        .onHover { isHovering = $0 }
    }

    private var placeholder: some View {
        Rectangle().fill(Color.immichSurfaceRaised).overlay { Image(systemName: asset.isVideo ? "video" : "photo").font(.title2).foregroundStyle(.secondary) }
    }
}

struct MediaDetailView: View {
    @EnvironmentObject private var model: LibraryViewModel
    @State private var currentAsset: ImmichAsset
    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var zoomScale: CGFloat = 1
    @State private var committedZoomScale: CGFloat = 1
    @State private var imageOffset: CGSize = .zero
    @State private var committedImageOffset: CGSize = .zero

    init(asset: ImmichAsset) {
        _currentAsset = State(initialValue: asset)
    }

    private var currentIndex: Int? {
        model.filteredAssets.firstIndex { $0.id == currentAsset.id }
    }

    private var positionText: String {
        guard let index = currentIndex else { return "" }
        return "\(index + 1) of \(model.filteredAssets.count)"
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if currentAsset.isVideo, let url = model.client.detailURL(for: currentAsset) {
                VideoPlayer(player: player).frame(maxWidth: .infinity, maxHeight: .infinity).padding(30)
                    .onAppear {
                        let item = AVPlayerItem(url: url)
                        let avPlayer = AVPlayer(playerItem: item)
                        avPlayer.automaticallyWaitsToMinimizeStalling = true
                        avPlayer.allowsExternalPlayback = true
                        player = avPlayer
                    }
                    .onDisappear {
                        player?.pause()
                        player = nil
                        isPlaying = false
                    }
            } else if let url = model.client.detailURL(for: currentAsset) {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image.resizable().scaledToFit()
                            .scaleEffect(zoomScale)
                            .offset(imageOffset)
                            .gesture(imageMagnification)
                            .simultaneousGesture(imagePan)
                            .onTapGesture(count: 2) { resetImageZoom() }
                    } else { ProgressView().tint(.white) }
                }
                .padding(30)
            }

            VStack {
                HStack(spacing: 12) {
                    Button { move(by: -1) } label: {
                        Label("Previous", systemImage: "chevron.left")
                    }
                    .disabled(!canMove(by: -1))

                    Button { move(by: 1) } label: {
                        Label("Next", systemImage: "chevron.right")
                    }
                    .disabled(!canMove(by: 1))

                    if !positionText.isEmpty {
                        Text(positionText).font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                    }

                    Spacer()

                    if currentAsset.isVideo {
                        Button { togglePlayback() } label: {
                            Label(isPlaying ? "Pause" : "Play", systemImage: isPlaying ? "pause.fill" : "play.fill")
                        }
                        .keyboardShortcut(.space, modifiers: [])
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .padding(18)
                .background(.black.opacity(0.72))
                Spacer()
            }
        }
        .focusable()
        .onKeyPress(.leftArrow) { move(by: -1); return .handled }
        .onKeyPress(.rightArrow) { move(by: 1); return .handled }
        .onKeyPress(.space) { guard currentAsset.isVideo else { return .ignored }; togglePlayback(); return .handled }
        .frame(minWidth: 800, minHeight: 600)
    }

    private func canMove(by offset: Int) -> Bool {
        guard let index = currentIndex else { return false }
        let destination = index + offset
        return model.filteredAssets.indices.contains(destination)
    }

    private func move(by offset: Int) {
        guard let index = currentIndex else { return }
        let destination = index + offset
        guard model.filteredAssets.indices.contains(destination) else { return }
        player?.pause()
        player = nil
        isPlaying = false
        currentAsset = model.filteredAssets[destination]
        resetImageZoom()
    }

    private func togglePlayback() {
        guard let player else { return }
        if isPlaying {
            player.pause()
        } else {
            player.play()
        }
        isPlaying.toggle()
    }

    private var imageMagnification: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                zoomScale = min(max(committedZoomScale * value, 1), 6)
            }
            .onEnded { _ in
                committedZoomScale = zoomScale
            }
    }

    private var imagePan: some Gesture {
        DragGesture()
            .onChanged { value in
                guard zoomScale > 1 else { return }
                imageOffset = CGSize(
                    width: committedImageOffset.width + value.translation.width,
                    height: committedImageOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                committedImageOffset = imageOffset
            }
    }

    private func resetImageZoom() {
        zoomScale = 1
        committedZoomScale = 1
        imageOffset = .zero
        committedImageOffset = .zero
    }
}
