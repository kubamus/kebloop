import IOKit

/// Read-only access to the temperatures exposed by the Mac's System Management Controller.
enum TemperatureSensors {
    // Sensor keys vary by Mac model. Prefer package/die sensors when available and
    // return only components with a plausible reading from a supported sensor.
    private static let componentKeys: [(String, [String])] = [
        ("CPU", ["TCMb", "TCAD", "TC0D", "TC0P", "Tp01", "Tp00", "Te05"]),
        ("GPU", ["Tg0H", "Tg0d", "Tg0j", "Tg05", "Tg0f", "Tg0U", "Tf14", "TG0D", "TGDD", "TCGC", "TG0P"]),
        ("Battery", ["TB0T", "TB1T"]),
        ("SSD", ["TH0x", "TH0T"])
    ]

    static let components = componentKeys.map { $0.0 }

    static func read() -> [String: Double] {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return [:] }
        defer { IOObjectRelease(service) }

        var connection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else { return [:] }
        defer { IOServiceClose(connection) }

        var temperatures: [String: Double] = [:]
        for (component, keys) in componentKeys {
            for key in keys {
                if let temperature = readTemperature(key, on: connection) {
                    temperatures[component] = temperature
                    break
                }
            }
        }
        return temperatures
    }

    private enum Command: UInt8 {
        case readBytes = 5
        case readKeyInfo = 9
    }

    // AppleSMC uses an 80-byte C struct for both input and output to selector 2.
    // Write the wire offsets directly because Swift structs can have a different layout.
    private enum Packet {
        static let size = 80
        static let dataSize = 28
        static let dataType = 32
        static let result = 40
        static let command = 42
        static let bytes = 48
    }

    private static func readTemperature(_ name: String, on connection: io_connect_t) -> Double? {
        let key = fourCC(name)
        guard let info = call(.readKeyInfo, key: key, on: connection) else { return nil }
        let size = info.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: Packet.dataSize, as: UInt32.self) }
        let type = info.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: Packet.dataType, as: UInt32.self) }
        let isFloat = size == 4 && type == fourCC("flt ")
        let isFixedPoint = size == 2 && type == fourCC("sp78")
        guard isFloat || isFixedPoint,
              let data = call(.readBytes, key: key, size: size, on: connection) else { return nil }

        let temperature: Double
        if isFloat {
            let bits = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: Packet.bytes, as: UInt32.self) }
            temperature = Double(Float(bitPattern: UInt32(littleEndian: bits)))
        } else {
            let bits = (UInt16(data[Packet.bytes]) << 8) | UInt16(data[Packet.bytes + 1])
            temperature = Double(Int16(bitPattern: bits)) / 256
        }
        // Inactive sensors can return zero or implausible values.
        return temperature > 0 && temperature <= 130 ? temperature : nil
    }

    private static func fourCC(_ name: String) -> UInt32 {
        name.utf8.reduce(0) { ($0 << 8) | UInt32($1) }
    }

    private static func call(
        _ command: Command,
        key: UInt32,
        size: UInt32 = 0,
        on connection: io_connect_t
    ) -> [UInt8]? {
        var input = [UInt8](repeating: 0, count: Packet.size)
        input.withUnsafeMutableBytes { packet in
            packet.storeBytes(of: key, as: UInt32.self)
            packet.storeBytes(of: size, toByteOffset: Packet.dataSize, as: UInt32.self)
            packet[Packet.command] = command.rawValue
        }

        var output = [UInt8](repeating: 0, count: Packet.size)
        var outputSize = Packet.size
        let status = input.withUnsafeBytes { request in
            output.withUnsafeMutableBytes { response in
                IOConnectCallStructMethod(connection, 2, request.baseAddress, request.count, response.baseAddress, &outputSize)
            }
        }
        guard status == KERN_SUCCESS, outputSize == Packet.size, output[Packet.result] == 0 else { return nil }
        return output
    }
}
