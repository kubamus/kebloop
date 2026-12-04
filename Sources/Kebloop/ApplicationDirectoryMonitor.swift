import CoreServices
import Darwin
import Foundation

@MainActor
final class ApplicationDirectoryMonitor {
    private var stream: FSEventStreamRef?

    init(roots: [URL], onChange: @escaping @MainActor () -> Void) {
        let directories = roots.map(Self.watchPaths(for:))
        let watchedPaths = Set(directories.map(\.ancestor))
        guard !watchedPaths.isEmpty else { return }

        let handler = EventHandler(roots: directories.map(\.root), watchedPaths: watchedPaths, onChange: onChange)
        defer { withExtendedLifetime(handler) {} }
        var context = FSEventStreamContext(
            version: 0, info: Unmanaged.passUnretained(handler).toOpaque(),
            retain: { pointer in
                guard let pointer else { return nil }
                return UnsafeRawPointer(Unmanaged<EventHandler>.fromOpaque(pointer).retain().toOpaque())
            },
            release: { pointer in
                guard let pointer else { return }
                Unmanaged<EventHandler>.fromOpaque(pointer).release()
            }, copyDescription: nil
        )
        let options = FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagWatchRoot)
        guard let stream = FSEventStreamCreate(
            nil, { _, info, _, paths, flags, _ in
                guard let info else { return }
                let handler = Unmanaged<EventHandler>.fromOpaque(info).takeUnretainedValue()
                let directories = Unmanaged<NSArray>.fromOpaque(paths).takeUnretainedValue()
                MainActor.assumeIsolated {
                    handler.receive(directories, flags: flags)
                }
            }, &context, Array(watchedPaths) as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.5, options
        ) else { return }

        FSEventStreamSetDispatchQueue(stream, .main)
        if FSEventStreamStart(stream) {
            self.stream = stream
        } else {
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
        }
    }

    deinit {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
    }

    private static func watchPaths(for root: URL) -> (root: String, ancestor: String) {
        // Watch the nearest existing ancestor if an app folder has yet to be created.
        var ancestor = root.standardizedFileURL
        var missingComponents: [String] = []
        while ancestor.path != "/" {
            var isDirectory: ObjCBool = false
            if FileManager.default.fileExists(atPath: ancestor.path, isDirectory: &isDirectory),
               isDirectory.boolValue { break }
            missingComponents.append(ancestor.lastPathComponent)
            ancestor.deleteLastPathComponent()
        }

        // FSEvents reports physical paths, such as /private/var instead of /var.
        let ancestorPath: String
        if let resolved = realpath(ancestor.path, nil) {
            ancestorPath = String(cString: resolved)
            free(resolved)
        } else {
            ancestorPath = ancestor.path
        }
        let rootPath = missingComponents.reversed().reduce(ancestorPath) { path, component in
            (path as NSString).appendingPathComponent(component)
        }
        return (rootPath, ancestorPath)
    }

    private final class EventHandler {
        let roots: [String]
        let watchedPaths: Set<String>
        let onChange: @MainActor () -> Void

        init(roots: [String], watchedPaths: Set<String>, onChange: @escaping @MainActor () -> Void) {
            self.roots = roots
            self.watchedPaths = watchedPaths
            self.onChange = onChange
        }

        @MainActor
        func receive(_ directories: NSArray, flags: UnsafePointer<FSEventStreamEventFlags>) {
            let rescan = FSEventStreamEventFlags(kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagRootChanged)
            for (index, directory) in directories.enumerated() {
                if flags[index] & rescan != 0 {
                    onChange()
                    return
                }
                guard let directory = directory as? String else { continue }
                let path = directory.count > 1 && directory.hasSuffix("/") ? String(directory.dropLast()) : directory
                if watchedPaths.contains(path) || roots.contains(where: { path == $0 || path.hasPrefix($0 + "/") }) {
                    onChange()
                    return
                }
            }
        }
    }
}
