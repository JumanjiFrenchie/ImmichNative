import SwiftUI

@MainActor
final class LibraryViewModel: ObservableObject {
    var client = ImmichClient()
    @Published var assets: [ImmichAsset] = []
    @Published var selectedAsset: ImmichAsset?
    @Published var errorMessage: String?
    @Published var isLoading = false
    @Published var searchText = ""

    var filteredAssets: [ImmichAsset] {
        guard !searchText.isEmpty else { return assets }
        return assets.filter { ($0.originalFileName ?? "").localizedCaseInsensitiveContains(searchText) }
    }

    func load() async {
        isLoading = true; defer { isLoading = false }
        do { assets = try await client.assets() }
        catch { errorMessage = error.localizedDescription }
    }
}
