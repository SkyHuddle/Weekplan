import SwiftUI

// The redesigned Pebble: a solid cobalt soft tile with two white eyes, a mouth cut through the tile,
// and brows only when a mood asks for them. Geometry follows pebble-spec.md in units of a 100 x 100 frame.
// The previous glass Pebble (`Pebble`, `PebbleGlassShell` and PebbleMorph.metal) stays in the project for the
// capture screen and can be removed once capture moves to this character.

enum PebbleCharacter {
    /// The one user-facing name. Code still says Pebble; renaming its types and files is a later clean-up.
    static let displayName = "Slate"
    static let tile = Color(red: 8 / 255, green: 95 / 255, blue: 246 / 255)
    static let edgeLight = Color(red: 169 / 255, green: 204 / 255, blue: 1)
}

enum PebbleMood: Equatable {
    case neutral, glance, happy, proud, asleep

    var blinks: Bool { self == .neutral || self == .glance }
}

/// Nine points along a mark's centre line, morphable point by point.
struct PebbleStroke: VectorArithmetic {
    var values: [CGFloat]

    static let count = 18
    static var zero: PebbleStroke { PebbleStroke(values: Array(repeating: 0, count: count)) }

    static func + (lhs: PebbleStroke, rhs: PebbleStroke) -> PebbleStroke {
        PebbleStroke(values: zip(lhs.padded, rhs.padded).map { $0 + $1 })
    }

    static func - (lhs: PebbleStroke, rhs: PebbleStroke) -> PebbleStroke {
        PebbleStroke(values: zip(lhs.padded, rhs.padded).map { $0 - $1 })
    }

    mutating func scale(by rhs: Double) { values = padded.map { $0 * CGFloat(rhs) } }

    var magnitudeSquared: Double { padded.reduce(0) { $0 + Double($1 * $1) } }

    private var padded: [CGFloat] {
        values.count == Self.count ? values : values + Array(repeating: 0, count: max(0, Self.count - values.count))
    }

    var points: [CGPoint] {
        stride(from: 0, to: Self.count, by: 2).map { CGPoint(x: padded[$0], y: padded[$0 + 1]) }
    }

    init(values: [CGFloat]) { self.values = values }

    init(points: [CGPoint]) { values = points.flatMap { [$0.x, $0.y] } }

    /// A vertical stroke of length h, drawn as a hair-thin loop so its turn has no cusp.
    static func bar(_ h: CGFloat, at center: CGPoint, rotation: Double = 0) -> PebbleStroke {
        line(center: center, rotation: rotation) { s in
            CGPoint(x: -0.3 * cos(.pi * s), y: h / 2 - h * s)
        }
    }

    /// A horizontal stroke of length w whose middle is raised by h (h > 0 is a cap, h < 0 a cup).
    static func arc(_ w: CGFloat, _ h: CGFloat, at center: CGPoint, rotation: Double = 0) -> PebbleStroke {
        line(center: center, rotation: rotation) { s in
            CGPoint(x: -w / 2 + w * s, y: -h * sin(.pi * s))
        }
    }

    private static func line(center: CGPoint, rotation: Double, _ point: (CGFloat) -> CGPoint) -> PebbleStroke {
        let angle = rotation * .pi / 180
        let points = (0..<9).map { index -> CGPoint in
            let p = point(CGFloat(index) / 8)
            return CGPoint(x: center.x + p.x * cos(angle) - p.y * sin(angle),
                           y: center.y + p.x * sin(angle) + p.y * cos(angle))
        }
        return PebbleStroke(points: points)
    }
}

/// One mark (eye, mouth or brow) as a smooth open curve through its nine points, in face units.
private struct PebbleMarkShape: Shape {
    var stroke: PebbleStroke

    var animatableData: PebbleStroke {
        get { stroke }
        set { stroke = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let unit = rect.width / 100
        let points = stroke.points.map { CGPoint(x: rect.midX + $0.x * unit, y: rect.midY + $0.y * unit) }
        var path = Path()
        guard let first = points.first else { return path }
        path.move(to: first)
        // Catmull-Rom through the points.
        for index in 0..<(points.count - 1) {
            let p0 = points[max(index - 1, 0)], p1 = points[index]
            let p2 = points[index + 1], p3 = points[min(index + 2, points.count - 1)]
            path.addCurve(to: p2,
                          control1: CGPoint(x: p1.x + (p2.x - p0.x) / 6, y: p1.y + (p2.y - p0.y) / 6),
                          control2: CGPoint(x: p2.x - (p3.x - p1.x) / 6, y: p2.y - (p3.y - p1.y) / 6))
        }
        return path
    }
}

/// The tile: a superellipse whose area stays that of a circle the size of the frame.
private struct PebbleTileShape: Shape {
    var exponent: CGFloat

    var animatableData: CGFloat {
        get { exponent }
        set { exponent = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let n = Double(max(exponent, 2))
        let radius = rect.width / 2
        let half = radius * CGFloat(sqrt(.pi * tgamma(1 + 2 / n) / (4 * pow(tgamma(1 + 1 / n), 2))))
        var path = Path()
        for index in 0..<72 {
            let t = Double(index) / 72 * 2 * .pi
            let c = cos(t), s = sin(t)
            let x = CGFloat(copysign(pow(abs(c), 2 / n), c)) * half
            let y = CGFloat(copysign(pow(abs(s), 2 / n), s)) * half
            let point = CGPoint(x: rect.midX + x, y: rect.midY + y)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

private struct PebblePose {
    var leftEye: PebbleStroke
    var rightEye: PebbleStroke
    var eyeWidth: CGFloat
    var mouth: PebbleStroke
    var mouthWidth: CGFloat
    var leftBrow: PebbleStroke
    var rightBrow: PebbleStroke
    var browOpacity: Double
    var exponent: CGFloat
    var scaleX: CGFloat
    var scaleY: CGFloat
    var lift: CGFloat
    var lean: Double
    var gaze: CGSize

    static func of(_ mood: PebbleMood) -> PebblePose {
        let hiddenBrow = PebbleStroke.arc(6, 0, at: CGPoint(x: 0, y: -22))
        switch mood {
        case .neutral, .glance:
            return PebblePose(leftEye: .bar(7, at: CGPoint(x: -11, y: -4)), rightEye: .bar(7, at: CGPoint(x: 11, y: -4)),
                              eyeWidth: 12.5,
                              mouth: .arc(8.45, -0.9, at: CGPoint(x: 4, y: 13), rotation: -8), mouthWidth: 4.37,
                              leftBrow: hiddenBrow, rightBrow: hiddenBrow, browOpacity: 0,
                              exponent: 3.7, scaleX: 1, scaleY: 1, lift: 0,
                              lean: mood == .glance ? -2.5 : 0, gaze: mood == .glance ? CGSize(width: -4, height: 1) : .zero)
        case .happy:
            return PebblePose(leftEye: .arc(14, 5.5, at: CGPoint(x: -11.5, y: -4)), rightEye: .arc(14, 5.5, at: CGPoint(x: 11.5, y: -4)),
                              eyeWidth: 5.8,
                              mouth: .arc(8.3, -2.1, at: CGPoint(x: 5, y: 12), rotation: -10), mouthWidth: 4.6,
                              leftBrow: hiddenBrow, rightBrow: hiddenBrow, browOpacity: 0,
                              exponent: 3.6, scaleX: 1, scaleY: 1, lift: 0, lean: 0, gaze: .zero)
        case .proud:
            return PebblePose(leftEye: .arc(14.5, 6.5, at: CGPoint(x: -12, y: -7), rotation: -12),
                              rightEye: .arc(14.5, 6.5, at: CGPoint(x: 12, y: -7), rotation: 12),
                              eyeWidth: 6,
                              mouth: .arc(9.9, -2.6, at: CGPoint(x: 4, y: 12), rotation: -8), mouthWidth: 5.15,
                              leftBrow: .arc(6.5, 1.2, at: CGPoint(x: -12, y: -24)),
                              rightBrow: .arc(6.5, 1.2, at: CGPoint(x: 12, y: -24)), browOpacity: 1,
                              exponent: 3.5, scaleX: 1, scaleY: 1.03, lift: 0, lean: 0, gaze: .zero)
        case .asleep:
            return PebblePose(leftEye: .arc(12, -4.5, at: CGPoint(x: -11.5, y: 0)), rightEye: .arc(12, -4.5, at: CGPoint(x: 11.5, y: 0)),
                              eyeWidth: 5.6,
                              mouth: .arc(6.5, -1.3, at: CGPoint(x: 4, y: 14)), mouthWidth: 3.92,
                              leftBrow: hiddenBrow, rightBrow: hiddenBrow, browOpacity: 0,
                              exponent: 2.6, scaleX: 1.10, scaleY: 0.84, lift: 5, lean: 0, gaze: .zero)
        }
    }
}

/// The character at any size. Below 44 pt the brows drop; below 28 pt only the eyes draw, 10% larger.
struct PebbleCharacterView: View {
    var mood: PebbleMood = .neutral
    var size: CGFloat = 65
    /// Breathing and blinking pause when Pebble is covered or the app is inactive.
    var isActive = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion || !isActive {
            figure(breath: 0, blink: 1)
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                let time = context.date.timeIntervalSinceReferenceDate
                figure(breath: breath(at: time), blink: mood.blinks ? blink(at: time) : 1)
            }
        }
    }

    private func breath(at time: Double) -> CGFloat {
        let period = mood == .asleep ? 6.5 : 4.8
        return CGFloat(sin(time / period * 2 * .pi))
    }

    /// Eye height: closes at 2.30, 5.98 and 6.42 s of a 9.7 s cycle, 70 ms down and 120 ms up, to 8%.
    private func blink(at time: Double) -> CGFloat {
        let phase = time.truncatingRemainder(dividingBy: 9.7)
        for start in [2.30, 5.98, 6.42] {
            let t = phase - start
            if t >= 0 && t < 0.07 { return CGFloat(1 - 0.92 * (t / 0.07)) }
            if t >= 0.07 && t < 0.19 { return CGFloat(0.08 + 0.92 * ((t - 0.07) / 0.12)) }
        }
        return 1
    }

    private func figure(breath: CGFloat, blink: CGFloat) -> some View {
        let pose = PebblePose.of(mood)
        let unit = size / 100
        let amplitude: CGFloat = mood == .asleep ? 0.025 : 0.011
        let sy = pose.scaleY * 1.03 * (1 + amplitude * breath)
        let sx = pose.scaleX * (1 - amplitude * 0.45 * breath)
        let eyesOnly = size < 28
        let tile = PebbleTileShape(exponent: pose.exponent)
        let lineScale: CGFloat = eyesOnly ? 1.1 : 1
        let minimumLine = size < 44 ? 1.5 / unit : 0
        let face = ZStack {
            PebbleMarkShape(stroke: pose.leftEye)
                .stroke(.white, style: StrokeStyle(lineWidth: max(pose.eyeWidth * unit * lineScale, minimumLine), lineCap: .round, lineJoin: .round))
            PebbleMarkShape(stroke: pose.rightEye)
                .stroke(.white, style: StrokeStyle(lineWidth: max(pose.eyeWidth * unit * lineScale, minimumLine), lineCap: .round, lineJoin: .round))
            if size >= 44 {
                PebbleMarkShape(stroke: pose.leftBrow)
                    .stroke(.white, style: StrokeStyle(lineWidth: 3.3 * unit, lineCap: .round))
                    .opacity(pose.browOpacity)
                PebbleMarkShape(stroke: pose.rightBrow)
                    .stroke(.white, style: StrokeStyle(lineWidth: 3.3 * unit, lineCap: .round))
                    .opacity(pose.browOpacity)
            }
        }
        .scaleEffect(x: 1, y: blink, anchor: UnitPoint(x: 0.5, y: 0.46))
        return ZStack {
            tile.fill(PebbleCharacter.tile)
                .overlay {
                    // A faint light along the top edge, inside the tile.
                    tile.stroke(PebbleCharacter.edgeLight.opacity(0.5), lineWidth: 2 * unit)
                        .offset(y: 6 * unit)
                        .blur(radius: 3.5 * unit)
                        .mask(tile)
                }
            if !eyesOnly {
                // The mouth is a cut: it shows whatever is behind the tile.
                PebbleMarkShape(stroke: pose.mouth)
                    .stroke(.black, style: StrokeStyle(lineWidth: max(pose.mouthWidth * unit, minimumLine), lineCap: .round, lineJoin: .round))
                    .offset(x: 3 * unit, y: -7 * unit)
                    .scaleEffect(0.92)
                    .blendMode(.destinationOut)
            }
            face
                .scaleEffect(eyesOnly ? 1.1 : 1)
                .offset(x: (3 + pose.gaze.width) * unit, y: (-7 + pose.gaze.height) * unit)
                .scaleEffect(0.92)
        }
        .compositingGroup()
        .scaleEffect(x: sx, y: sy, anchor: .bottom)
        .rotationEffect(.degrees(-3 + pose.lean), anchor: .bottom)
        .offset(y: pose.lift * unit)
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.5), radius: 5 * unit, y: 5 * unit)
        .animation(reduceMotion ? .easeInOut(duration: 0.25) : .spring(duration: 0.44, bounce: 0.28), value: mood)
        .accessibilityHidden(true)
    }
}
