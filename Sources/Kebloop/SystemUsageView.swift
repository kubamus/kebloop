import SwiftUI

struct SystemUsageView: View {
    @AppStorage("systemUsagePerCore") private var perCore = false
    @State private var icons: [String: NSImage] = [:]
    @State private var apps: [AppUsage] = []
    @State private var cpu: Double?
    @State private var memory: UInt64?
    @State private var temperatures: [String: Double] = [:]
    @State private var loaded = false

    private func bytes(_ value: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(value), countStyle: .memory)
    }

    private func percent(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1))) + "%"
    }

    var body: some View {
        VStack(spacing: 20) {
            HStack(alignment: .top, spacing: 16) {
                ranking("CPU", icon: "cpu", summary: cpu.map(percent) ?? "—",
                        fraction: cpu.map { $0 / 100 }, key: \.cpu) { percent($0.cpuPercent(perCore: perCore)) }
                ranking("Memory", icon: "memorychip",
                        summary: memory.map { bytes($0) + " / " + bytes(ProcessInfo.processInfo.physicalMemory) } ?? "—",
                        fraction: memory.map { Double($0) / Double(ProcessInfo.processInfo.physicalMemory) },
                        key: \.memory) { bytes($0.memory) }
            }
            GroupBox {
                HStack(spacing: 20) {
                    if !loaded {
                        ProgressView().controlSize(.small)
                    } else if temperatures.isEmpty {
                        Text(L("Temperature sensors unavailable")).foregroundStyle(.secondary)
                    } else {
                        ForEach(TemperatureSensors.components.filter { temperatures[$0] != nil }, id: \.self) { name in
                            VStack(spacing: 4) {
                                Text(L(name)).foregroundStyle(.secondary)
                                Text("\(temperatures[name, default: 0], specifier: "%.1f") °C")
                                    .font(.title2).monospacedDigit()
                            }.frame(maxWidth: .infinity)
                        }
                    }
                }.frame(maxWidth: .infinity, minHeight: 60).padding(6)
            } label: {
                Label(L("Temperatures"), systemImage: "thermometer.medium")
            }
            HStack {
                Button {
                    perCore.toggle()
                } label: {
                    HStack {
                        Text(perCore ? L("App CPU per core") : L("App CPU across all cores"))
                        Text("⌘1").foregroundStyle(.secondary)
                    }
                }
                .keyboardShortcut("1", modifiers: .command)
                .help(L("Switch between whole CPU and per-core percentages"))
                Spacer()
                Text(L("Updates every 3 seconds."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(22)
        .task {
            var previous = await Task.detached(priority: .utility) { UsageSample.capture() }.value
            try? await Task.sleep(for: .milliseconds(500))
            while !Task.isCancelled {
                let roots = UsageSample.runningApps()
                let baseline = previous
                let (sample, usage, readings) = await Task.detached(priority: .utility) {
                    let sample = UsageSample.capture()
                    return (sample, sample.apps(since: baseline, roots: roots), TemperatureSensors.read())
                }.value
                guard !Task.isCancelled else { return }
                let visible = AppUsage.top(usage, by: \.cpu) + AppUsage.top(usage, by: \.memory)
                let paths = Set(visible.map(\.id))
                icons = icons.filter { paths.contains($0.key) }
                for path in paths where icons[path] == nil {
                    icons[path] = NSWorkspace.shared.icon(forFile: path)
                }
                apps = usage
                cpu = sample.cpuPercent(since: previous)
                memory = sample.memory
                temperatures = readings
                loaded = true
                previous = sample
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    private func ranking<Value: Comparable>(_ title: String, icon: String, summary: String,
                                            fraction: Double?, key: KeyPath<AppUsage, Value>,
                                            format: @escaping (AppUsage) -> String) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 10) {
                Text(summary).font(.title).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                ProgressView(value: min(1, fraction ?? 0))
                Divider()
                if !loaded {
                    ProgressView().controlSize(.small)
                } else if apps.isEmpty {
                    Text(L("No app data available")).foregroundStyle(.secondary)
                }
                ForEach(AppUsage.top(apps, by: key)) { app in
                    HStack {
                        if let icon = icons[app.id] {
                            Image(nsImage: icon).resizable().frame(width: 24, height: 24)
                        }
                        Text(app.name).lineLimit(1).help(app.name)
                        Spacer()
                        Text(format(app)).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }.padding(10).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } label: {
            Label(L(title), systemImage: icon)
        }
    }
}
