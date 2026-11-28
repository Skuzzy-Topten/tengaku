import SwiftUI

/// One stroke of a kanji: a drawable path in KanjiVG's 109×109 coordinate
/// space, plus the point where the stroke starts (for the start dot).
struct KanjiStrokeData {
    let path: Path
    let start: CGPoint
}

/// Loads and parses KanjiVG stroke-order SVG files bundled in the app.
///
/// Files are named by the character's Unicode code point as a 5-digit
/// lowercase hex string, e.g. 日 (U+65E5) → "065e5.svg". Data is CC BY-SA 3.0
/// from the KanjiVG project (https://kanjivg.tagaini.net).
enum KanjiVGLoader {
    /// KanjiVG canvas size; all coordinates live in this space.
    static let canvas: CGFloat = 109

    private static var cache: [Character: [KanjiStrokeData]] = [:]

    /// Returns the ordered strokes for a kanji, or nil if no SVG is bundled.
    static func strokes(for kanji: Character) -> [KanjiStrokeData]? {
        if let cached = cache[kanji] { return cached }

        guard let scalar = kanji.unicodeScalars.first else { return nil }
        let name = String(format: "%05x", scalar.value)

        // Depending on how Xcode copies the folder, the file may land at the
        // bundle root or keep its folder path. Try the likely locations.
        let url = Bundle.main.url(forResource: name, withExtension: "svg")
            ?? Bundle.main.url(forResource: name, withExtension: "svg", subdirectory: "kanji")
            ?? Bundle.main.url(forResource: name, withExtension: "svg", subdirectory: "KanjiVG/kanji")
            ?? Bundle.main.url(forResource: name, withExtension: "svg", subdirectory: "KanjiVG")

        guard
            let url,
            let svg = try? String(contentsOf: url, encoding: .utf8)
        else {
            return nil
        }

        let strokes = parse(svg: svg)
        guard !strokes.isEmpty else { return nil }
        cache[kanji] = strokes
        return strokes
    }

    // MARK: - SVG parsing

    /// Extracts each stroke's `d="…"` path data in document order and parses it.
    private static func parse(svg: String) -> [KanjiStrokeData] {
        var result: [KanjiStrokeData] = []
        let ns = svg as NSString
        let pattern = "<path[^>]*\\sd=\"([^\"]+)\""
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        let matches = regex.matches(in: svg, range: NSRange(location: 0, length: ns.length))
        for match in matches where match.numberOfRanges > 1 {
            let d = ns.substring(with: match.range(at: 1))
            if let stroke = parsePathData(d) {
                result.append(stroke)
            }
        }
        return result
    }

    /// Parses a single SVG path-data string into a stroke.
    /// Supports M/m, L/l, C/c, S/s, Z/z — the commands KanjiVG uses.
    private static func parsePathData(_ d: String) -> KanjiStrokeData? {
        var scanner = PathScanner(d)
        var path = Path()
        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        var start: CGPoint?
        var lastControl: CGPoint?
        var lastCommand: Character = " "

        func reflected() -> CGPoint {
            guard let lc = lastControl,
                  lastCommand == "C" || lastCommand == "c" || lastCommand == "S" || lastCommand == "s"
            else { return current }
            return CGPoint(x: 2 * current.x - lc.x, y: 2 * current.y - lc.y)
        }

        while let cmd = scanner.nextCommand() {
            switch cmd {
            case "M", "m":
                guard let x = scanner.nextNumber(), let y = scanner.nextNumber() else { return nil }
                current = cmd == "m" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.move(to: current)
                subpathStart = current
                if start == nil { start = current }
                lastControl = nil
                // Subsequent coordinate pairs after M are treated as L.
                while scanner.peekIsNumber() {
                    guard let lx = scanner.nextNumber(), let ly = scanner.nextNumber() else { break }
                    current = cmd == "m" ? CGPoint(x: current.x + lx, y: current.y + ly) : CGPoint(x: lx, y: ly)
                    path.addLine(to: current)
                }
            case "L", "l":
                while scanner.peekIsNumber() {
                    guard let x = scanner.nextNumber(), let y = scanner.nextNumber() else { break }
                    current = cmd == "l" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                    path.addLine(to: current)
                }
                lastControl = nil
            case "C", "c":
                while scanner.peekIsNumber() {
                    guard
                        let x1 = scanner.nextNumber(), let y1 = scanner.nextNumber(),
                        let x2 = scanner.nextNumber(), let y2 = scanner.nextNumber(),
                        let x = scanner.nextNumber(), let y = scanner.nextNumber()
                    else { break }
                    let rel = cmd == "c"
                    let c1 = CGPoint(x: (rel ? current.x : 0) + x1, y: (rel ? current.y : 0) + y1)
                    let c2 = CGPoint(x: (rel ? current.x : 0) + x2, y: (rel ? current.y : 0) + y2)
                    let end = CGPoint(x: (rel ? current.x : 0) + x, y: (rel ? current.y : 0) + y)
                    path.addCurve(to: end, control1: c1, control2: c2)
                    lastControl = c2
                    current = end
                }
            case "S", "s":
                while scanner.peekIsNumber() {
                    guard
                        let x2 = scanner.nextNumber(), let y2 = scanner.nextNumber(),
                        let x = scanner.nextNumber(), let y = scanner.nextNumber()
                    else { break }
                    let rel = cmd == "s"
                    let c1 = reflected()
                    let c2 = CGPoint(x: (rel ? current.x : 0) + x2, y: (rel ? current.y : 0) + y2)
                    let end = CGPoint(x: (rel ? current.x : 0) + x, y: (rel ? current.y : 0) + y)
                    path.addCurve(to: end, control1: c1, control2: c2)
                    lastControl = c2
                    current = end
                    lastCommand = cmd
                }
            case "Z", "z":
                path.closeSubpath()
                current = subpathStart
                lastControl = nil
            default:
                return nil
            }
            lastCommand = cmd
        }

        guard let start else { return nil }
        return KanjiStrokeData(path: path, start: start)
    }
}

/// A small cursor over SVG path-data, reading commands and numbers.
private struct PathScanner {
    private let chars: [Character]
    private var index = 0

    init(_ string: String) {
        self.chars = Array(string)
    }

    private mutating func skipSeparators() {
        while index < chars.count {
            let c = chars[index]
            if c == " " || c == "," || c == "\n" || c == "\t" || c == "\r" {
                index += 1
            } else {
                break
            }
        }
    }

    mutating func nextCommand() -> Character? {
        skipSeparators()
        guard index < chars.count else { return nil }
        let c = chars[index]
        if c.isLetter {
            index += 1
            return c
        }
        return nil
    }

    mutating func peekIsNumber() -> Bool {
        skipSeparators()
        guard index < chars.count else { return false }
        let c = chars[index]
        return c.isNumber || c == "-" || c == "+" || c == "."
    }

    mutating func nextNumber() -> CGFloat? {
        skipSeparators()
        guard index < chars.count else { return nil }
        var s = ""
        if chars[index] == "-" || chars[index] == "+" {
            s.append(chars[index]); index += 1
        }
        var seenDot = false
        while index < chars.count {
            let c = chars[index]
            if c.isNumber {
                s.append(c); index += 1
            } else if c == "." && !seenDot {
                seenDot = true; s.append(c); index += 1
            } else if c == "e" || c == "E" {
                s.append(c); index += 1
                if index < chars.count, chars[index] == "-" || chars[index] == "+" {
                    s.append(chars[index]); index += 1
                }
            } else {
                break
            }
        }
        return Double(s).map { CGFloat($0) }
    }
}
