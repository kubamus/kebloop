import Foundation

enum SpecializedCalculation {
    case notHandled
    case incomplete
    case result(String)
    case resultWithClipboard(display: String, clipboard: String)
    case failure(String)
}

struct UnitConversionEngine {
    private let locale: Locale

    init(locale: Locale) {
        self.locale = locale
    }

    func recognizesUnit(named name: String) -> Bool {
        unit(named: name) != nil
    }

    func evaluate(_ input: String) -> SpecializedCalculation {
        let separators = matches(of: #"(?i)\s+(to|in|as)(?=\s|$)"#, in: input)
        if !separators.isEmpty {
            for match in separators.reversed() {
                guard let sourceRange = Range(match.range, in: input) else { continue }
                let prefix = String(input[..<sourceRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                let targetText = String(input[sourceRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if targetText.isEmpty {
                    if splitArithmetic(prefix) != nil,
                       case .result = evaluateMixedArithmetic(prefix) { return .incomplete }
                    if separators.count == 1, splitArithmetic(input) != nil {
                        return evaluateMixedArithmetic(input)
                    }
                    if let source = parseQuantity(prefix), unit(named: source.unit) != nil { return .incomplete }
                    continue
                }
                if splitArithmetic(prefix) != nil {
                    return evaluateMixedArithmetic(prefix, targetUnitName: targetText)
                }
                guard let source = parseQuantity(prefix) else { continue }

                guard let sourceUnit = unit(named: source.unit) else {
                    return .failure("Unknown unit “\(source.unit)”.")
                }
                guard let targetUnit = unit(named: targetText) else {
                    return .failure("Unknown unit “\(targetText)”.")
                }
                guard sourceUnit.dimension == targetUnit.dimension else {
                    return .failure("Those units measure different things.")
                }

                let baseValue = source.value * sourceUnit.scale + sourceUnit.offset
                guard baseValue.isFinite else {
                    return .failure("The converted value is outside the supported range.")
                }
                if sourceUnit.dimension == .temperature, baseValue < -0.0000001 {
                    return .failure("That temperature is below absolute zero.")
                }
                let value = (baseValue - targetUnit.offset) / targetUnit.scale
                guard value.isFinite else {
                    return .failure("The converted value is outside the supported range.")
                }
                return .result("\(format(value, locale: locale)) \(targetUnit.symbol)")
            }
        }

        return evaluateMixedArithmetic(input)
    }

    private func evaluateMixedArithmetic(_ input: String, targetUnitName: String? = nil) -> SpecializedCalculation {
        guard let expression = splitArithmetic(input), expression.operators.count > 0 else { return .notHandled }
        guard let first = parseQuantity(expression.terms[0]), let firstUnit = unit(named: first.unit) else { return .notHandled }
        guard firstUnit.dimension != .temperature else {
            return .failure("Adding or subtracting absolute temperatures is not supported.")
        }

        var total = first.value * firstUnit.scale
        guard total.isFinite else { return .failure("The result is outside the supported numeric range.") }
        for index in expression.operators.indices {
            guard let quantity = parseQuantity(expression.terms[index + 1]) else {
                return .failure("Each value needs a unit, such as “2 m + 30 cm”.")
            }
            guard let currentUnit = unit(named: quantity.unit) else {
                return .failure("Unknown unit “\(quantity.unit)”.")
            }
            guard currentUnit.dimension == firstUnit.dimension else {
                return .failure("Those units measure different things.")
            }
            let baseValue = quantity.value * currentUnit.scale
            guard baseValue.isFinite else { return .failure("The result is outside the supported numeric range.") }
            total += expression.operators[index] == "+" ? baseValue : -baseValue
            guard total.isFinite else { return .failure("The result is outside the supported numeric range.") }
        }

        let resultUnit: UnitDefinition
        if let targetUnitName {
            guard let target = unit(named: targetUnitName) else { return .failure("Unknown unit “\(targetUnitName)”.") }
            guard target.dimension == firstUnit.dimension else { return .failure("Those units measure different things.") }
            resultUnit = target
        } else {
            resultUnit = firstUnit
        }

        let value = total / resultUnit.scale
        guard value.isFinite else { return .failure("The result is outside the supported numeric range.") }
        return .result("\(format(value, locale: locale)) \(resultUnit.symbol)")
    }

    private func splitArithmetic(_ input: String) -> (terms: [String], operators: [String])? {
        var terms: [String] = []
        var operators: [String] = []
        var termStart = input.startIndex

        for index in input.indices {
            let character = input[index]
            guard character == "+" || character == "-" else { continue }
            let previous = index == input.startIndex ? nil : input[input.index(before: index)]
            if previous == "e" || previous == "E" { continue }
            let prefix = input[..<index].trimmingCharacters(in: .whitespacesAndNewlines)
            if prefix.isEmpty || ["+", "-", "*", "/", "("].contains(String(prefix.last ?? " ")) { continue }
            terms.append(String(input[termStart..<index]).trimmingCharacters(in: .whitespacesAndNewlines))
            operators.append(String(character))
            termStart = input.index(after: index)
        }

        guard !operators.isEmpty else { return nil }
        terms.append(String(input[termStart...]).trimmingCharacters(in: .whitespacesAndNewlines))
        return (terms, operators)
    }

    private func parseQuantity(_ text: String) -> (value: Double, unit: String)? {
        let amount = #"[+-]?(?:(?:[0-9]+\s+)?[0-9]+\s*/\s*[0-9]+|(?:[0-9]+(?:[.,][0-9]*)?|[.,][0-9]+)(?:[eE][+-]?[0-9]+)?)"#
        guard let match = firstMatch(of: #"^\s*("# + amount + #")\s*(.*?)\s*$"#, in: text),
              let valueRange = Range(match.range(at: 1), in: text),
              let unitRange = Range(match.range(at: 2), in: text) else { return nil }
        let literal = text[valueRange]
        let unit = String(text[unitRange]).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !unit.isEmpty, let value = parseAmount(literal), value.isFinite else { return nil }
        return (value, unit)
    }

    private func parseAmount(_ literal: Substring) -> Double? {
        guard let slash = literal.firstIndex(of: "/") else {
            return Double(literal.replacingOccurrences(of: ",", with: "."))
        }

        let parts = literal[..<slash].split(whereSeparator: \.isWhitespace)
        guard let numerator = parts.last.flatMap({ Double($0) }),
              let denominator = Double(literal[literal.index(after: slash)...].trimmingCharacters(in: .whitespacesAndNewlines)),
              denominator > 0, denominator.isFinite else { return nil }
        guard parts.count == 2 else { return numerator / denominator }

        guard let whole = Double(parts[0]) else { return nil }
        let fraction = numerator / denominator
        return literal.first == "-" ? whole - fraction : whole + fraction
    }

    private func unit(named rawName: String) -> UnitDefinition? {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        let compact = trimmed.replacingOccurrences(of: " ", with: "")

        // Data symbols are case-sensitive: b is a bit and B is a byte.
        if let dataUnit = Self.dataSymbols[compact] { return dataUnit }

        let normalized = Self.normalize(trimmed)
        if let dataUnit = Self.dataNames[normalized] { return dataUnit }
        return Self.units[normalized]
    }

    private func format(_ value: Double, locale: Locale) -> String {
        guard value != 0 else { return "0" }
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.usesSignificantDigits = true
        formatter.minimumSignificantDigits = 1
        formatter.maximumSignificantDigits = 12
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    private func matches(of pattern: String, in text: String) -> [NSTextCheckingResult] {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return [] }
        return expression.matches(in: text, range: NSRange(text.startIndex..., in: text))
    }

    private func firstMatch(of pattern: String, in text: String) -> NSTextCheckingResult? {
        guard let expression = try? NSRegularExpression(pattern: pattern) else { return nil }
        return expression.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))
    }

    private static func normalize(_ name: String) -> String {
        name.lowercased()
            .replacingOccurrences(of: "°", with: "")
            .replacingOccurrences(of: "º", with: "")
            .replacingOccurrences(of: "µ", with: "u")
            .replacingOccurrences(of: "μ", with: "u")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    private static let units: [String: UnitDefinition] = {
        var units: [String: UnitDefinition] = [:]

        func add(_ definition: UnitDefinition, aliases: [String]) {
            for alias in aliases { units[normalize(alias)] = definition }
        }

        let length = UnitDimension.length
        add(UnitDefinition(symbol: "m", dimension: length, scale: 1), aliases: ["m", "meter", "meters", "metre", "metres"])
        add(UnitDefinition(symbol: "km", dimension: length, scale: 1_000), aliases: ["km", "kilometer", "kilometers", "kilometre", "kilometres"])
        add(UnitDefinition(symbol: "cm", dimension: length, scale: 0.01), aliases: ["cm", "centimeter", "centimeters", "centimetre", "centimetres"])
        add(UnitDefinition(symbol: "mm", dimension: length, scale: 0.001), aliases: ["mm", "millimeter", "millimeters", "millimetre", "millimetres"])
        add(UnitDefinition(symbol: "µm", dimension: length, scale: 0.000001), aliases: ["um", "µm", "μm", "micrometer", "micrometers", "micrometre", "micrometres", "micron", "microns"])
        add(UnitDefinition(symbol: "nm", dimension: length, scale: 0.000000001), aliases: ["nm", "nanometer", "nanometers", "nanometre", "nanometres"])
        add(UnitDefinition(symbol: "mi", dimension: length, scale: 1_609.344), aliases: ["mi", "mile", "miles"])
        add(UnitDefinition(symbol: "yd", dimension: length, scale: 0.9144), aliases: ["yd", "yard", "yards"])
        add(UnitDefinition(symbol: "ft", dimension: length, scale: 0.3048), aliases: ["ft", "foot", "feet"])
        add(UnitDefinition(symbol: "in", dimension: length, scale: 0.0254), aliases: ["in", "inch", "inches", "inchs"])

        let area = UnitDimension.area
        add(UnitDefinition(symbol: "cm²", dimension: area, scale: 0.0001), aliases: ["cm²", "cm2", "cm^2", "square centimeter", "square centimeters", "square centimetre", "square centimetres"])
        add(UnitDefinition(symbol: "m²", dimension: area, scale: 1), aliases: ["m²", "m2", "m^2", "sq m", "square meter", "square meters", "square metre", "square metres"])
        add(UnitDefinition(symbol: "km²", dimension: area, scale: 1_000_000), aliases: ["km²", "km2", "km^2", "sq km", "square kilometer", "square kilometers", "square kilometre", "square kilometres"])
        add(UnitDefinition(symbol: "ft²", dimension: area, scale: 0.09290304), aliases: ["ft²", "ft2", "ft^2", "sq ft", "sqft", "square foot", "square feet"])
        add(UnitDefinition(symbol: "mi²", dimension: area, scale: 2_589_988.110336), aliases: ["mi²", "mi2", "mi^2", "sq mi", "square mile", "square miles"])
        add(UnitDefinition(symbol: "ha", dimension: area, scale: 10_000), aliases: ["ha", "hectare", "hectares"])
        add(UnitDefinition(symbol: "ac", dimension: area, scale: 4_046.8564224), aliases: ["ac", "acre", "acres"])

        let volume = UnitDimension.volume
        // A US liquid gallon is 231 cubic inches. An imperial gallon is 4.54609 liters.
        let usGallon = 3.785411784
        let imperialGallon = 4.54609
        add(UnitDefinition(symbol: "mL", dimension: volume, scale: 0.001), aliases: ["ml", "milliliter", "milliliters", "millilitre", "millilitres"])
        add(UnitDefinition(symbol: "L", dimension: volume, scale: 1), aliases: ["l", "liter", "liters", "litre", "litres"])
        add(UnitDefinition(symbol: "m³", dimension: volume, scale: 1_000), aliases: ["m³", "m3", "m^3", "cubic meter", "cubic meters", "cubic metre", "cubic metres"])
        add(UnitDefinition(symbol: "tsp", dimension: volume, scale: usGallon / 768), aliases: ["tsp", "teaspoon", "teaspoons", "us tsp", "us teaspoon", "us teaspoons"])
        add(UnitDefinition(symbol: "tbsp", dimension: volume, scale: usGallon / 256), aliases: ["tbsp", "tablespoon", "tablespoons", "us tbsp", "us tablespoon", "us tablespoons"])
        add(UnitDefinition(symbol: "US fl oz", dimension: volume, scale: usGallon / 128), aliases: ["fl oz", "floz", "fluid ounce", "fluid ounces", "us fl oz", "us fluid ounce", "us fluid ounces"])
        add(UnitDefinition(symbol: "US cup", dimension: volume, scale: usGallon / 16), aliases: ["cup", "cups", "us cup", "us cups"])
        add(UnitDefinition(symbol: "US pt", dimension: volume, scale: usGallon / 8), aliases: ["pt", "pint", "pints", "us pt", "us pint", "us pints"])
        add(UnitDefinition(symbol: "US qt", dimension: volume, scale: usGallon / 4), aliases: ["qt", "quart", "quarts", "us qt", "us quart", "us quarts"])
        add(UnitDefinition(symbol: "US gal", dimension: volume, scale: usGallon), aliases: ["gal", "gallon", "gallons", "us gal", "us gallon", "us gallons"])
        add(UnitDefinition(symbol: "imp fl oz", dimension: volume, scale: imperialGallon / 160), aliases: ["imp fl oz", "imperial fl oz", "imperial fluid ounce", "imperial fluid ounces", "uk fl oz"])
        add(UnitDefinition(symbol: "imp pt", dimension: volume, scale: imperialGallon / 8), aliases: ["imp pt", "imperial pt", "imperial pint", "imperial pints", "uk pt", "uk pint", "uk pints"])
        add(UnitDefinition(symbol: "imp qt", dimension: volume, scale: imperialGallon / 4), aliases: ["imp qt", "imperial qt", "imperial quart", "imperial quarts", "uk qt", "uk quart", "uk quarts"])
        add(UnitDefinition(symbol: "imp gal", dimension: volume, scale: imperialGallon), aliases: ["imp gal", "imperial gal", "imperial gallon", "imperial gallons", "uk gal", "uk gallon", "uk gallons"])

        let mass = UnitDimension.mass
        add(UnitDefinition(symbol: "g", dimension: mass, scale: 1), aliases: ["g", "gram", "grams"])
        add(UnitDefinition(symbol: "kg", dimension: mass, scale: 1_000), aliases: ["kg", "kilogram", "kilograms"])
        add(UnitDefinition(symbol: "mg", dimension: mass, scale: 0.001), aliases: ["mg", "milligram", "milligrams"])
        add(UnitDefinition(symbol: "µg", dimension: mass, scale: 0.000001), aliases: ["ug", "µg", "μg", "mcg", "microgram", "micrograms"])
        add(UnitDefinition(symbol: "lb", dimension: mass, scale: 453.59237), aliases: ["lb", "lbs", "pound", "pounds"])
        add(UnitDefinition(symbol: "oz", dimension: mass, scale: 28.349523125), aliases: ["oz", "ounce", "ounces"])
        add(UnitDefinition(symbol: "st", dimension: mass, scale: 6_350.29318), aliases: ["st", "stone", "stones"])

        let duration = UnitDimension.duration
        add(UnitDefinition(symbol: "ms", dimension: duration, scale: 0.001), aliases: ["ms", "millisecond", "milliseconds"])
        add(UnitDefinition(symbol: "s", dimension: duration, scale: 1), aliases: ["s", "sec", "second", "seconds"])
        add(UnitDefinition(symbol: "min", dimension: duration, scale: 60), aliases: ["min", "minute", "minutes"])
        add(UnitDefinition(symbol: "h", dimension: duration, scale: 3_600), aliases: ["h", "hr", "hrs", "hour", "hours"])
        add(UnitDefinition(symbol: "d", dimension: duration, scale: 86_400), aliases: ["d", "day", "days"])
        add(UnitDefinition(symbol: "wk", dimension: duration, scale: 604_800), aliases: ["wk", "wks", "week", "weeks"])

        let speed = UnitDimension.speed
        add(UnitDefinition(symbol: "m/s", dimension: speed, scale: 1), aliases: ["m/s", "meter per second", "meters per second", "metre per second", "metres per second"])
        add(UnitDefinition(symbol: "km/h", dimension: speed, scale: 1_000 / 3_600), aliases: ["km/h", "kph", "kmph", "kilometer per hour", "kilometers per hour", "kilometre per hour", "kilometres per hour"])
        add(UnitDefinition(symbol: "mph", dimension: speed, scale: 1_609.344 / 3_600), aliases: ["mph", "mi/h", "mile per hour", "miles per hour"])
        add(UnitDefinition(symbol: "kn", dimension: speed, scale: 1_852 / 3_600), aliases: ["kn", "kt", "kts", "knot", "knots"])

        let pressure = UnitDimension.pressure
        add(UnitDefinition(symbol: "Pa", dimension: pressure, scale: 1), aliases: ["pa", "pascal", "pascals"])
        add(UnitDefinition(symbol: "hPa", dimension: pressure, scale: 100), aliases: ["hpa", "hectopascal", "hectopascals"])
        add(UnitDefinition(symbol: "kPa", dimension: pressure, scale: 1_000), aliases: ["kpa", "kilopascal", "kilopascals"])
        add(UnitDefinition(symbol: "MPa", dimension: pressure, scale: 1_000_000), aliases: ["mpa", "megapascal", "megapascals"])
        add(UnitDefinition(symbol: "mbar", dimension: pressure, scale: 100), aliases: ["mbar", "millibar", "millibars"])
        add(UnitDefinition(symbol: "bar", dimension: pressure, scale: 100_000), aliases: ["bar", "bars"])
        add(UnitDefinition(symbol: "atm", dimension: pressure, scale: 101_325), aliases: ["atm", "atmosphere", "atmospheres"])
        add(UnitDefinition(symbol: "psi", dimension: pressure, scale: 0.45359237 * 9.80665 / 0.00064516), aliases: ["psi", "pound per square inch", "pounds per square inch"])

        let temperature = UnitDimension.temperature
        add(UnitDefinition(symbol: "°C", dimension: temperature, scale: 1, offset: 273.15), aliases: ["c", "°c", "ºc", "celsius", "centigrade", "degree c", "degrees c", "degree celsius", "degrees celsius"])
        add(UnitDefinition(symbol: "°F", dimension: temperature, scale: 5 / 9, offset: 255.3722222222222), aliases: ["f", "°f", "ºf", "fahrenheit", "degree f", "degrees f", "degree fahrenheit", "degrees fahrenheit"])
        add(UnitDefinition(symbol: "K", dimension: temperature, scale: 1), aliases: ["k", "kelvin", "kelvins", "degree k", "degrees k"])

        return units
    }()

    private static let dataSymbols: [String: UnitDefinition] = {
        var units: [String: UnitDefinition] = [:]
        let data = UnitDimension.data
        func add(_ symbol: String, _ factor: Double) { units[symbol] = UnitDefinition(symbol: symbol, dimension: data, scale: factor) }
        add("b", 1 / 8)
        add("B", 1)
        add("kb", 1_000 / 8)
        add("kB", 1_000)
        add("Mb", 1_000_000 / 8)
        add("MB", 1_000_000)
        add("Gb", 1_000_000_000 / 8)
        add("GB", 1_000_000_000)
        add("Tb", 1_000_000_000_000 / 8)
        add("TB", 1_000_000_000_000)
        add("Kib", 1_024 / 8)
        add("KiB", 1_024)
        add("Mib", 1_048_576 / 8)
        add("MiB", 1_048_576)
        add("Gib", 1_073_741_824 / 8)
        add("GiB", 1_073_741_824)
        add("Tib", 1_099_511_627_776 / 8)
        add("TiB", 1_099_511_627_776)
        return units
    }()

    private static let dataNames: [String: UnitDefinition] = {
        var names: [String: UnitDefinition] = [:]
        func add(_ symbol: String, _ factor: Double, _ aliases: [String]) {
            let definition = UnitDefinition(symbol: symbol, dimension: .data, scale: factor)
            for alias in aliases { names[normalize(alias)] = definition }
        }
        add("B", 1, ["byte", "bytes"])
        add("kB", 1_000, ["kilobyte", "kilobytes"])
        add("MB", 1_000_000, ["megabyte", "megabytes"])
        add("GB", 1_000_000_000, ["gigabyte", "gigabytes"])
        add("TB", 1_000_000_000_000, ["terabyte", "terabytes"])
        add("KiB", 1_024, ["kibibyte", "kibibytes"])
        add("MiB", 1_048_576, ["mebibyte", "mebibytes"])
        add("GiB", 1_073_741_824, ["gibibyte", "gibibytes"])
        add("TiB", 1_099_511_627_776, ["tebibyte", "tebibytes"])
        add("b", 1 / 8, ["bit", "bits"])
        add("kb", 1_000 / 8, ["kilobit", "kilobits"])
        add("Mb", 1_000_000 / 8, ["megabit", "megabits"])
        add("Gb", 1_000_000_000 / 8, ["gigabit", "gigabits"])
        add("Tb", 1_000_000_000_000 / 8, ["terabit", "terabits"])
        add("Kib", 1_024 / 8, ["kibibit", "kibibits"])
        add("Mib", 1_048_576 / 8, ["mebibit", "mebibits"])
        add("Gib", 1_073_741_824 / 8, ["gibibit", "gibibits"])
        add("Tib", 1_099_511_627_776 / 8, ["tebibit", "tebibits"])
        return names
    }()
}

private enum UnitDimension: Equatable {
    case length
    case area
    case volume
    case mass
    case temperature
    case data
    case duration
    case speed
    case pressure
}

private struct UnitDefinition {
    let symbol: String
    let dimension: UnitDimension
    let scale: Double
    var offset: Double = 0
}
