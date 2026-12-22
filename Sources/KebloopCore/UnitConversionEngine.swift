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
                guard let source = parseQuantity(prefix) else {
                    // “kg to lbs” without an amount shows the value of one unit. Anything that is
                    // not a pair of compatible units stays an ordinary search.
                    if let sourceUnit = unit(named: prefix), let targetUnit = unit(named: targetText),
                       sourceUnit.dimension == targetUnit.dimension, sourceUnit.symbol != targetUnit.symbol,
                       case .result(let converted) = convert(1, from: sourceUnit, to: targetUnit) {
                        return .resultWithClipboard(display: "1 \(sourceUnit.symbol) = \(converted)", clipboard: converted)
                    }
                    continue
                }

                guard let sourceUnit = unit(named: source.unit) else {
                    return .failure("Unknown unit “\(source.unit)”.")
                }
                guard let targetUnit = unit(named: targetText) else {
                    return .failure("Unknown unit “\(targetText)”.")
                }
                guard sourceUnit.dimension == targetUnit.dimension else {
                    return .failure("Those units measure different things.")
                }

                return convert(source.value, from: sourceUnit, to: targetUnit)
            }
        }

        if let result = convertToCounterpart(input) { return result }
        return evaluateMixedArithmetic(input)
    }

    /// Converts a lone quantity such as “100kg” to the unit people usually want it in.
    private func convertToCounterpart(_ input: String) -> SpecializedCalculation? {
        guard let source = parseQuantity(input), !Self.searchLikeUnitNames.contains(source.unit.lowercased()),
              let sourceUnit = unit(named: source.unit),
              let targetName = Self.counterparts[sourceUnit.symbol], let targetUnit = unit(named: targetName),
              case .result(let converted) = convert(source.value, from: sourceUnit, to: targetUnit) else { return nil }
        return .resultWithClipboard(
            display: "\(format(source.value, locale: locale)) \(sourceUnit.symbol) = \(converted)",
            clipboard: converted
        )
    }

    private func convert(_ amount: Double, from source: UnitDefinition, to target: UnitDefinition) -> SpecializedCalculation {
        let baseValue = source.isReciprocal ? source.scale / amount : amount * source.scale + source.offset
        guard baseValue.isFinite else {
            return .failure("The converted value is outside the supported range.")
        }
        if source.dimension == .temperature, baseValue < -0.0000001 {
            return .failure("That temperature is below absolute zero.")
        }
        let value = target.isReciprocal ? target.scale / baseValue : (baseValue - target.offset) / target.scale
        guard value.isFinite else {
            return .failure("The converted value is outside the supported range.")
        }
        return .result("\(format(value, locale: locale)) \(target.symbol)")
    }

    private func evaluateMixedArithmetic(_ input: String, targetUnitName: String? = nil) -> SpecializedCalculation {
        guard let expression = splitArithmetic(input), expression.operators.count > 0 else { return .notHandled }
        guard let first = parseQuantity(expression.terms[0]), let firstUnit = unit(named: first.unit) else { return .notHandled }
        guard firstUnit.dimension != .temperature else {
            return .failure("Adding or subtracting absolute temperatures is not supported.")
        }

        guard firstUnit.dimension != .fuelEconomy else {
            return .failure("Adding or subtracting fuel economy values is not supported.")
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

    /// Without a target unit, “3d”, “4k”, or “5s” is more likely a search than a quantity.
    private static let searchLikeUnitNames: Set<String> = ["d", "k", "s", "t", "w", "n", "j"]

    /// Default target for a quantity typed without one, keyed by unit symbol.
    private static let counterparts: [String: String] = [
        "m": "ft", "km": "mi", "cm": "in", "mm": "in", "dm": "in",
        "mi": "km", "yd": "m", "ft": "m", "in": "cm", "nmi": "km",
        "mm²": "in²", "cm²": "in²", "m²": "ft²", "km²": "mi²", "ha": "ac",
        "in²": "cm²", "ft²": "m²", "yd²": "m²", "mi²": "km²", "ac": "ha",
        "mL": "fl oz", "cL": "fl oz", "dL": "cup", "L": "gal", "cm³": "in³", "m³": "ft³",
        "tsp": "ml", "tbsp": "ml", "US fl oz": "ml", "US cup": "ml", "US pt": "ml", "US qt": "l", "US gal": "l",
        "imp fl oz": "ml", "imp pt": "ml", "imp qt": "l", "imp gal": "l",
        "in³": "cm³", "ft³": "m³", "yd³": "m³",
        "g": "oz", "dag": "oz", "kg": "lb", "t": "lb", "oz": "g", "lb": "kg", "st": "kg",
        "US ton": "kg", "imp ton": "kg", "ct": "g", "gr": "mg",
        "°C": "°F", "°F": "°C", "K": "°C",
        "min": "h", "h": "min", "d": "h", "wk": "d", "mo": "d", "yr": "d",
        "m/s": "km/h", "km/h": "mph", "mph": "km/h", "kn": "km/h", "ft/s": "m/s", "km/s": "km/h",
        "hPa": "mmhg", "kPa": "psi", "MPa": "psi", "bar": "psi", "atm": "kpa", "psi": "bar", "mmHg": "hpa", "inHg": "hpa",
        "kJ": "kcal", "MJ": "kwh", "kcal": "kj", "kWh": "mj", "BTU": "kj",
        "kW": "hp", "hp": "kw", "PS": "kw", "BTU/h": "w",
        "kgf": "n", "lbf": "n", "N·m": "lb ft", "lb·ft": "n m", "kgf·m": "n m",
        "rpm": "hz", "rad": "deg", "°": "rad",
        "L/100 km": "mpg", "km/L": "mpg", "US mpg": "l/100km", "imp mpg": "l/100km",
        "Mbps": "MB/s", "Gbps": "MB/s", "MB/s": "mbps", "GB/s": "gbps"
    ]

    /// Entries whose source or target is not a known unit of the same kind; checked by tests.
    static var unresolvedCounterparts: [String] {
        let engine = UnitConversionEngine(locale: Locale(identifier: "en_US_POSIX"))
        return counterparts.filter { source, target in
            guard let from = engine.unit(named: source), let to = engine.unit(named: target) else { return true }
            return from.symbol != source || from.dimension != to.dimension || from.symbol == to.symbol
        }.map(\.key).sorted()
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
        add(UnitDefinition(symbol: "dm", dimension: length, scale: 0.1), aliases: ["dm", "decimeter", "decimeters", "decimetre", "decimetres"])
        add(UnitDefinition(symbol: "nmi", dimension: length, scale: 1_852), aliases: ["nmi", "nautical mile", "nautical miles"])
        add(UnitDefinition(symbol: "au", dimension: length, scale: 149_597_870_700), aliases: ["au", "astronomical unit", "astronomical units"])
        add(UnitDefinition(symbol: "ly", dimension: length, scale: 9_460_730_472_580_800), aliases: ["ly", "light year", "light years", "lightyear", "lightyears"])

        let area = UnitDimension.area
        add(UnitDefinition(symbol: "cm²", dimension: area, scale: 0.0001), aliases: ["cm²", "cm2", "cm^2", "square centimeter", "square centimeters", "square centimetre", "square centimetres"])
        add(UnitDefinition(symbol: "m²", dimension: area, scale: 1), aliases: ["m²", "m2", "m^2", "sq m", "square meter", "square meters", "square metre", "square metres"])
        add(UnitDefinition(symbol: "km²", dimension: area, scale: 1_000_000), aliases: ["km²", "km2", "km^2", "sq km", "square kilometer", "square kilometers", "square kilometre", "square kilometres"])
        add(UnitDefinition(symbol: "ft²", dimension: area, scale: 0.09290304), aliases: ["ft²", "ft2", "ft^2", "sq ft", "sqft", "square foot", "square feet"])
        add(UnitDefinition(symbol: "mi²", dimension: area, scale: 2_589_988.110336), aliases: ["mi²", "mi2", "mi^2", "sq mi", "square mile", "square miles"])
        add(UnitDefinition(symbol: "ha", dimension: area, scale: 10_000), aliases: ["ha", "hectare", "hectares"])
        add(UnitDefinition(symbol: "ac", dimension: area, scale: 4_046.8564224), aliases: ["ac", "acre", "acres"])
        add(UnitDefinition(symbol: "mm²", dimension: area, scale: 0.000001), aliases: ["mm²", "mm2", "mm^2", "sq mm", "square millimeter", "square millimeters", "square millimetre", "square millimetres"])
        add(UnitDefinition(symbol: "in²", dimension: area, scale: 0.00064516), aliases: ["in²", "in2", "in^2", "sq in", "square inch", "square inches"])
        add(UnitDefinition(symbol: "yd²", dimension: area, scale: 0.83612736), aliases: ["yd²", "yd2", "yd^2", "sq yd", "square yard", "square yards"])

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
        add(UnitDefinition(symbol: "cL", dimension: volume, scale: 0.01), aliases: ["cl", "centiliter", "centiliters", "centilitre", "centilitres"])
        add(UnitDefinition(symbol: "dL", dimension: volume, scale: 0.1), aliases: ["dl", "deciliter", "deciliters", "decilitre", "decilitres"])
        add(UnitDefinition(symbol: "cm³", dimension: volume, scale: 0.001), aliases: ["cm³", "cm3", "cm^3", "cc", "cubic centimeter", "cubic centimeters", "cubic centimetre", "cubic centimetres"])
        add(UnitDefinition(symbol: "in³", dimension: volume, scale: 0.016387064), aliases: ["in³", "in3", "in^3", "cu in", "cubic inch", "cubic inches"])
        add(UnitDefinition(symbol: "ft³", dimension: volume, scale: 28.316846592), aliases: ["ft³", "ft3", "ft^3", "cu ft", "cubic foot", "cubic feet"])
        add(UnitDefinition(symbol: "yd³", dimension: volume, scale: 764.554857984), aliases: ["yd³", "yd3", "yd^3", "cu yd", "cubic yard", "cubic yards"])

        let mass = UnitDimension.mass
        add(UnitDefinition(symbol: "g", dimension: mass, scale: 1), aliases: ["g", "gram", "grams"])
        add(UnitDefinition(symbol: "kg", dimension: mass, scale: 1_000), aliases: ["kg", "kilogram", "kilograms"])
        add(UnitDefinition(symbol: "mg", dimension: mass, scale: 0.001), aliases: ["mg", "milligram", "milligrams"])
        add(UnitDefinition(symbol: "µg", dimension: mass, scale: 0.000001), aliases: ["ug", "µg", "μg", "mcg", "microgram", "micrograms"])
        add(UnitDefinition(symbol: "lb", dimension: mass, scale: 453.59237), aliases: ["lb", "lbs", "pound", "pounds"])
        add(UnitDefinition(symbol: "oz", dimension: mass, scale: 28.349523125), aliases: ["oz", "ounce", "ounces"])
        add(UnitDefinition(symbol: "st", dimension: mass, scale: 6_350.29318), aliases: ["st", "stone", "stones"])
        add(UnitDefinition(symbol: "dag", dimension: mass, scale: 10), aliases: ["dag", "dkg", "decagram", "decagrams", "dekagram", "dekagrams"])
        add(UnitDefinition(symbol: "t", dimension: mass, scale: 1_000_000), aliases: ["t", "tonne", "tonnes", "metric ton", "metric tons"])
        // Like the cooking measures, an unqualified ton is the US customary one.
        add(UnitDefinition(symbol: "US ton", dimension: mass, scale: 907_184.74), aliases: ["ton", "tons", "us ton", "us tons", "short ton", "short tons"])
        add(UnitDefinition(symbol: "imp ton", dimension: mass, scale: 1_016_046.9088), aliases: ["imp ton", "imp tons", "imperial ton", "imperial tons", "uk ton", "uk tons", "long ton", "long tons"])
        add(UnitDefinition(symbol: "ct", dimension: mass, scale: 0.2), aliases: ["ct", "carat", "carats"])
        add(UnitDefinition(symbol: "gr", dimension: mass, scale: 0.06479891), aliases: ["gr", "grain", "grains"])

        let duration = UnitDimension.duration
        add(UnitDefinition(symbol: "ms", dimension: duration, scale: 0.001), aliases: ["ms", "millisecond", "milliseconds"])
        add(UnitDefinition(symbol: "s", dimension: duration, scale: 1), aliases: ["s", "sec", "second", "seconds"])
        add(UnitDefinition(symbol: "min", dimension: duration, scale: 60), aliases: ["min", "minute", "minutes"])
        add(UnitDefinition(symbol: "h", dimension: duration, scale: 3_600), aliases: ["h", "hr", "hrs", "hour", "hours"])
        add(UnitDefinition(symbol: "d", dimension: duration, scale: 86_400), aliases: ["d", "day", "days"])
        add(UnitDefinition(symbol: "wk", dimension: duration, scale: 604_800), aliases: ["wk", "wks", "week", "weeks"])
        add(UnitDefinition(symbol: "ns", dimension: duration, scale: 0.000000001), aliases: ["ns", "nanosecond", "nanoseconds"])
        add(UnitDefinition(symbol: "µs", dimension: duration, scale: 0.000001), aliases: ["us", "µs", "μs", "microsecond", "microseconds"])
        // Months and years use the average Gregorian length of 365.2425 days a year.
        add(UnitDefinition(symbol: "mo", dimension: duration, scale: 365.2425 * 86_400 / 12), aliases: ["mo", "mth", "month", "months"])
        add(UnitDefinition(symbol: "yr", dimension: duration, scale: 365.2425 * 86_400), aliases: ["yr", "yrs", "year", "years"])

        let speed = UnitDimension.speed
        add(UnitDefinition(symbol: "m/s", dimension: speed, scale: 1), aliases: ["m/s", "meter per second", "meters per second", "metre per second", "metres per second"])
        add(UnitDefinition(symbol: "km/h", dimension: speed, scale: 1_000 / 3_600), aliases: ["km/h", "kph", "kmph", "kilometer per hour", "kilometers per hour", "kilometre per hour", "kilometres per hour"])
        add(UnitDefinition(symbol: "mph", dimension: speed, scale: 1_609.344 / 3_600), aliases: ["mph", "mi/h", "mile per hour", "miles per hour"])
        add(UnitDefinition(symbol: "kn", dimension: speed, scale: 1_852 / 3_600), aliases: ["kn", "kt", "kts", "knot", "knots"])
        add(UnitDefinition(symbol: "ft/s", dimension: speed, scale: 0.3048), aliases: ["ft/s", "fps", "foot per second", "feet per second"])
        add(UnitDefinition(symbol: "km/s", dimension: speed, scale: 1_000), aliases: ["km/s", "kilometer per second", "kilometers per second", "kilometre per second", "kilometres per second"])

        let pressure = UnitDimension.pressure
        add(UnitDefinition(symbol: "Pa", dimension: pressure, scale: 1), aliases: ["pa", "pascal", "pascals"])
        add(UnitDefinition(symbol: "hPa", dimension: pressure, scale: 100), aliases: ["hpa", "hectopascal", "hectopascals"])
        add(UnitDefinition(symbol: "kPa", dimension: pressure, scale: 1_000), aliases: ["kpa", "kilopascal", "kilopascals"])
        add(UnitDefinition(symbol: "MPa", dimension: pressure, scale: 1_000_000), aliases: ["mpa", "megapascal", "megapascals"])
        add(UnitDefinition(symbol: "mbar", dimension: pressure, scale: 100), aliases: ["mbar", "millibar", "millibars"])
        add(UnitDefinition(symbol: "bar", dimension: pressure, scale: 100_000), aliases: ["bar", "bars"])
        add(UnitDefinition(symbol: "atm", dimension: pressure, scale: 101_325), aliases: ["atm", "atmosphere", "atmospheres"])
        add(UnitDefinition(symbol: "psi", dimension: pressure, scale: 0.45359237 * 9.80665 / 0.00064516), aliases: ["psi", "pound per square inch", "pounds per square inch"])
        add(UnitDefinition(symbol: "mmHg", dimension: pressure, scale: 133.322387415), aliases: ["mmhg", "millimeter of mercury", "millimeters of mercury"])
        add(UnitDefinition(symbol: "Torr", dimension: pressure, scale: 101_325 / 760), aliases: ["torr"])
        add(UnitDefinition(symbol: "inHg", dimension: pressure, scale: 3_386.388640341), aliases: ["inhg", "inch of mercury", "inches of mercury"])

        let energy = UnitDimension.energy
        add(UnitDefinition(symbol: "J", dimension: energy, scale: 1), aliases: ["j", "joule", "joules"])
        add(UnitDefinition(symbol: "kJ", dimension: energy, scale: 1_000), aliases: ["kj", "kilojoule", "kilojoules"])
        add(UnitDefinition(symbol: "MJ", dimension: energy, scale: 1_000_000), aliases: ["mj", "megajoule", "megajoules"])
        add(UnitDefinition(symbol: "cal", dimension: energy, scale: 4.184), aliases: ["cal", "calorie", "calories"])
        add(UnitDefinition(symbol: "kcal", dimension: energy, scale: 4_184), aliases: ["kcal", "kilocalorie", "kilocalories"])
        add(UnitDefinition(symbol: "Wh", dimension: energy, scale: 3_600), aliases: ["wh", "watt hour", "watt hours"])
        add(UnitDefinition(symbol: "kWh", dimension: energy, scale: 3_600_000), aliases: ["kwh", "kilowatt hour", "kilowatt hours"])
        add(UnitDefinition(symbol: "MWh", dimension: energy, scale: 3_600_000_000), aliases: ["mwh", "megawatt hour", "megawatt hours"])
        add(UnitDefinition(symbol: "BTU", dimension: energy, scale: 1_055.05585262), aliases: ["btu", "btus", "british thermal unit", "british thermal units"])
        add(UnitDefinition(symbol: "eV", dimension: energy, scale: 1.602176634e-19), aliases: ["ev", "electronvolt", "electronvolts"])

        let power = UnitDimension.power
        add(UnitDefinition(symbol: "W", dimension: power, scale: 1), aliases: ["w", "watt", "watts"])
        add(UnitDefinition(symbol: "kW", dimension: power, scale: 1_000), aliases: ["kw", "kilowatt", "kilowatts"])
        add(UnitDefinition(symbol: "MW", dimension: power, scale: 1_000_000), aliases: ["mw", "megawatt", "megawatts"])
        add(UnitDefinition(symbol: "GW", dimension: power, scale: 1_000_000_000), aliases: ["gw", "gigawatt", "gigawatts"])
        add(UnitDefinition(symbol: "hp", dimension: power, scale: 550 * 0.3048 * 0.45359237 * 9.80665), aliases: ["hp", "bhp", "horsepower", "mechanical horsepower"])
        add(UnitDefinition(symbol: "PS", dimension: power, scale: 75 * 9.80665), aliases: ["ps", "cv", "metric hp", "metric horsepower"])
        add(UnitDefinition(symbol: "BTU/h", dimension: power, scale: 1_055.05585262 / 3_600), aliases: ["btu/h", "btu/hr", "btu per hour"])

        let force = UnitDimension.force
        add(UnitDefinition(symbol: "N", dimension: force, scale: 1), aliases: ["n", "newton", "newtons"])
        add(UnitDefinition(symbol: "kN", dimension: force, scale: 1_000), aliases: ["kilonewton", "kilonewtons"])
        add(UnitDefinition(symbol: "kgf", dimension: force, scale: 9.80665), aliases: ["kgf", "kilogram force"])
        add(UnitDefinition(symbol: "lbf", dimension: force, scale: 0.45359237 * 9.80665), aliases: ["lbf", "pound force"])

        let torque = UnitDimension.torque
        add(UnitDefinition(symbol: "N·m", dimension: torque, scale: 1), aliases: ["n·m", "n m", "n*m", "newton meter", "newton meters", "newton metre", "newton metres"])
        add(UnitDefinition(symbol: "kgf·m", dimension: torque, scale: 9.80665), aliases: ["kgf·m", "kgf m", "kgfm"])
        add(UnitDefinition(symbol: "lb·ft", dimension: torque, scale: 0.45359237 * 9.80665 * 0.3048), aliases: ["lb·ft", "lb ft", "lbft", "lbf ft", "ft lb", "ftlb", "ft lbs", "foot pound", "foot pounds", "pound foot", "pound feet"])

        let frequency = UnitDimension.frequency
        add(UnitDefinition(symbol: "Hz", dimension: frequency, scale: 1), aliases: ["hz", "hertz"])
        add(UnitDefinition(symbol: "kHz", dimension: frequency, scale: 1_000), aliases: ["khz", "kilohertz"])
        add(UnitDefinition(symbol: "MHz", dimension: frequency, scale: 1_000_000), aliases: ["mhz", "megahertz"])
        add(UnitDefinition(symbol: "GHz", dimension: frequency, scale: 1_000_000_000), aliases: ["ghz", "gigahertz"])
        add(UnitDefinition(symbol: "rpm", dimension: frequency, scale: 1.0 / 60), aliases: ["rpm", "revolutions per minute"])

        let angle = UnitDimension.angle
        add(UnitDefinition(symbol: "°", dimension: angle, scale: 1), aliases: ["°", "deg", "degree", "degrees"])
        add(UnitDefinition(symbol: "rad", dimension: angle, scale: 180 / Double.pi), aliases: ["rad", "radian", "radians"])
        add(UnitDefinition(symbol: "gon", dimension: angle, scale: 0.9), aliases: ["gon", "grad", "gradian", "gradians"])
        add(UnitDefinition(symbol: "turn", dimension: angle, scale: 360), aliases: ["turn", "turns", "revolution", "revolutions"])
        add(UnitDefinition(symbol: "arcmin", dimension: angle, scale: 1.0 / 60), aliases: ["arcmin", "arcminute", "arcminutes"])
        add(UnitDefinition(symbol: "arcsec", dimension: angle, scale: 1.0 / 3_600), aliases: ["arcsec", "arcsecond", "arcseconds"])

        // The base is km/L. L/100 km is inversely proportional to it.
        let fuelEconomy = UnitDimension.fuelEconomy
        add(UnitDefinition(symbol: "km/L", dimension: fuelEconomy, scale: 1), aliases: ["km/l", "kilometers per liter", "kilometres per litre"])
        add(UnitDefinition(symbol: "L/100 km", dimension: fuelEconomy, scale: 100, isReciprocal: true), aliases: ["l/100km", "l/100 km", "liters per 100 km", "litres per 100 km", "liters per 100 kilometers", "litres per 100 kilometres"])
        add(UnitDefinition(symbol: "US mpg", dimension: fuelEconomy, scale: 1.609344 / usGallon), aliases: ["mpg", "us mpg", "miles per gallon"])
        add(UnitDefinition(symbol: "imp mpg", dimension: fuelEconomy, scale: 1.609344 / imperialGallon), aliases: ["imp mpg", "imperial mpg", "uk mpg", "miles per imperial gallon"])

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
        add("Pb", 1e15 / 8)
        add("PB", 1e15)
        add("Kib", 1_024 / 8)
        add("KiB", 1_024)
        add("Mib", 1_048_576 / 8)
        add("MiB", 1_048_576)
        add("Gib", 1_073_741_824 / 8)
        add("GiB", 1_073_741_824)
        add("Tib", 1_099_511_627_776 / 8)
        add("TiB", 1_099_511_627_776)
        add("Pib", 1_125_899_906_842_624 / 8)
        add("PiB", 1_125_899_906_842_624)

        // Every size also has a transfer rate, such as MB/s or Mb/s.
        for (symbol, size) in units {
            units["\(symbol)/s"] = UnitDefinition(symbol: "\(symbol)/s", dimension: .dataRate, scale: size.scale)
        }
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
        add("PB", 1e15, ["petabyte", "petabytes"])
        add("KiB", 1_024, ["kibibyte", "kibibytes"])
        add("MiB", 1_048_576, ["mebibyte", "mebibytes"])
        add("GiB", 1_073_741_824, ["gibibyte", "gibibytes"])
        add("TiB", 1_099_511_627_776, ["tebibyte", "tebibytes"])
        add("PiB", 1_125_899_906_842_624, ["pebibyte", "pebibytes"])
        add("b", 1 / 8, ["bit", "bits"])
        add("kb", 1_000 / 8, ["kilobit", "kilobits"])
        add("Mb", 1_000_000 / 8, ["megabit", "megabits"])
        add("Gb", 1_000_000_000 / 8, ["gigabit", "gigabits"])
        add("Tb", 1_000_000_000_000 / 8, ["terabit", "terabits"])
        add("Pb", 1e15 / 8, ["petabit", "petabits"])
        add("Kib", 1_024 / 8, ["kibibit", "kibibits"])
        add("Mib", 1_048_576 / 8, ["mebibit", "mebibits"])
        add("Gib", 1_073_741_824 / 8, ["gibibit", "gibibits"])
        add("Tib", 1_099_511_627_776 / 8, ["tebibit", "tebibits"])
        add("Pib", 1_125_899_906_842_624 / 8, ["pebibit", "pebibits"])

        // The “bps” abbreviations always count bits, so their case does not matter.
        for (symbol, scale) in [("b", 1.0), ("kb", 1e3), ("Mb", 1e6), ("Gb", 1e9), ("Tb", 1e12)] {
            names["\(symbol)ps".lowercased()] = UnitDefinition(symbol: "\(symbol)ps", dimension: .dataRate, scale: scale / 8)
        }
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
    case energy
    case power
    case force
    case torque
    case frequency
    case angle
    case fuelEconomy
    case dataRate
}

private struct UnitDefinition {
    let symbol: String
    let dimension: UnitDimension
    let scale: Double
    var offset: Double = 0
    /// The base value is `scale / amount` instead of `amount * scale`.
    var isReciprocal = false
}
