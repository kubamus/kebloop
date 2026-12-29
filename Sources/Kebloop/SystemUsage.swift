import AppKit

struct AppUsage: Identifiable {
    let id: String
    let name: String
    var cpu = 0.0
    var memory: UInt64 = 0

    func cpuPercent(perCore: Bool, processorCount: Int = ProcessInfo.processInfo.activeProcessorCount) -> Double {
        perCore ? cpu : min(100, cpu / Double(max(1, processorCount)))
    }

    static func top<Value: Comparable>(_ apps: [AppUsage], by key: KeyPath<AppUsage, Value>) -> [AppUsage] {
        Array(apps.sorted {
            let a = $0[keyPath: key], b = $1[keyPath: key]
            if a != b { return a > b }
            if $0.name != $1.name { return $0.name < $1.name }
            return $0.id < $1.id
        }.prefix(6))
    }
}

struct UsageSample {
    struct Process {
        let parent: pid_t
        let start: UInt64
        let time: UInt64
        let memory: UInt64
        var bundlePath: String? = nil
    }

    let timestamp: TimeInterval
    let processes: [pid_t: Process]
    let ticks: (UInt32, UInt32, UInt32, UInt32)?
    let memory: UInt64?

    static func capture() -> UsageSample {
        let timestamp = ProcessInfo.processInfo.systemUptime
        var processes: [pid_t: Process] = [:]
        var ids = [pid_t](repeating: 0, count: max(0, Int(proc_listallpids(nil, 0))) + 256)
        let size = Int32(ids.count * MemoryLayout<pid_t>.stride)
        let count = proc_listallpids(&ids, size)
        var path = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        for pid in ids.prefix(max(0, Int(count))) where pid > 0 {
            var info = proc_taskallinfo()
            let length = Int32(MemoryLayout.size(ofValue: info))
            guard proc_pidinfo(pid, PROC_PIDTASKALLINFO, 0, &info, length) == length else { continue }
            let task = info.ptinfo, bsd = info.pbsd
            var usage = rusage_info_v2()
            let status = withUnsafeMutablePointer(to: &usage) {
                $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(pid, RUSAGE_INFO_V2, $0)
                }
            }
            // launchd may start a bundled helper directly, outside its app's process tree.
            var bundlePath: String?
            if bsd.pbi_ppid == 1, proc_pidpath(pid, &path, UInt32(path.count)) > 0 {
                let executable = String(cString: path)
                if let range = executable.range(of: ".app/Contents/") {
                    bundlePath = String(executable[..<range.lowerBound]) + ".app"
                }
            }
            processes[pid] = Process(parent: pid_t(bsd.pbi_ppid),
                start: bsd.pbi_start_tvsec * 1_000_000 + bsd.pbi_start_tvusec,
                time: task.pti_total_user + task.pti_total_system, memory: status == 0 ? usage.ri_phys_footprint : task.pti_resident_size,
                bundlePath: bundlePath)
        }

        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }
        var cpu = host_cpu_load_info()
        var cpuCount = mach_msg_type_number_t(MemoryLayout.size(ofValue: cpu) / MemoryLayout<integer_t>.size)
        let cpuResult = withUnsafeMutablePointer(to: &cpu) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(cpuCount)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &cpuCount)
            }
        }
        var vm = vm_statistics64()
        var vmCount = mach_msg_type_number_t(MemoryLayout.size(ofValue: vm) / MemoryLayout<integer_t>.size)
        let vmResult = withUnsafeMutablePointer(to: &vm) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(vmCount)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &vmCount)
            }
        }
        var pageSize: vm_size_t = 0
        let pageResult = host_page_size(host, &pageSize)
        let anonymous = vm.internal_page_count - min(vm.internal_page_count, vm.purgeable_count)
        let pages = UInt64(anonymous) + UInt64(vm.wire_count) + UInt64(vm.compressor_page_count)
        return UsageSample(timestamp: timestamp, processes: processes,
            ticks: cpuResult == KERN_SUCCESS ? cpu.cpu_ticks : nil,
            memory: vmResult == KERN_SUCCESS && pageResult == KERN_SUCCESS ? pages * UInt64(pageSize) : nil)
    }

    func cpuPercent(since previous: UsageSample) -> Double? {
        guard let a = previous.ticks, let b = ticks else { return nil }
        let busy = Double(b.0 &- a.0) + Double(b.1 &- a.1) + Double(b.3 &- a.3)
        let total = busy + Double(b.2 &- a.2)
        return total > 0 ? 100 * busy / total : nil
    }

    @MainActor static func runningApps() -> [pid_t: AppUsage] {
        var roots: [pid_t: AppUsage] = [:]
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy != .prohibited {
            guard let url = app.bundleURL, url.pathExtension == "app",
                  app.activationPolicy == .regular || !url.path.hasPrefix("/System/Library/"),
                  !url.path.contains(".app/Contents/"), let name = app.localizedName else { continue }
            roots[app.processIdentifier] = AppUsage(id: url.path, name: name)
        }
        return roots
    }

    static let secondsPerTick: Double = {
        var scale = mach_timebase_info_data_t()
        mach_timebase_info(&scale)
        return Double(scale.numer) / Double(scale.denom) / 1e9
    }()

    func apps(since previous: UsageSample, roots: [pid_t: AppUsage]) -> [AppUsage] {
        var totals: [String: AppUsage] = [:]
        let elapsed = timestamp - previous.timestamp
        var owners = roots
        var byPath: [String: AppUsage] = [:]
        for app in roots.values { byPath[app.id] = app }
        for (pid, process) in processes where owners[pid] == nil {
            if let path = process.bundlePath { owners[pid] = byPath[path] }
        }
        var seen = Set<pid_t>()
        for (pid, process) in processes {
            var owner = pid
            seen.removeAll(keepingCapacity: true)
            while owners[owner] == nil, let parent = processes[owner]?.parent, seen.insert(owner).inserted {
                owner = parent
            }
            guard let app = owners[owner] else { continue }
            for child in seen { owners[child] = app }
            var usage = totals[app.id] ?? app
            usage.memory += process.memory
            if let old = previous.processes[pid], old.start == process.start, elapsed > 0, process.time >= old.time {
                // Task CPU time uses Mach ticks. One fully busy core is 100%.
                usage.cpu += Double(process.time - old.time) * Self.secondsPerTick / elapsed * 100
            }
            totals[app.id] = usage
        }
        return Array(totals.values)
    }
}
