import SwiftUI
import AVKit

struct ContentView: View {
    @EnvironmentObject private var model: LibraryViewModel
    @State private var viewMode = 0

    var body: some View {
        NavigationSplitView {
            List {
                Label("Library", systemImage: "photo.on.rectangle.angled").tag(0)
                Label("Videos", systemImage: "play.rectangle").tag(1)
                Label("Albums", systemImage: "rectangle.stack").tag(2)
            }
            .listStyle(.sidebar)
            .navigationTitle("Immich")
        } detail: {
            VStack(spacing: 0) {
                HStack {
                    Text(viewMode == 1 ? "Videos" : "Library").font(.largeTitle.bold())
                    Spacer()
                    if model.isLoading { ProgressView().controlSize(.small) }
                    Button { Task { await model.load() } } label: { Image(systemName: "arrow.clockwise") }
                }.padding(.horizontal, 24).padding(.vertical, 16)
                Divider()
                if model.filteredAssets.isEmpty && !model.isLoading {
                    ContentUnavailableView("No media loaded", systemImage: "photo.on.rectangle", description: Text("Open Settings to connect to your Immich server."))
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                            ForEach(model.filteredAssets.filter { viewMode == 1 ? $0.isVideo : true }) { asset in
                                AssetTile(asset: asset).onTapGesture { model.selectedAsset = asset }
                            }
                        }.padding(24)
                    }
                }
            }
            .searchable(text: $model.searchText, placement: .toolbar, prompt: "Search filenames")
            .task { if model.assets.isEmpty { await model.load() } }
            .sheet(item: $model.selectedAsset) { asset in MediaDetailView(asset: asset).environmentObject(model) }
            .alert("Immich Error", isPresented: .constant(model.errorMessage != nil), presenting: model.errorMessage) { _ in Button("OK") { model.errorMessage = nil } } message: { Text($0) }
        }
    }
}

struct AssetTile: View {
    @EnvironmentObject private var model: LibraryViewModel
    let asset: ImmichAsset
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: model.client.mediaURL(for: asset)) { phase in
                switch phase { case .success(let image): image.resizable().scaledToFill(); default: Rectangle().fill(.quaternary).overlay { Image(systemName: asset.isVideo ? "video" : "photo") } }
            }.frame(height: 140).clipped().clipShape(RoundedRectangle(cornerRadius: 10))
            if asset.isVideo { Label("Video", systemImage: "play.fill").font(.caption.bold()).padding(7).background(.black.opacity(0.65), in: Capsule()).padding(8) }
        }
    }
}

struct MediaDetailView: View {
    @EnvironmentObject private var model: LibraryViewModel
    let asset: ImmichAsset
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if asset.isVideo, let url = model.client.mediaURL(for: asset, video: true) {
                VideoPlayer(player: AVPlayer(url: url)).frame(maxWidth: .infinity, maxHeight: .infinity).padding(30)
            } else if let url = model.client.originalURL(for: asset) {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase { image.resizable().scaledToFit() } else { ProgressView().tint(.white) }
                }.padding(30)
            }
        }
        .frame(minWidth: 800, minHeight: 600)
    }
}
