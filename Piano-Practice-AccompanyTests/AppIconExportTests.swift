import Testing
import Foundation
import SwiftUI
@testable import Piano_Practice_Accompany

/// One-shot tests that render the AppIconView to 1024×1024 PNGs and
/// drop them into the AppIcon asset catalog so Xcode picks them up on
/// the next build.
///
/// These tests always *write* and never *assert* — they exist so the
/// designer (or future me) can re-export the icon after tweaking its
/// SwiftUI source without running a separate tool. Run just this suite
/// via Product ▸ Test, or:
///
///   xcodebuild test \
///     -project Piano-Practice-Accompany.xcodeproj \
///     -scheme Piano-Practice-Accompany \
///     -destination 'platform=iOS Simulator,name=iPad Pro 13-inch (M4)' \
///     -only-testing:Piano-Practice-AccompanyTests/AppIconExportTests
///
/// The PNGs land in `Piano-Practice-Accompany/Assets.xcassets/AppIcon.appiconset/`.
struct AppIconExportTests {

    @MainActor
    @Test func exportPaperIcon() throws {
        try exportIcon(variant: .paper, filename: "AppIcon-paper-1024.png")
    }

    @MainActor
    @Test func exportDarkIcon() throws {
        try exportIcon(variant: .dark, filename: "AppIcon-dark-1024.png")
    }

    @MainActor
    @Test func exportTintedIcon() throws {
        try exportIcon(variant: .tinted, filename: "AppIcon-tinted-1024.png")
    }

    @MainActor
    private func exportIcon(variant: AppIconView.Variant, filename: String) throws {
        let renderer = ImageRenderer(content:
            AppIconView(variant: variant)
                .frame(width: 1024, height: 1024)
        )
        renderer.scale = 1.0 // 1:1 pixels at 1024 canvas
        guard let image = renderer.uiImage else {
            Issue.record("ImageRenderer produced no image for \(variant)")
            return
        }
        guard let data = image.pngData() else {
            Issue.record("Failed to encode PNG for \(variant)")
            return
        }
        let url = try outputURL(for: filename)
        try data.write(to: url)
        print("🎨 Exported \(filename) to \(url.path)")
    }

    /// Resolve the asset catalog path by walking up from the test file's
    /// location. Tests run out of DerivedData by default, so we need to
    /// find the repo root — we rely on the Xcode test bundle's
    /// `SRCROOT` environment variable when available, and fall back to
    /// walking up from `#file`.
    private func outputURL(for filename: String) throws -> URL {
        if let srcRoot = ProcessInfo.processInfo.environment["SRCROOT"] {
            let dir = URL(fileURLWithPath: srcRoot)
                .appendingPathComponent("Piano-Practice-Accompany/Assets.xcassets/AppIcon.appiconset",
                                       isDirectory: true)
            return dir.appendingPathComponent(filename)
        }
        // Fall back to walking up from this source file.
        let here = URL(fileURLWithPath: #filePath)
        let root = here
            .deletingLastPathComponent()  // AppIconExportTests.swift → tests dir
            .deletingLastPathComponent()  // tests dir → repo root
        let dir = root
            .appendingPathComponent("Piano-Practice-Accompany/Assets.xcassets/AppIcon.appiconset",
                                   isDirectory: true)
        return dir.appendingPathComponent(filename)
    }
}
