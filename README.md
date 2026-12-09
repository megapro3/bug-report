# Bug Report: Beacon library

A tiny Swift package for **your own iOS app** that lets the [Bug Report](https://siji.dev/app/bugreport) app
recognize which app a screenshot came from. It contains no networking code and collects nothing.

Product page and the app itself: https://siji.dev/app/bugreport

## Why you need it

An iOS screenshot does not say which app it shows. With this package added, Bug Report can tell, and it can
link the report to the right repository. Without it, reports still work: you pick the app by hand.

## Add it to your app

Swift Package Manager, in Xcode: **File → Add Package Dependencies…** and enter

```
https://github.com/megapro3/bug-report
```

Add the product **BugReportBeacon** to your app target. Or in `Package.swift`:

```swift
.package(url: "https://github.com/megapro3/bug-report", from: "1.0.0"),
// target dependencies:
.product(name: "BugReportBeacon", package: "bug-report"),
```

Start it once at launch:

```swift
import BugReportBeacon

@main
struct MyApp: App {
    init() {
        BugReportBeacon.start(appGroup: "group.com.yourname.bugreport")
    }
    var body: some Scene { WindowGroup { ContentView() } }
}
```

For UIKit, call the same line in `application(_:didFinishLaunchingWithOptions:)`.

Optionally report the current screen name (it goes into the report):

```swift
BugReportBeacon.setScreenProvider { currentScreenName }
```

## What it does

Two independent signals:

1. **Pixel marker.** A 1.5 pt strip of black and white cells at the top edge of the window, with the app's bundle ID
   encoded in it (CRC32 plus a checksum). It lands on every screenshot, survives any scale, and works without
   an App Group. The marker is shown **only in DEBUG builds** by default; pass `showMarker: true` to show it in
   release builds, for example for screenshots from production. The marker window does not take touches.
2. **Beacon record.** When the user takes a screenshot, the app writes `{bundle ID, name, version, screen, time}`
   into a shared App Group; the Bug Report share extension matches it by time. This needs the same App Group in
   your app's entitlements (`group.com.yourname.bugreport` above must be the one Bug Report uses).

Nothing leaves the device through this package.

## Where the reports go

The app stores reports in your own S3-compatible bucket. The file layout and the `report.json` format are in
[STORAGE.md](STORAGE.md). Instructions for coding agents are in [AGENTS.md](AGENTS.md), and [tools/bugreport](tools/bugreport) is a
ready-made command line tool (Python 3, no dependencies) to list reports, claim them, link issues and set statuses.

## Requirements

iOS 16 or later. Swift 5.9. UIKit-based apps and SwiftUI apps.

## License

MIT, see [LICENSE](LICENSE).
