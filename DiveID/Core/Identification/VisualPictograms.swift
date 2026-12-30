import Foundation

/// The builder's own small drawings, made for this screen from a few lines each. They stand for
/// a kind of animal, a shape or a place, never for a species, and are not species artwork.
///
/// Drawn on a 48 × 36 grid with `M x y`, `L x y`, `C x1 y1 x2 y2 x y`, `Z`, and `O x y r` for a
/// circle or `E x y rx ry` for an ellipse.
struct VisualPictogram: Sendable, Equatable {
    static let width = 48.0, height = 36.0
    /// Drawn faintly: what the choice is a part of.
    var base = ""
    /// The choice itself: thin lines, thick lines and solid parts.
    var line = ""
    var bold = ""
    var fill = ""

    enum Element: Equatable, Sendable {
        case move(Double, Double), line(Double, Double), curve(Double, Double, Double, Double, Double, Double), close
        case ellipse(x: Double, y: Double, rx: Double, ry: Double)
    }

    /// Nil when the drawing has a mistake in it, which a test looks for.
    static func elements(_ text: String) -> [Element]? {
        var result: [Element] = [], words = text.split(separator: " ")[...]
        func numbers(_ count: Int) -> [Double]? {
            let values = words.prefix(count).compactMap { Double($0) }
            guard values.count == count else { return nil }
            words = words.dropFirst(count)
            return values
        }
        while let command = words.popFirst() {
            switch command {
            case "M": guard let n = numbers(2) else { return nil }; result.append(.move(n[0], n[1]))
            case "L": guard let n = numbers(2) else { return nil }; result.append(.line(n[0], n[1]))
            case "C": guard let n = numbers(6) else { return nil }; result.append(.curve(n[0], n[1], n[2], n[3], n[4], n[5]))
            case "O": guard let n = numbers(3) else { return nil }; result.append(.ellipse(x: n[0], y: n[1], rx: n[2], ry: n[2]))
            case "E": guard let n = numbers(4) else { return nil }; result.append(.ellipse(x: n[0], y: n[1], rx: n[2], ry: n[3]))
            case "Z": result.append(.close)
            default: return nil
            }
        }
        return result
    }

    static func of(_ section: VisualDescription.Section, _ key: String) -> VisualPictogram? { all[section]?[key] }
    static let all: [VisualDescription.Section: [String: VisualPictogram]] = [
        .animal: animals, .shape: shapes, .markings: markings, .features: features, .size: sizes, .habitat: habitats, .behavior: behaviors, .depth: depths,
    ]

    // MARK: Parts used again

    private static let fish = "M 5 18 C 11 8 26 7 36 17 L 44 10 L 42 18 L 44 26 L 36 19 C 26 29 11 28 5 18 Z"
    private static let fishEye = "O 12.5 16 1.4"
    private static let shark = "M 3 19 C 12 12 26 12 37 17 L 45 6 L 42 18.5 L 45 25 L 37 20.5 C 27 25 12 25 3 19 Z"
    private static let sharkFins = "M 20 13.5 L 26 5 L 28 14 M 17 23 L 22 31 L 25 23"
    private static let ray = "M 24 4 C 32 7 42 13 45 18 C 38 20 32 23 26 26 L 22 26 C 16 23 10 20 3 18 C 6 13 16 7 24 4 Z"
    private static let crab = "E 24 21 10 6.5 M 16 17 C 12 15 11 12 12 9 C 7 7 5 12 9 15 M 12 9 C 16 6 18 11 15 13 M 32 17 C 36 15 37 12 36 9 C 41 7 43 12 39 15 M 36 9 C 32 6 30 11 33 13 M 15 23 L 7 22 L 4 26 M 16 26 L 10 28 L 8 32 M 33 23 L 41 22 L 44 26 M 32 26 L 38 28 L 40 32"
    private static let snail = "M 8 28 C 6 14 17 5 28 8 C 39 11 39 27 28 27 C 19 27 17 17 24 16 C 29 15.5 30 21 26 22 M 4 28 L 43 28"
    /// A sea slug, facing left, and the front of a mantis shrimp.
    private static let slug = "M 4 27 C 3 20 9 17 16 17 C 26 15 38 19 45 28 C 34 31 14 31 4 27 Z", slugHorns = "M 9 18 L 6 9 M 13 17 L 13 8"
    private static let mantis = "M 45 13 L 22 13 C 15 13 12 17 13 22 L 45 22 M 29 13 L 29 22 M 35 13 L 35 22 M 41 13 L 41 22"
    private static let face = "M 44 6 L 30 5 C 16 5 6 11 5 18 C 6 26 16 31 30 31 L 44 30"
    private static let faceEye = "O 17 14 2"
    private static let tailStem = "M 4 13 L 24 15 M 4 23 L 24 21"
    private static let bottom = "M 3 31 L 45 31"
    private static let waves = "M 4 7 C 8 3 11 3 14 7 C 18 11 21 11 24 7 C 28 3 31 3 34 7 C 38 11 41 11 44 7"

    /// A small fish anywhere, facing left.
    private static func small(_ x: Double, _ y: Double, _ s: Double = 1) -> String {
        func p(_ dx: Double, _ dy: Double) -> String { "\((x + dx * s) .rounded2) \((y + dy * s).rounded2)" }
        return "M \(p(-7, 0)) C \(p(-4, -5)) \(p(2, -5)) \(p(5, -0.8)) L \(p(9, -4)) L \(p(9, 4)) L \(p(5, 0.8)) C \(p(2, 5)) \(p(-4, 5)) \(p(-7, 0)) Z"
    }

    // MARK: Animals

    private static let animals: [String: VisualPictogram] = [
        "fish": .init(line: fish + " M 17 10.5 C 21 4 28 5 30 11.5 M 18 14 C 20 16.5 20 19.5 18 22", fill: fishEye),
        "eel": .init(bold: "M 6 13 C 12 9 14 15 17 21 C 20 28 27 28 29 20 C 31 12 37 11 43 17"),
        "shark": .init(line: shark + " " + sharkFins + " M 14.5 17 L 14.5 21 M 17 16.5 L 17 21", fill: "O 9.5 17.5 1.2"),
        "ray": .init(line: ray + " M 24 26 L 24 35", fill: "O 20.5 10.5 1.2 O 27.5 10.5 1.2"),
        "seahorse": .init(line: "M 11 11 L 19 9 C 20 3 28 3 29 9 C 30 13 28 14 30 19 C 32 26 27 28 25 30 C 22 34 17 32 18 28.5 C 19 26 22 27 21 29 M 11 11 L 12 13.5 L 19 13 C 22 14 19 17 20 21 C 20.5 24 23 25 25 25", fill: "O 23.5 8.5 1.4"),
        "turtle": .init(line: "E 22 18 12 9 M 33.5 15 C 39 12 44 14 43.5 18 C 43 22 38 23 33.5 21 M 28 10 C 31 4 36 2 39 3 C 39 7 36 10 31.5 12 M 28 26 C 31 32 36 34 39 33 C 39 29 36 26 31.5 24 M 12 13 C 9 9 6 8 4.5 9 C 5 12 7 14 10.5 15.5 M 12 23 C 9 27 6 28 4.5 27 C 5 24 7 22 10.5 20.5 M 18 14 L 26 14 L 29 18 L 26 22 L 18 22 L 15 18 Z", fill: "O 39.5 16.5 1"),
        "crustacean": .init(line: crab, fill: "O 21 18.5 1.1 O 27 18.5 1.1"),
        "octopus": .init(line: "M 16 17 C 11 3 37 3 32 17 M 16 17 C 15 23 8 23 6 29 M 20 19 C 19 26 14 27 13 33 M 24 19 C 24 26 22 28 23 34 M 28 19 C 29 26 34 27 35 33 M 32 17 C 33 23 40 23 42 29", fill: "O 21 14 1.5 O 27 14 1.5"),
        "squid": .init(line: "M 4 18 C 9 13 20 12 31 13 L 31 23 C 20 24 9 23 4 18 Z M 4 18 L 13 6 L 19 12.5 M 4 18 L 13 30 L 19 23.5 M 31 14 L 44 9 M 31 16.5 L 45 15 M 31 19.5 L 45 21 M 31 22 L 44 27", fill: "O 27 18 1.6"),
        "cuttlefish": .init(line: "E 18 18 12 6.5 M 30 14 C 36 11 41 12 44 15 M 30.5 17 L 45 19 M 30 21 C 36 25 40 25 43 23 M 9 9 C 13 6 22 6 27 9 M 9 27 C 13 30 22 30 27 27 M 5 13 C 2 16 2 20 5 23", fill: "O 25.5 17 1.6"),
        "mollusk": .init(line: snail),
        "jellyfish": .init(line: "M 12 16 C 12 2 36 2 36 16 C 33 19 31 14 28 17 C 25 19 23 19 20 17 C 17 14 15 19 12 16 Z M 16 19 C 14 23 18 27 16 32 M 21 20 C 20 24 23 28 21 34 M 27 20 C 26 24 29 28 27 34 M 32 19 C 31 23 35 27 33 32"),
        "urchin": .init(line: "O 24 18 7 M 24 11 L 24 3 M 24 25 L 24 33 M 17 18 L 7 18 M 31 18 L 41 18 M 19 13 L 12 6 M 29 13 L 36 6 M 19 23 L 12 30 M 29 23 L 36 30 M 21.3 11.5 L 18.5 4.5 M 26.7 11.5 L 29.5 4.5 M 21.3 24.5 L 18.5 31.5 M 26.7 24.5 L 29.5 31.5 M 17.5 15.3 L 8.5 11.5 M 30.5 15.3 L 39.5 11.5 M 17.5 20.7 L 8.5 24.5 M 30.5 20.7 L 39.5 24.5"),
        "cucumber": .init(line: "M 7 25 C 2 18 7 12 15 14 C 24 16 30 8 38 11 C 46 14 44 24 36 24 C 27 24 21 31 13 29 C 10 28.5 8.5 27 7 25 Z", fill: "O 13 19 1.2 O 19 22 1.2 O 25 17 1.2 O 31 20 1.2 O 36 15 1.2 O 14 25 1.2"),
        "worm": .init(line: "O 5.5 25 2.6 O 10 21.5 2.6 O 15 18.5 2.6 O 20.5 18 2.6 O 25.5 20.5 2.6 O 30.5 23 2.6 O 35.5 22 2.6 O 39.5 18 2.6 O 41.5 12.5 2.6"),
        "hermit": .init(line: "M 6 28 C 3 14 14 5 25 9 C 32 12 33 21 28 27 Z M 12 26 C 12 18 18 14 24 17 M 29 22 L 37 20 L 41 27 M 29 25 L 35 26 L 37 32 M 28 27 L 30 32 M 31 18 L 35 12 M 33 19 L 38 14", fill: "O 35.3 11.2 1.3 O 38.5 13.2 1.3"),
        "mantis": .init(line: "M 14 14 C 20 10 32 10 38 14 L 45 9 L 46 18 L 44 26 L 38 21 C 32 23 22 23 15 21 C 11 20 11 16 14 14 Z M 23 11.3 L 23 22.3 M 28 11 L 28 22.5 M 33 11.8 L 33 22 M 14 14 L 11 7 M 18 12.3 L 17 5 M 15 21 L 6 23 L 12 30 M 22 22.3 L 20 30 M 27 22.5 L 26 31 M 32 22 L 32 30", fill: "O 10.6 5.6 2 O 17 3.8 2"),
        "slug": .init(line: slug + " " + slugHorns + " M 32 18 L 29 9 M 33 18 L 34 7 M 34 19 L 39 10", fill: "O 18 22 1.3 O 25 21 1.3 O 32 24 1.3 O 24 26 1.3"),
        "star": .init(line: "M 24 3 L 27.8 13.7 L 39.2 14.1 L 30.2 21 L 33.4 31.9 L 24 25.5 L 14.6 31.9 L 17.8 21 L 8.8 14.1 L 20.2 13.7 Z"),
        "anemone": .init(line: "M 14 31 C 16 26 16 23 14 19 L 34 19 C 32 23 32 26 34 31 Z M 15 19 C 14 15.3333 6 11.6667 6 8 M 19 19 C 18 14 14 9 14 4 M 23 19 C 22 13.6667 22 8.33333 22 3 M 27 19 C 26 14 31 9 31 4 M 33 19 C 32 15.3333 42 11.6667 42 8"),
        "other": .init(base: "O 24 18 14", line: "M 19 14 C 19 7.5 29 7.5 29 14 C 29 18 24 17.5 24 22", fill: "O 24 26.5 1.7"),
    ]

    // MARK: Shapes

    private static let shapes: [String: VisualPictogram] = [
        "tall": .init(line: "M 7 18 C 11 4 28 1 35 16 L 42 10 L 41 18 L 42 26 L 35 20 C 28 35 11 32 7 18 Z", fill: "O 14 15 1.4"),
        "torpedo": .init(line: "M 3 18 C 11 10 27 11 38 17 L 45 7 L 42 18 L 45 29 L 38 19 C 27 25 11 26 3 18 Z", fill: "O 10.5 16 1.4"),
        "long": .init(line: "M 2 18 C 7 14 30 14.5 40 17 L 46 13 L 45 18 L 46 23 L 40 19 C 30 21.5 7 22 2 18 Z", fill: "O 8 17 1.1"),
        "snake": .init(bold: "M 4 22 C 8 10 14 10 17 18 C 20 26 26 26 29 18 C 32 10 38 11 44 19"),
        "round": .init(line: "O 21 18 13 M 33.5 15 L 42 11 L 42 25 L 33.5 21 M 8 17 L 5 15.5 L 5 20.5 L 8 19", fill: "O 14 14 1.6"),
        "box": .init(line: "M 7 14 L 13 8 L 31 8 L 35 14 L 35 23 L 31 28 L 12 28 L 7 22 Z M 35 16 L 43 11 L 43 26 L 35 21 M 20 8 L 20 28 M 27 8 L 27 28 M 13.5 18 L 35 18", fill: "O 12 14 1.5"),
        "lumpy": .init(line: "M 4 24 C 3 18 8 18 10 13 C 13 7 17 13 21 9 C 25 5 28 12 32 11 C 37 11 36 17 40 17 L 45 14 L 44 26 L 40 23 C 35 31 9 32 4 24 Z M 16 20 C 18 17 21 18 21 21 M 27 19 C 29 16 32 17 32 20", fill: "O 12.5 17 1.4"),
        "leaf": .init(line: "M 5 18 C 13 5 29 3 42 8 C 38 14 42 22 40 29 C 27 33 12 29 5 18 Z M 5 18 L 38 18 M 17 18 L 22 10 M 17 18 L 22 26 M 26 18 L 31 10 M 26 18 L 31 26"),
        "flat": .init(line: "E 21 18 13 7 M 5 16 C 8 4 34 4 37 15 L 44 11 L 43 18 L 44 25 L 37 21 C 34 32 8 32 5 20", fill: "O 12 15.5 1.4 O 16 14 1.4"),
        "guitar": .init(line: "M 24 2 C 31 6 36 12 33 16 L 28 17 L 29 21 L 33 24 L 27.5 24 L 26 34 L 22 34 L 20.5 24 L 15 24 L 19 21 L 20 17 L 15 16 C 12 12 17 6 24 2 Z", fill: "O 21.5 9.5 1.1 O 26.5 9.5 1.1"),
        "crab": .init(line: crab, fill: "O 21 18.5 1.1 O 27 18.5 1.1"),
        "lobster": .init(line: "M 11 18 C 13 11 21 11 25 12.5 L 25 23.5 C 21 25 13 25 11 18 Z M 25 13.5 L 38 15 L 38 21 L 25 22.5 M 29.5 14 L 29.5 22 M 34 14.5 L 34 21.5 M 38 15 L 45 11 L 45 25 L 38 21 M 12.5 15 C 7 11 7 5 14 2 M 12.5 21 C 7 25 7 31 14 34 M 17 12 L 20 6 M 21 12 L 25 7 M 17 24 L 20 30 M 21 24 L 25 29", fill: "O 14.5 16 1 O 14.5 20 1"),
        "shrimp": .init(line: "M 8 13 C 15 6 28 6 35 13 C 41 20 38 28 32 31 L 28 27 C 32 24 31 20 28 18 C 22 14 15 18 8 13 Z M 8 13 C 4 9 6 3 14 2 M 8 13 C 2 13 0 8 4 4 M 16 15.5 L 14 22 M 20 15.5 L 18.5 23 M 24 16 L 23 24 M 32 31 L 34 35 M 32 31 L 27 34 M 27 8 L 25 15.5 M 33 11.5 L 29 17.5", fill: "O 12.5 11.5 1.1"),
        "snail": .init(line: snail),
        "clam": .init(line: "M 5 20 C 8 5 40 5 43 20 Z M 5 20 C 10 33 38 33 43 20 M 24 20 L 24 9 M 24 20 L 16 10.5 M 24 20 L 32 10.5 M 24 20 L 10 14 M 24 20 L 38 14"),
        "roundDisc": .init(line: "E 24 14 15 11.5 M 22.5 25.5 L 24 35 L 25.5 25.5", fill: "O 20 9.5 1.2 O 28 9.5 1.2"),
        "diamondDisc": .init(line: "M 24 2 L 42 15 L 27 27 L 21 27 L 6 15 Z M 23 27 L 24 35 L 25 27", fill: "O 21 11 1.2 O 27 11 1.2"),
        "wideDisc": .init(line: "M 24 9 C 32 10 40 13 47 19 C 39 20 32 22 26 25 L 22 25 C 16 22 9 20 1 19 C 8 13 16 10 24 9 Z M 24 25 L 24 30", fill: "O 21 13.5 1.1 O 27 13.5 1.1"),
        "ear": .init(line: "M 7 20 C 7 7 34 3 42 14 C 46 24 32 32 20 31 C 12 30 7 26 7 20 Z M 13 22 C 13 27 20 26 19 22 C 18 19 14 19 13 22", fill: "O 40 18 1.3 O 37 22.5 1.4 O 33 26 1.4 O 28.5 28 1.3"),
        "broad": .init(line: "E 24 19 18 12 M 13 10 L 10 3 M 18 7.5 L 17 1"),
        "narrow": .init(line: "M 3 21 C 6 15 34 15 46 21 C 34 26 6 27 3 21 Z M 8 17.5 L 5 9 M 12 16.8 L 11 8"),
    ]

    // MARK: Markings

    private static let markings: [String: VisualPictogram] = [
        "bars": .init(base: fish, bold: "M 18 12 L 18 24 M 24 12 L 24 24 M 30 14.5 L 30 21.5"),
        "lines": .init(base: fish, bold: "M 14 14 L 27 14 M 10 18.5 L 33 18.5 M 14 23 L 26 23"),
        "diagonal": .init(base: fish, bold: "M 13 21 L 18 12.5 M 18.5 24 L 25 12 M 25.5 23.5 L 30 15"),
        "stripes": .init(base: fish, line: "M 14 12 L 14 24 M 17.5 11 L 17.5 25 M 23 14.5 L 31 14.5 M 23 18 L 34 18 M 23 21.5 L 31 21.5"),
        "spots": .init(base: fish, fill: "O 16 14 2.1 O 23 12.5 2.1 O 19 20 2.1 O 26 19 2.1 O 14 21.5 1.8 O 31 16.5 1.8 O 24.5 24 1.6"),
        "speckles": .init(base: fish, fill: "O 13 13.5 0.9 O 17 11.8 0.9 O 21 11 0.9 O 25 11.5 0.9 O 29 14 0.9 O 11 18 0.9 O 15 16.5 0.9 O 19 15 0.9 O 23 15 0.9 O 27 17 0.9 O 32 17.5 0.9 O 14 21 0.9 O 18 19.5 0.9 O 22 19 0.9 O 26 21 0.9 O 30 20.5 0.9 O 18 23.5 0.9 O 22 23.5 0.9"),
        "eyespot": .init(base: fish + " " + "O 12.5 16 1", line: "O 27.5 17.5 4.5", fill: "O 27.5 17.5 2.2"),
        "blotches": .init(base: fish, fill: "M 13 14 C 16 10 20 12 19 16 C 18 19 12 18 13 14 Z M 22 12 C 26 10 30 13 27 16 C 24 18 20 15 22 12 Z M 18 21 C 22 18 27 21 24 24 C 21 26.5 15 24.5 18 21 Z M 29 18 C 32 16 34 19 31 21 C 29 22 27.5 20 29 18 Z"),
        "saddles": .init(base: fish, fill: "M 12 12 C 14 10.7 16 10 18 9.9 C 18.5 14 16 17.5 14 17 C 12 16 11.5 14 12 12 Z M 21 9.8 C 23.5 10 26 10.6 28 11.8 C 28 15.5 26 18.5 24 18 C 21.5 17 20.8 13 21 9.8 Z M 30.5 13 C 32.5 14.2 34 15.5 35 16.6 C 34 18.5 32.5 19 31.5 18 C 30.5 16.8 30.3 15 30.5 13 Z"),
        "net": .init(base: fish, line: "M 11 13.5 L 22 25.5 M 15.5 11 L 28 24.5 M 21.5 10.5 L 32 21.5 M 11 22.5 L 21.5 10.5 M 15.5 25 L 27.5 11.5 M 22 26 L 32 14.5"),
        "rings": .init(base: "M 2 18 C 6 11 34 11 45 18 C 34 25 6 25 2 18 Z", bold: "M 13 13.5 C 16 16 16 20 13 22.5 M 22 12.5 C 25.5 16 25.5 20 22 23.5 M 31 13.5 C 34 16 34 20 31 22.5"),
        "eyeStripe": .init(base: face, bold: "M 20 5.5 C 17 12 17 22 20 30", fill: "O 17.5 14 3"),
        "mask": .init(base: face, fill: "M 8.5 12.5 C 14 8.5 21 8.5 27 10.5 C 29 15 27 20 22 20 C 16 20 9 19 5.5 17.5 C 6 15.5 7 13.8 8.5 12.5 Z"),
        "finEdge": .init(base: fish + " M 15 11 C 20 5 29 6 31 12.5 M 17 25.5 C 20 31 27 31 29 24", bold: "M 14.5 7.5 C 20 1.5 30 2.5 33.5 9 M 16.5 29 C 20 34.5 28 34.5 31.5 28"),
        "tailMarks": .init(base: "M 4 13 L 22 15 L 44 5 L 40 18 L 44 31 L 22 21 L 4 23", bold: "M 29 14.5 L 29 21.5 M 34 13 L 34 23 M 39 11.5 L 39 13 M 39 23 L 39 24.5"),
    ]

    // MARK: Features

    private static let features: [String: VisualPictogram] = [
        "longSnout": .init(base: "M 20 12 C 26 5 38 6 45 12 M 20 24 C 26 31 38 30 45 24", line: "M 20 12 L 3 17 L 3 19.5 L 20 24", fill: "O 27 14 2"),
        "tubeMouth": .init(base: "M 20 12 C 26 5 38 6 45 12 M 20 24 C 26 31 38 30 45 24", line: "M 20 13.5 L 6 15.5 L 4 13 M 20 22.5 L 6 20.5 L 4 23 M 4 13 C 2.5 16 2.5 20 4 23", fill: "O 27 14 2"),
        "beak": .init(base: "M 44 6 L 30 5 C 20 5 13 9 11 13 M 11 23 C 14 28 22 31 30 31 L 44 30", line: "M 13 10.5 C 7 12 4 15 4.5 20 C 8 19 11 19 14 20 M 14 20 C 11 21 9 22 8 24 C 10 26 13 26 15 25 L 14 20", fill: "O 20 13 2"),
        "bigMouth": .init(base: "M 44 6 L 30 5 C 20 5 12 8 7 12 M 12 28 C 18 31 24 31 30 31 L 44 30", line: "M 7 12 C 4 14 4 17 6 18 L 24 20 L 9 27 C 10 28 11 28.3 12 28", fill: "O 19 11.5 2"),
        "thickLips": .init(base: "M 44 6 L 30 5 C 20 5 13 9 11 13 M 12 25 C 16 29 23 31 30 31 L 44 30", bold: "M 12 13.5 C 7 13 4 15.5 6.5 18 C 10 19 13 18.8 16 18.5 M 6.5 19.5 C 4.5 23 8 25.5 13 24", fill: "O 21 12 2"),
        "bigTeeth": .init(base: face, line: "M 5.5 17 L 26 19 M 7 17.2 L 8.5 21 L 10.5 17.6 M 12 17.7 L 13.5 21.5 L 15.5 18 M 17 18.2 L 18.5 22 L 20.5 18.5", fill: "O 19 12 2"),
        "barbels": .init(base: "M 44 6 L 30 5 C 16 5 6 11 5 18 C 6 25 16 27 30 27 L 44 26", bold: "M 9 24 C 7 28 9 31 6 34 M 14 25.5 C 13 29 16 31 14 34.5", fill: "O 17 13 2"),
        "humpHead": .init(base: "M 44 8 L 32 9 M 5 20 C 6 27 16 31 30 31 L 44 30", line: "M 32 9 C 30 1 15 0 12 8 C 11.5 11 12 12 10 14 C 7 16 5.5 17.5 5 20", fill: "O 17 17 2"),
        "horns": .init(base: "M 9 14 C 12 11 17 10 24 10 L 44 10 M 9 14 C 6 18 7 24 12 27 L 44 28", line: "M 12 11.5 C 12 7 8 4 3 4 C 4 8 6 11 9 14 M 20 10 C 21 6 18 2 13 1 C 13.5 5 14.5 8 16.5 10.5", fill: "O 17 16 2"),
        "headTufts": .init(base: face, line: "M 18 6.5 L 15 1 M 18 6.5 L 20 0.5 M 18 6.5 L 12 3.5 M 27 5 L 26 0 M 27 5 L 31 0.5 M 27 5 L 22.5 1", fill: "O 18 14 2"),
        "hammerHead": .init(base: "M 20 10 L 22 34 M 28 10 L 26 34", line: "M 4 4 C 16 2 32 2 44 4 L 44 10 C 36 12 30 10 28 11 L 20 11 C 18 10 12 12 4 10 Z", fill: "O 5.5 7 1.3 O 42.5 7 1.3"),
        "saw": .init(base: "M 24 13 C 28 9 38 8 45 12 M 24 23 C 28 27 38 28 45 24", line: "M 24 14.5 L 3 16 L 3 20 L 24 21.5 M 7 15.7 L 6 12 M 12 15.3 L 11 11.6 M 17 15 L 16 11.2 M 7 20.3 L 6 24 M 12 20.7 L 11 24.4 M 17 21 L 16 24.8", fill: "O 29 15 1.5"),
        "bigEyes": .init(base: face, line: "O 19 15 7", fill: "O 19 15 3.6"),
        "eyesOneSide": .init(base: "E 23 19 17 12 M 40 17 L 46 13 L 46 25 L 40 21", line: "O 13 12.5 3.2 O 21 10.5 3.2", fill: "O 13 12.5 1.4 O 21 10.5 1.4"),
        "streamer": .init(base: "M 5 22 C 11 13 24 12 33 21 L 40 15 L 39 22 L 40 29 L 33 23 C 24 32 11 31 5 22 Z", bold: "M 17 14 C 18 4 30 0 45 5"),
        "tallDorsal": .init(base: "M 5 24 C 11 16 25 15 35 23 L 43 17 L 42 24 L 43 31 L 35 25 C 25 33 11 32 5 24 Z", line: "M 14 17.5 L 17 2 L 31 13 L 30 19.5 M 18.5 16 L 20 6 M 24 16.5 L 25 10"),
        "fanFins": .init(base: fish, line: "M 17 18 C 18 8 30 6 33 10 C 36 16 34 28 28 31 C 22 32 17 26 17 18 Z M 17 18 L 30 9 M 17 18 L 34 16 M 17 18 L 33 24 M 17 18 L 27 31"),
        "wings": .init(base: "M 22 8 L 26 8 L 26 30 L 24 35 L 22 30 Z", line: "M 26 9 C 34 10 42 15 46 22 C 39 20 33 21 26 25 M 22 9 C 14 10 6 15 2 22 C 9 20 15 21 22 25"),
        "longSpines": .init(base: "E 24 24 12 7", line: "M 15 19 L 6 6 M 18.5 17.5 L 13.5 3 M 22 17 L 21 2 M 26 17 L 28 2 M 29.5 17.5 L 35 3 M 33 19 L 42 6"),
        "tailSpine": .init(base: "M 4 8 L 22 15 L 44 5 L 40 18 L 44 31 L 22 21 L 4 28", bold: "M 27 18 L 17 13.5", fill: "O 27 18 1.8"),
        "tail-forked": .init(base: tailStem, line: "M 24 15 L 44 3 L 33 18 L 44 33 L 24 21"),
        "tail-rounded": .init(base: tailStem, line: "M 24 15 L 33 6 C 46 9 46 27 33 30 L 24 21"),
        "tail-pointed": .init(base: tailStem, line: "M 24 15 C 32 9 38 12 46 18 C 38 24 32 27 24 21"),
        "whipTail": .init(base: "M 16 3 C 23 5 30 9 31 13 C 27 15 22 18 18 20 L 14 20 C 10 18 5 15 1 13 C 2 9 9 5 16 3 Z", bold: "M 16 20 C 17 30 30 26 45 34"),
        "longTail": .init(base: "M 3 22 C 7 16 15 16 21 20.5 L 21 23 C 15 27 7 27 3 22 Z", bold: "M 21 21.5 C 30 20 37 14 45 4"),
        "ridges": .init(base: "M 4 25 C 8 14 34 12 44 22 C 36 31 12 32 4 25 Z", line: "M 9 20 L 12 14 L 15 17 L 18 11.5 L 21 15.5 L 24 10.5 L 27 15.5 L 30 11.5 L 33 16.5 L 36 13.5 L 38 18"),
        "inflates": .init(base: "M 38 16 L 45 12 L 45 24 L 38 20", line: "O 24 18 13.5 M 24 4.5 L 24 1 M 33.5 8.5 L 36 6 M 14.5 8.5 L 12 6 M 33.5 27.5 L 36 30 M 14.5 27.5 L 12 30 M 24 31.5 L 24 35 M 10.5 18 L 6.5 18", fill: "O 17 14 1.8"),
        "claws": .init(base: "M 4 32 C 10 32 14 29 17 25", line: "M 17 25 C 12 14 20 5 30 3 C 28 8 28 11 30 14 C 33 10 38 9 43 11 C 42 22 32 30 21 28 Z"),
        "antennae": .init(base: "M 22 22 C 26 15 38 15 45 18 L 45 31 C 38 33 26 32 22 26 Z", bold: "M 23 21 C 18 12 10 7 3 7 M 25 19 C 24 10 17 4 9 2", fill: "O 28 21.5 1.5"),
        "legs": .init(base: "E 24 13 15 7", line: "M 14 18 L 9 25 L 11 33 M 20 20 L 17 26 L 19 34 M 28 20 L 31 26 L 29 34 M 34 18 L 39 25 L 37 33"),
        "arms": .init(base: "M 17 11 C 16 1 32 1 31 11", bold: "M 17 12 C 16 21 8 19 6 28 M 22 13 C 22 22 16 25 18 33 M 27 13 C 27 22 33 25 30 33 M 31 12 C 32 21 40 19 42 28"),
        "shell": .init(line: "M 5 26 C 7 5 41 5 43 26 Z M 13 26 L 17 13 L 31 13 L 35 26 M 17 13 L 14 9.5 M 31 13 L 34 9.5 M 24 13 L 24 7"),
        "flippers": .init(base: "E 24 18 9 11", line: "M 31 11 C 36 4 42 4 46 9 C 42 13 37 15 33 15.5 M 17 11 C 12 4 6 4 2 9 C 6 13 11 15 15 15.5 M 30 26 C 34 28 36 31 35 34 C 31 34 28 31 27 28.5 M 18 26 C 14 28 12 31 13 34 C 17 34 20 31 21 28.5"),
        "frill": .init(base: "E 23 18 12 5.5 M 35 16 L 45 14 M 35 20 L 45 22", line: "M 36 11 C 33 6 31 11 28 8 C 25 4 23 9 20 6.5 C 17 4 15 10 12 9 C 8 9 9 14 6 15 C 4 17 4 19 6 21 C 9 22 8 27 12 27 C 15 26 17 32 20 29.5 C 23 27 25 32 28 28 C 31 25 33 30 36 25"),
        "shortTail": .init(base: "E 24 14 15 11.5 O 20 9.5 1 O 28 9.5 1", bold: "M 24 25.5 L 24 31"),
        "tailFlap": .init(base: "M 2 6 C 10 7 15 11 17 16 C 15 21 10 25 2 26", line: "M 17 16 L 46 16 M 23 16 C 26 25 34 27 41 16"),
        "projectingHead": .init(base: "M 18 14 C 10 16 5 20 2 25 C 12 24 18 27 22 32 L 26 32 C 30 27 36 24 46 25 C 43 20 38 16 30 14", line: "M 18 14 C 17 5 20 2 24 2 C 28 2 31 5 30 14", fill: "O 18.5 9 1.2 O 29.5 9 1.2"),
        "thorny": .init(base: "M 24 2 L 42 15 L 27 27 L 21 27 L 6 15 Z M 24 27 L 24 35", fill: "M 22 12 L 24 7 L 26 12 Z M 22 18 L 24 13 L 26 18 Z M 22 24 L 24 19 L 26 24 Z M 22.5 30 L 24 25 L 25.5 30 Z"),
        "equalDorsals": .init(base: "M 2 22 C 11 13 26 13 37 20 L 45 9 L 42 21.5 L 45 28 L 37 23.5 C 26 28 11 28 2 22 Z", fill: "M 14 15.7 L 19 6 L 21 14.8 Z M 26 16 L 31 6.5 L 33 18 Z"),
        "smallSecondDorsal": .init(base: "M 2 22 C 11 13 26 13 37 20 L 45 9 L 42 21.5 L 45 28 L 37 23.5 C 26 28 11 28 2 22 Z M 14 15.7 L 19 5 L 22 14.8", fill: "M 29.5 16.8 L 33 12.5 L 33.5 18 Z"),
        "transparent": .init(base: "M 2 10 L 46 10 M 2 18 L 46 18 M 2 26 L 46 26", line: fish, fill: fishEye),
        "decorated": .init(base: crab, line: "M 18 15.5 C 15 10 20 8 17 3 M 24 14.5 C 21 9 27 7 24 1 M 30 15.5 C 28 10 33 8 30 3 M 21 15 C 20 12 22 11 20 8 M 27 15 C 26 12 29 11 27 8"),
        "longLegs": .init(base: "E 24 15 10 6.5", line: "M 15 12 L 7 4 L 2 14 M 14 15 L 5 11 L 2 24 M 15 18 L 8 18 L 5 33 M 17 20 L 13 25 L 14 34 M 33 12 L 41 4 L 46 14 M 34 15 L 43 11 L 46 24 M 33 18 L 40 18 L 43 33 M 31 20 L 35 25 L 34 34"),
        "paddleLegs": .init(base: "E 24 15 10 6.5 M 15 12 L 7 8 L 3 13 M 33 12 L 41 8 L 45 13", line: "M 16 19 L 10 23 M 32 19 L 38 23", fill: "E 7 27 4 5.5 E 41 27 4 5.5"),
        "longClaws": .init(base: "E 24 24 10 6.5 M 15 27 L 7 31 M 33 27 L 41 31", line: "M 17 19 L 8 16 L 5 3 M 8 16 L 10 4 M 31 19 L 40 16 L 43 3 M 40 16 L 38 4"),
        "stalkedEyes": .init(base: "M 8 22 L 40 22 L 36 33 L 12 33 Z", line: "M 18 22 L 16 10 M 30 22 L 32 10", fill: "E 16 7 2.6 4 E 32 7 2.6 4"),
        "slugHorns": .init(base: slug, bold: slugHorns),
        "gillPlume": .init(base: slug, line: "M 33 19 L 33 7 M 33 19 C 31 15 27 14 25 9 M 33 19 C 35 15 39 14 41 10 M 33 14 L 30 10 M 33 14 L 36 10 M 29 14.5 L 28.5 10 M 37 14.5 L 37.5 10"),
        "cerata": .init(base: slug, bold: "M 17 17 L 15 9 M 21 16.5 L 20 7 M 25 16.5 L 25 6 M 29 17 L 31 7 M 33 18.5 L 36 9 M 37 21 L 41 13"),
        "frillyEdge": .init(base: "E 24 18 13 7", line: "M 8 18 C 5 14 9 12 11 13 C 11 8 16 8 18 10 C 19 5 25 5 26 9 C 28 5 34 7 33 11 C 38 9 41 13 38 16 C 43 17 42 22 38 22 C 38 26 33 27 31 25 C 30 30 24 30 23 27 C 20 31 15 29 15 25 C 10 27 7 23 10 21 C 7 21 6 19 8 18 Z"),
        "clubs": .init(base: mantis, line: "M 15 21 L 10 28 L 17 27", fill: "O 20 26 3.6"),
        "spears": .init(base: mantis, line: "M 15 21 L 8 24 L 24 32 M 8 24 L 4 34 M 12 26 L 10 31 M 16 28 L 14 33 M 20 30 L 18 35"),
        "fiveArms": .init(line: "M 24 3 L 27.8 13.7 L 39.2 14.1 L 30.2 21 L 33.4 31.9 L 24 25.5 L 14.6 31.9 L 17.8 21 L 8.8 14.1 L 20.2 13.7 Z", fill: "O 24 6.5 1.2 O 35.5 15 1.2 O 31.2 29 1.2 O 16.8 29 1.2 O 12.5 15 1.2"),
        "manyArms": .init(line: "M 24 2 L 26.4 9.8 L 32.7 4.5 L 30.4 12.4 L 38.6 11.4 L 32.4 16.8 L 39.8 20.3 L 31.7 21.5 L 36.1 28.5 L 28.6 25.2 L 28.5 33.4 L 24 26.5 L 19.5 33.4 L 19.4 25.2 L 11.9 28.5 L 16.3 21.5 L 8.2 20.3 L 15.6 16.8 L 9.4 11.4 L 17.6 12.4 L 15.3 4.5 L 21.6 9.8 Z"),
        "longArms": .init(line: "M 24 2 L 25.9 16.4 L 40.2 13.7 L 27 20 L 34 32.8 L 24 22.2 L 14 32.8 L 21 20 L 7.8 13.7 L 22.1 16.4 Z"),
        "shortArms": .init(line: "M 24 4 L 29.6 11.3 L 38.3 14.4 L 33 21.9 L 32.8 31.1 L 24 28.5 L 15.2 31.1 L 15 21.9 L 9.7 14.4 L 18.4 11.3 Z"),
        "cushion": .init(line: "M 24 4.5 L 31.4 8.8 L 37.8 14.5 L 36 22.9 L 32.5 30.7 L 24 31.6 L 15.5 30.7 L 12 22.9 L 10.2 14.5 L 16.6 8.8 Z"),
        "smoothSkin": .init(base: "M 4 27 C 12 15 36 15 44 27", line: "M 15 18 C 20 15.5 26 15.5 30 17"),
        "longTentacles": .init(base: "M 14 31 C 16 26 16 23 14 19 L 34 19 C 32 23 32 26 34 31 Z", line: "M 15 19 C 14 15.3333 6 11.6667 6 8 M 19 19 C 18 14 14 9 14 4 M 23 19 C 22 13.6667 22 8.33333 22 3 M 27 19 C 26 14 31 9 31 4 M 33 19 C 32 15.3333 42 11.6667 42 8"),
        "shortTentacles": .init(base: "M 14 31 C 16 26 16 23 14 19 L 34 19 C 32 23 32 26 34 31 Z", line: "M 15 19 C 14 17.3333 11 15.6667 11 14 M 19 19 C 18 17 17 15 17 13 M 23 19 C 22 16.6667 23 14.3333 23 12 M 27 19 C 26 17 30 15 30 13 M 33 19 C 32 17.3333 37 15.6667 37 14"),
        "carpet": .init(line: "M 4 22 C 9 15 14 28 20 21 C 26 14 31 28 36 21 C 40 16 43 19 44 22 L 41 28 L 7 28 Z", fill: "O 10 23 1 O 15 25 1 O 21 24.5 1 O 27 23 1 O 32 25.5 1 O 38 23.5 1"),
        "feathery": .init(base: "M 19 33 L 19 23 L 29 23 L 29 33", line: "M 9 22 C 3 18 7 11 12 12 C 12 5 21 3 24 7 C 27 3 36 5 36 12 C 41 11 45 18 39 22 Z M 14 19 L 14 15 M 19 18 L 19 12 M 24 18 L 24 11 M 29 18 L 29 12 M 34 19 L 34 15"),
        "bubbleTips": .init(base: "M 14 31 C 16 26 16 23 14 19 L 34 19 C 32 23 32 26 34 31 Z", line: "M 17 19 L 13 11 M 24 19 L 24 9 M 31 19 L 35 11 O 12 8.5 3 O 24 6 3 O 36 8.5 3"),
        "hostsFish": .init(base: "M 14 31 C 16 26 16 23 14 19 L 34 19 C 32 23 32 26 34 31 Z M 15 19 C 14 15.3333 6 11.6667 6 8 M 19 19 C 18 14 14 9 14 4 M 23 19 C 22 13.6667 22 8.33333 22 3 M 27 19 C 26 14 31 9 31 4 M 33 19 C 32 15.3333 42 11.6667 42 8", line: "M 17 13 C 20 9.5 26 9.5 29 13 L 33 10.5 L 33 16 L 29 13.8 C 26 17 20 17 17 13 Z", fill: "O 20.5 12.8 0.9"),
        "hostsShrimp": .init(base: "M 14 31 C 16 26 16 23 14 19 L 34 19 C 32 23 32 26 34 31 Z M 15 19 C 14 15.3333 6 11.6667 6 8 M 19 19 C 18 14 14 9 14 4 M 23 19 C 22 13.6667 22 8.33333 22 3 M 27 19 C 26 14 31 9 31 4 M 33 19 C 32 15.3333 42 11.6667 42 8", line: "M 16 14 C 20 8 28 9 31 15 M 16 14 L 10 11 M 16 14 L 11 16 M 20 12 L 19 17 M 24 11.5 L 24 17 M 28 12.5 L 29 17"),
        "oneBigClaw": .init(line: "M 20 32 C 12 28 8 18 14 9 C 17 13 18 15 18 18 C 21 15 22 11 22 7 C 29 13 29 25 24 32 Z M 36 32 C 33 30 32 26 34 22 C 35.5 23.5 36 25 36 26 C 37.5 25 38 23 38 21.5 C 41 25 41 29 38.5 32 Z"),
        "hairy": .init(base: "M 7 12 L 22 14 L 34 22 L 42 32", line: "M 10 12 L 9 7 M 14 12.5 L 14 7 M 18 13 L 19 8 M 22 14 L 25 9 M 26 16.5 L 30 12 M 30 19 L 34 15 M 34 22 L 39 19 M 12 13 L 11 18 M 17 14 L 16 19 M 22 15 L 20 20 M 27 18 L 24 22 M 32 21 L 29 26 M 36 25 L 33 30"),
        "carriesAnemone": .init(base: "M 6 28 C 3 14 14 5 25 9 C 32 12 33 21 28 27 Z M 12 26 C 12 18 18 14 24 17 M 29 22 L 37 20 L 41 27 M 29 25 L 35 26 L 37 32 M 28 27 L 30 32", line: "M 10 11 C 9 8 10 6 11 5 M 10 11 C 7 9 6 8 4 8 M 10 11 C 12 9 14 7 16 6 M 24 9 C 23 6 23 4 24 2 M 24 9 C 26 7 28 6 30 5 M 24 9 C 21 7 20 5 19 3"),
        "bumpy": .init(line: "M 4 28 C 4 22 8 21 9 23 C 9 14 16 13 16 20 C 17 9 25 9 25 19 C 27 11 34 13 33 21 C 36 17 42 20 43 28", fill: "O 12 27 1.4 O 20 25 1.4 O 28 26 1.4 O 36 27 1.4"),
    ]

    // MARK: Size, place, behaviour and depth

    private static let arm = "M 3 11 L 20 12 L 31 13 C 34 10 37 11 38 12.5 L 45 14 L 45 16 L 38 16.5 C 37 21 33 21 31 19.5 L 20 20 L 3 22"
    private static let diver = "O 7 12 3.4 M 10.5 13 L 25 13 L 36 11 L 46 13 M 25 17.5 L 36 18.5 L 46 17 M 10.5 17 L 25 17.5 M 13 17 L 20 23"
    private static let thumb = "M 16 36 L 16 18 C 17 9 31 9 32 18 L 32 36 M 19 17 C 20 13 28 13 29 17 L 29 23 C 27 26 21 26 19 23 Z"
    private static let pointer = "M 46 13 L 32 16 L 29 18 L 6 18 C 2 18 2 25 6 25 L 29 25 L 32 33 L 46 33 M 15 18 L 15 25"
    private static func measure(_ from: Double, _ to: Double) -> String { "M \(from) 29 L \(to) 29 M \(from) 26 L \(from) 32 M \(to) 26 L \(to) 32" }

    private static let sizes: [String: VisualPictogram] = [
        "mm5": .init(base: thumb, fill: "O 24 9 0.9"),
        "mm10": .init(base: thumb, fill: "E 24 9 2.6 1"),
        "cm2": .init(base: thumb, line: "M 18 5 L 18 11 M 30 5 L 30 11 M 18 8 L 30 8", fill: "M 19 17 C 20 13 28 13 29 17 L 29 23 C 27 26 21 26 19 23 Z"),
        "cm5": .init(base: pointer, line: "M 3 10 L 15 10 M 3 7 L 3 13 M 15 7 L 15 13", fill: "M 15 18 L 6 18 C 2 18 2 25 6 25 L 15 25 Z"),
        "cm10": .init(base: pointer, line: "M 3 10 L 29 10 M 3 7 L 3 13 M 29 7 L 29 13", fill: "M 29 18 L 6 18 C 2 18 2 25 6 25 L 29 25 Z"),
        "cm20": .init(base: arm, line: measure(31, 45), fill: "M 31 13 L 45 14 L 45 16 L 31 19 Z"),
        "over20": .init(base: arm, line: measure(24, 45), fill: "M 24 12.5 L 45 14 L 45 16 L 24 18 Z"),
        "tiny": .init(base: arm, line: "M 41 29 L 45 29 M 41 26 L 41 32 M 45 26 L 45 32", fill: "M 41 13 L 45 14 L 45 16 L 41 16.3 Z"),
        "finger": .init(base: arm, line: measure(37.5, 45), fill: "M 38 12.5 L 45 14 L 45 16 L 38 16.5 Z"),
        "hand": .init(base: arm, line: measure(31, 45), fill: "M 31 13 C 34 10 37 11 38 12.5 L 45 14 L 45 16 L 38 16.5 C 37 21 33 21 31 19.5 Z"),
        "forearm": .init(base: arm, line: measure(19, 45), fill: "M 19 12 L 31 13 C 34 10 37 11 38 12.5 L 45 14 L 45 16 L 38 16.5 C 37 21 33 21 31 19.5 L 19 20 Z"),
        "arm": .init(base: arm, line: measure(3, 45), fill: arm + " Z"),
        "metre": .init(base: diver, line: measure(3, 26)),
        "overMetre": .init(base: diver, line: measure(3, 37)),
        "person": .init(base: "O 7 12 3 M 10 13 L 22 13 L 30 11.5 L 37 13 M 22 16.5 L 30 17.5 L 37 16.5 M 10 16.5 L 22 16.5", line: measure(3, 46)),
    ]

    private static let habitats: [String: VisualPictogram] = [
        "reef": .init(base: bottom, line: "M 15 31 L 15 18 M 15 24 L 8 17 L 8 10 M 8 15 L 4 12 M 15 20 L 21 14 L 21 7 M 21 12 L 25 9 M 33 31 C 28 25 26 20 30 17 C 34 13 42 15 43 21 C 44 26 40 29 38 31 M 31 22 C 33 20 35 23 37 21 M 33 26 C 35 24 37 27 39 25"),
        "rock": .init(line: "M 3 31 L 8 19 L 16 15 L 23 21 L 26 31 Z M 23 21 L 29 9 L 38 11 L 45 24 L 45 31 L 26 31 M 16 15 L 15 23 M 38 11 L 35 20"),
        "sand": .init(line: "M 3 14 C 9 10 13 18 19 14 C 25 10 29 18 35 14 C 39 11.5 42 13 45 14 M 3 21 C 9 17 13 25 19 21 C 25 17 29 25 35 21 C 39 18.5 42 20 45 21 M 3 28 C 9 24 13 32 19 28 C 25 24 29 32 35 28 C 39 25.5 42 27 45 28"),
        "rubble": .init(base: bottom, line: "M 5 31 L 8 25 L 14 26 L 15 31 M 17 31 L 18 22 L 25 20 L 28 26 L 27 31 M 31 31 L 33 25 L 40 24 L 43 31 M 10 21 L 13 15 L 18 17 M 29 19 L 33 14 L 37 19 Z"),
        "mud": .init(base: "M 3 20 L 45 20", line: "M 7 25 L 14 25 M 20 24 L 30 24 M 35 26 L 42 26 M 11 30 L 22 30 M 29 31 L 38 31 M 15 20 C 17 14 23 14 25 20", fill: "O 20 17.5 1.2"),
        "seagrass": .init(base: bottom, line: "M 8 31 C 6 22 10 16 7 6 M 14 31 C 16 22 11 16 15 9 M 21 31 C 19 21 24 14 20 3 M 27 31 C 29 22 25 17 29 8 M 34 31 C 32 22 37 15 33 5 M 40 31 C 42 23 38 18 41 11"),
        "mangrove": .init(base: "M 3 22 L 45 22", line: "M 22 3 L 22 13 M 26 3 L 26 13 M 22 13 C 16 15 12 22 10 33 M 26 13 C 32 15 36 22 38 33 M 22 13 C 20 18 18 25 18 33 M 26 13 C 28 18 30 25 30 33 M 24 13 L 24 33"),
        "openWater": .init(base: waves, line: small(23, 22, 1.1)),
        "surface": .init(line: waves + " M 4 13 C 8 9 11 9 14 13 C 18 17 21 17 24 13 C 28 9 31 9 34 13 C 38 17 41 17 44 13", fill: small(24, 23, 0.8)),
        "wall": .init(base: "M 4 6 L 24 6", line: "M 24 6 L 27 12 L 24 17 L 28 23 L 25 28 L 28 34 M 4 12 L 14 12 M 10 18 L 20 18 M 4 24 L 15 24 M 12 30 L 22 30", fill: small(38, 19, 0.75)),
        "wreck": .init(base: bottom, line: "M 4 20 L 10 31 M 4 20 L 40 12 L 45 6 L 42 31 M 17 17 L 15 8 L 23 6 L 25 15.3 M 31 14 L 29 2 M 29 2 L 40 12", fill: "O 18 24 1.6 O 25 22.5 1.6 O 32 21 1.6"),
        "hole": .init(line: "M 3 31 C 3 10 14 4 24 4 C 34 4 45 10 45 31 Z M 13 31 C 13 18 18 13 24 13 C 30 13 35 18 35 31", fill: "O 21 22 1.5 O 27 22 1.5"),
        "anemone": .init(base: "M 14 25 L 16 33 L 32 33 L 34 25", line: "M 14 25 C 8 21 10 14 5 11 M 18 24 C 14 17 17 11 12 5 M 23 23.5 C 20 16 24 10 21 3 M 27 23.5 C 30 16 26 10 30 4 M 31 24 C 35 17 32 12 37 6 M 34 25 C 40 21 38 15 43 12 M 14 25 C 20 22 28 22 34 25"),
    ]

    private static let behaviors: [String: VisualPictogram] = [
        "alone": .init(line: small(24, 18, 1.5)),
        "pair": .init(line: small(17, 12, 1.1) + " " + small(31, 25, 1.1)),
        "group": .init(line: small(11, 9, 0.75) + " " + small(28, 7, 0.75) + " " + small(20, 18, 0.75) + " " + small(37, 17, 0.75) + " " + small(11, 27, 0.75) + " " + small(29, 28, 0.75)),
        "hovering": .init(base: "M 24 3 L 24 8 M 21.5 5.5 L 24 3 L 26.5 5.5 M 24 28 L 24 33 M 21.5 30.5 L 24 33 L 26.5 30.5", line: small(23, 18, 1.4)),
        "hiding": .init(base: "M 20 32 L 24 14 L 34 7 L 45 13 L 45 32 Z", line: "M 22.5 21 C 17 14 9 15 4 21.5 C 9 28 16 28.5 21 26", fill: "O 11 20 1.5"),
        "resting": .init(base: bottom + " M 37 6 L 43 6 L 37 12 L 43 12 M 29 11 L 33 11 L 29 15 L 33 15", line: small(21, 23.5, 1.5)),
        "buried": .init(line: "M 10 23 C 13 14 27 12 34 23 M 3 24 L 45 24 M 8 29 L 15 29 M 21 29 L 30 29 M 36 29 L 42 29", fill: "O 17 19.5 1.6 O 22 18.5 1.6"),
        "crawling": .init(base: bottom, line: "M 8 20 C 10 11 34 11 38 20 Z M 12 20 L 9 26 L 10 30 M 19 20 L 17 25 L 18 30 M 27 20 L 29 25 L 28 30 M 34 20 L 37 26 L 36 30 M 41 11 L 46 11 M 43.5 8.5 L 46 11 L 43.5 13.5"),
        "upright": .init(line: "M 24 3 C 31 8 31 20 25 25 L 30 33 L 18 33 L 23 25 C 17 20 17 8 24 3 Z", fill: "O 22 10 1.4"),
        "grazing": .init(base: "M 3 31 L 45 31 M 12 31 L 12 24 M 12 28 L 8 24 M 12 27 L 16 23", line: "M 15 22 C 15 12 25 7 34 10 L 38 3 L 44 13 L 36 14 C 35 22 24 27 15 22 Z", fill: "O 20 17.5 1.4"),
        "cleaning": .init(base: "M 18 3 C 32 3 42 10 46 18 C 42 26 32 33 18 33", line: small(14, 18, 1.1), fill: "O 26 13 2"),
        "clinging": .init(base: "M 34 3 L 34 34", line: "M 10 9 L 17 8 C 18 3 25 3 26 8 C 27 13 25 15 27 19 C 28 24 27 26 32 27 C 38 28 38 23 34 23 C 31 23 31 26 33 30 M 10 9 L 11 11.5 L 17 11.5 C 20 13 17 17 18 21 C 19 25 22 27 25 26", fill: "O 21 7.5 1.3"),
        "swaying": .init(base: "M 6 8 C 2 14 2 22 6 28 M 3.5 9.5 L 6 8 L 7 11 M 42 8 C 46 14 46 22 42 28 M 44.5 26.5 L 42 28 L 41 25", line: small(23, 18, 1.4)),
    ]

    private static let depths: [String: VisualPictogram] = [
        "shallow": .init(base: waves + " M 24 14 L 24 34", bold: "M 17 14 L 31 14", fill: "O 24 14 3"),
        "middle": .init(base: waves + " M 24 12 L 24 34", bold: "M 17 22 L 31 22", fill: "O 24 22 3"),
        "deep": .init(base: waves + " M 24 12 L 24 34", bold: "M 17 31 L 31 31", fill: "O 24 31 3"),
    ]
}

private extension Double {
    /// Two decimals are far finer than the drawing.
    var rounded2: Double { (self * 100).rounded() / 100 }
}
