import AppKit
import XCTest
@testable import Kebloop

@MainActor
final class LauncherAppearanceTests: XCTestCase {
    func testLauncherUsesNativeRegularGlassAndCompactAppRows() async throws {
        _ = NSApplication.shared
        let suite = "LauncherAppearance.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(false, forKey: "clipboardHistoryEnabled")

        let index = ApplicationIndex()
        for _ in 0..<200 {
            if !index.applications.isEmpty { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        let app = try XCTUnwrap(index.applications.first)
        let aliases = AppAliasStore(defaults: defaults)
        let query = "Launcher Appearance Fixture"
        XCTAssertNil(aliases.save(alias: query, for: app))

        let preferences = PersonalizationStore(defaults: defaults)
        preferences.settings.filesEnabled = false
        let pasteboard = NSPasteboard(name: .init(suite))
        defer { pasteboard.releaseGlobally() }
        let launcher = LauncherPanelController(
            index: index, quicklinks: QuicklinkStore(defaults: defaults),
            clipboard: ClipboardHistoryStore(defaults: defaults, pasteboard: pasteboard, storageURL: nil),
            aliases: aliases, ai: AIHandoffService(defaults: defaults, pasteboard: pasteboard),
            personalization: preferences
        )
        defer { launcher.dismiss(restoreFocus: false) }
        launcher.show()
        launcher.setQuery(query)

        let panel = try XCTUnwrap(NSApp.windows.first { $0.isVisible && $0.accessibilityLabel() == L("Kebloop launcher") })
        let surface = try XCTUnwrap(panel.contentView)
        let backingLayer = try XCTUnwrap(surface.layer)
        XCTAssertTrue(backingLayer.masksToBounds)
        if #available(macOS 26, *), !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
            let glass = try XCTUnwrap(surface as? NSGlassEffectView)
            XCTAssertEqual(glass.style, .regular)
            XCTAssertEqual(backingLayer.cornerRadius, glass.cornerRadius)
            XCTAssertFalse(panel.hasShadow)
            XCTAssertNil(glass.tintColor)
            XCTAssertNotNil(glass.contentView)
        }

        surface.layoutSubtreeIfNeeded()
        let row = try XCTUnwrap(descendants(of: surface).compactMap { $0 as? NSButton }.first {
            $0.accessibilityLabel()?.hasPrefix(app.name + ",") == true
        })
        XCTAssertEqual(row.bounds.height, 32, accuracy: 1)
        XCTAssertEqual(launcher.resultIdentifiers.first, app.id)

        launcher.setQuery(LauncherCommand.settings.title)
        surface.layoutSubtreeIfNeeded()
        let command = try XCTUnwrap(descendants(of: surface).compactMap { $0 as? NSButton }.first {
            $0.accessibilityLabel()?.hasPrefix(LauncherCommand.settings.title + ",") == true
        })
        let labels = command.subviews.compactMap { $0 as? NSTextField }
        let name = try XCTUnwrap(labels.first { $0.stringValue == LauncherCommand.settings.title })
        let description = try XCTUnwrap(labels.first { $0.stringValue == L("Preferences and shortcuts") })
        XCTAssertEqual(command.bounds.height, row.bounds.height, accuracy: 1)
        XCTAssertGreaterThan(description.frame.minX, name.frame.maxX)
        XCTAssertEqual(description.frame.midY, name.frame.midY, accuracy: 3)
    }

    private func descendants(of view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(descendants(of:))
    }
}
