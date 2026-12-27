# Immich Native

Created by **Kyle Georgeneau**.

A small native macOS SwiftUI client for browsing an Immich library like Apple Photos.

Current prototype features:

- Native sidebar for Library, Videos, and Albums placeholders
- Responsive thumbnail grid with filename search
- Full-screen photo viewer
- Native `AVPlayer` video playback
- Immich email/password login or API-key authentication
- Local Immich server support
- Refresh from the Immich metadata API

## Build

```sh
swift build -c release
```

Open the produced executable from Xcode or package it as an app bundle. Open Settings in the app, enter the Immich server URL and API key, then refresh.

## Direction from existing clients

The design is intentionally focused on the gaps people mention around current desktop options: a real Photos-style window, native video playback, Finder-friendly downloads, keyboard navigation, and a reliable local-server experience. Existing community projects such as ImmichGallery and immich-desktop-macos were useful inspiration, but this app is a separate implementation.
