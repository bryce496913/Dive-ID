import SwiftUI

/// Draws a `VisualPictogram`: what the choice belongs to faintly, the choice itself in full.
/// Always beside a label, so it is hidden from VoiceOver.
struct VisualPictogramView: View {
    let pictogram: VisualPictogram

    var body: some View {
        ZStack {
            shape(pictogram.base).stroke(style: stroke(1.4)).opacity(0.5)
            shape(pictogram.line).stroke(style: stroke(1.9))
            shape(pictogram.bold).stroke(style: stroke(3.4))
            shape(pictogram.fill).fill()
        }
        .aspectRatio(VisualPictogram.width / VisualPictogram.height, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func shape(_ text: String) -> PictogramShape { PictogramShape(elements: VisualPictogram.elements(text) ?? []) }
    /// Widths are for the size the tiles use; round ends keep small details open.
    private func stroke(_ width: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
}

private struct PictogramShape: Shape {
    let elements: [VisualPictogram.Element]

    func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / VisualPictogram.width, rect.height / VisualPictogram.height)
        let left = rect.midX - VisualPictogram.width * scale / 2, top = rect.midY - VisualPictogram.height * scale / 2
        func point(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: left + x * scale, y: top + y * scale) }
        var path = Path()
        for element in elements {
            switch element {
            case .move(let x, let y): path.move(to: point(x, y))
            case .line(let x, let y): path.addLine(to: point(x, y))
            case .curve(let x1, let y1, let x2, let y2, let x, let y): path.addCurve(to: point(x, y), control1: point(x1, y1), control2: point(x2, y2))
            case .close: path.closeSubpath()
            case .ellipse(let x, let y, let rx, let ry):
                path.addEllipse(in: CGRect(x: left + (x - rx) * scale, y: top + (y - ry) * scale, width: rx * 2 * scale, height: ry * 2 * scale))
            }
        }
        return path
    }
}

/// The swatches' colours on screen. They only show the choice: what a colour means to the
/// search is `VisualTraits.colors`.
extension VisualColor {
    var swatch: Color {
        switch key {
        case "black": Color(red: 0.04, green: 0.04, blue: 0.05)
        case "darkGray": Color(red: 0.27, green: 0.28, blue: 0.31)
        case "gray": Color(red: 0.55, green: 0.56, blue: 0.59)
        case "silver": Color(red: 0.80, green: 0.83, blue: 0.87)
        case "white": .white
        case "cream": Color(red: 0.98, green: 0.93, blue: 0.76)
        case "tan": Color(red: 0.82, green: 0.68, blue: 0.47)
        case "brown": Color(red: 0.43, green: 0.26, blue: 0.13)
        case "red": Color(red: 0.83, green: 0.11, blue: 0.13)
        case "pink": Color(red: 0.97, green: 0.56, blue: 0.70)
        case "orange": Color(red: 0.98, green: 0.51, blue: 0.09)
        case "yellow": Color(red: 1.00, green: 0.86, blue: 0.13)
        case "olive": Color(red: 0.47, green: 0.48, blue: 0.16)
        case "green": Color(red: 0.16, green: 0.62, blue: 0.27)
        case "turquoise": Color(red: 0.15, green: 0.78, blue: 0.78)
        case "blue": Color(red: 0.10, green: 0.35, blue: 0.90)
        case "purple": Color(red: 0.49, green: 0.20, blue: 0.72)
        default: .gray
        }
    }
    /// A tick that shows on the swatch.
    var tick: Color { ["silver", "white", "cream", "tan", "pink", "orange", "yellow", "turquoise"].contains(key) ? .black : .white }
}
