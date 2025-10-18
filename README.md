# Jailbreak Browser Project

This repository contains the initial source code for a custom web browser for
iOS 16 running on a **Dopamine** jailbroken device.  The goal of this
application is to leverage jailbreak-specific capabilities while still
delivering a familiar browsing experience.  Features in this initial version
include:

* A basic `WKWebView`-based browsing engine with back/forward navigation,
  URL entry, and tab management (single tab for now).
* A download manager that can save files to a configurable default
  destination (either **On My iPhone** or **iCloud Drive** inside a
  `MyBrowser Downloads` folder).  When the **Ask Where To Save** toggle is
  enabled, the user will be prompted with the Files interface to choose
  another location before the file is moved from a temporary directory.
* A **media downloader**.  When you tap the new **Download Media** button
  on the toolbar, the browser inspects the current page for `<video>` and
  `<audio>` elements and extracts their source URLs via JavaScript.  If
  one or more media items are detected, you can select which one to
  download.  The file is downloaded using `URLSession` and then passed
  through the same download manager pipeline as other files.  (M3U8 / HLS
  streams are not yet supported—attempting to download a `.m3u8` URL will
  simply download the playlist file itself.)  **Only unprotected,
  non‑DRM media can be saved.**  Respect copyright and the terms of use
  for any site you visit.
* Support for file sharing in the Files app via the `UIFileSharingEnabled`
  and `LSSupportsOpeningDocumentsInPlace` keys in the Info.plist.

## Structure

```
jailbreak-browser/
├── README.md              — Project overview and build instructions.
├── MyBrowser/             — Swift sources for the application.
│   ├── AppDelegate.swift
│   ├── BrowserViewController.swift
│   ├── DownloadManager.swift
│   └── SettingsManager.swift
├── MyBrowser-Entitlements.plist — Entitlements for unsandboxed operation.
└── Info.plist            — Application bundle properties.
```

### Entitlements

`MyBrowser-Entitlements.plist` grants the app the `com.apple.private.security.no-sandbox`
entitlement.  This allows the app to read and write outside of its sandbox
container when installed on a jailbroken device.  Be aware that such
entitlements are strictly forbidden on non‑jailbroken systems; use this
application for personal educational purposes only.

### Building

1. **Clone or copy** this directory to a macOS machine with Xcode installed.
2. **Open Xcode** and create a new **iOS App** project.  Replace the default
   sources with the files from the `MyBrowser` folder.  Ensure the project
   includes `WebKit.framework`.
3. **Update the Info.plist** file in your Xcode project with the contents
   provided in the `Info.plist` in this repository.  This will enable file
   sharing and full URL in the address bar.
4. **Add the entitlements** from `MyBrowser-Entitlements.plist` to your
   project’s entitlements file.  Sign the app with a free developer
   certificate if needed.  Before deploying to the device, resign the
   application with the entitlements using `ldid` or another codesigning
   tool, then install via TrollStore or a similar utility that preserves
   arbitrary entitlements.

### Usage

When launched on a jailbroken device:

* Tap the address bar to enter a URL or search term.  The browser will
  load pages within its `WKWebView`.
* Use the back and forward buttons to navigate through your history.
* Tap the download icon on supported file links to download files.  Files
  are saved into `MyBrowser Downloads` under **On My iPhone** or
  **iCloud Drive** depending on your default setting.  When the “Ask Where
  To Save” toggle in Settings is enabled, the Files picker will appear at
  the end of the download.
* Open Settings (not yet implemented) to configure default download
  location and whether to ask for a destination on each download.  For now
  the settings can be modified programmatically in `SettingsManager`.

This is an early proof-of-concept to demonstrate the integration of a
download manager with user-selected destinations.  Future work includes a
tabbed interface, advanced privacy features, gesture controls, ad blocking
and integration with jailbreak tweaks.