import AppKit

@MainActor
final class RecentApplications {
    private static let launcherBundleID = "com.kebloop.launcher"
    private let defaults: UserDefaults
    private var paths: [String]

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        paths = defaults.stringArray(forKey: "recentResults") ?? []
    }

    func recordActivation(of application: NSRunningApplication) {
        guard let path = Self.path(for: application) else { return }
        paths.removeAll { $0 == path }
        paths.insert(path, at: 0)
        paths = Array(paths.prefix(20))
        defaults.set(paths, forKey: "recentResults")
    }

    func latest(in applications: [IndexedApplication], running: [NSRunningApplication]) -> [IndexedApplication] {
        let pathsByLaunchDate = running
            .sorted { ($0.launchDate ?? .distantPast) > ($1.launchDate ?? .distantPast) }
            .compactMap(Self.path(for:))
        let candidates = applications.filter { $0.bundleIdentifier != Self.launcherBundleID }
        let applicationsByPath = Dictionary(uniqueKeysWithValues: candidates.map { ($0.path, $0) })
        var seen = Set<String>()
        let recent = (paths + pathsByLaunchDate)
            .filter { seen.insert($0).inserted }
            .compactMap { applicationsByPath[$0] }
        return Array(recent.prefix(4))
    }

    private static func path(for application: NSRunningApplication) -> String? {
        guard application.activationPolicy == .regular,
              application.bundleIdentifier != launcherBundleID,
              application.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return nil }
        return application.bundleURL?.standardizedFileURL.path
    }
}
