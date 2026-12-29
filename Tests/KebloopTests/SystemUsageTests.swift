import XCTest
@testable import Kebloop

final class SystemUsageTests: XCTestCase {
    func testCPUScale() {
        let app = AppUsage(id: "a", name: "Example", cpu: 250)
        XCTAssertEqual(app.cpuPercent(perCore: false, processorCount: 10), 25)
        XCTAssertEqual(app.cpuPercent(perCore: true, processorCount: 10), 250)
        XCTAssertEqual(app.cpuPercent(perCore: false, processorCount: 2), 100)
    }

    func testIndependentTopSix() {
        let apps = (1...8).map { AppUsage(id: String($0), name: "App", cpu: Double($0), memory: UInt64(9 - $0)) }
        XCTAssertEqual(AppUsage.top(apps, by: \.cpu).map(\.id), ["8", "7", "6", "5", "4", "3"])
        XCTAssertEqual(AppUsage.top(apps, by: \.memory).map(\.id), ["1", "2", "3", "4", "5", "6"])
    }

    func testBundledHelperAndParentCycle() {
        let sample = UsageSample(timestamp: 1, processes: [
            3: .init(parent: 1, start: 1, time: 0, memory: 12, bundlePath: "/Example.app"),
            4: .init(parent: 3, start: 1, time: 0, memory: 8),
            5: .init(parent: 6, start: 1, time: 0, memory: 4),
            6: .init(parent: 5, start: 1, time: 0, memory: 4)
        ], ticks: (1, 0, 2, 0), memory: nil)
        let previous = UsageSample(timestamp: 0, processes: [:], ticks: (.max, 0, 0, 0), memory: nil)
        let apps = sample.apps(since: previous, roots: [2: AppUsage(id: "/Example.app", name: "Example")])
        XCTAssertEqual(apps.map(\.memory), [20])
        XCTAssertEqual(sample.cpuPercent(since: previous), 50)
    }

    func testHelpersAndReusedPID() throws {
        let ticks = UInt64((1 / UsageSample.secondsPerTick).rounded())
        let before = UsageSample(timestamp: 1, processes: [
            2: .init(parent: 1, start: 10, time: 0, memory: 10),
            3: .init(parent: 2, start: 20, time: 0, memory: 20)
        ], ticks: (0, 0, 0, 0), memory: nil)
        let after = UsageSample(timestamp: 3, processes: [
            2: .init(parent: 1, start: 10, time: ticks, memory: 12),
            3: .init(parent: 2, start: 30, time: ticks, memory: 24),
            4: .init(parent: 3, start: 40, time: ticks, memory: 6)
        ], ticks: (1, 1, 6, 0), memory: nil)
        let apps = after.apps(since: before, roots: [2: AppUsage(id: "a", name: "Example")])
        XCTAssertEqual(apps.count, 1)
        let app = try XCTUnwrap(apps.first)
        XCTAssertEqual(app.memory, 42)
        XCTAssertEqual(app.cpu, 50, accuracy: 0.001)
        XCTAssertEqual(after.cpuPercent(since: before), 25)
        XCTAssertNil(after.cpuPercent(since: after))
    }
}
