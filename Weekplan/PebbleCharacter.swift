import SwiftUI

// The redesigned Pebble: a solid cobalt soft tile with two white eyes, a mouth cut through the tile,
// and brows only when a mood asks for them. Geometry follows pebble-spec.md in units of a 100 x 100 frame.
// The dock and capture share the same tile and face geometry.

enum PebbleCharacter {
    /// The one user-facing name. Code still says Pebble; renaming its types and files is a later clean-up.
    static let displayName = "Slate"
    static let tile = Color(red: 8 / 255, green: 95 / 255, blue: 246 / 255)
    static let edgeLight = Color(red: 169 / 255, green: 204 / 255, blue: 1)

    // The V8f finish, shared with the app icon.
    static let volume: [Gradient.Stop] = [
        .init(color: Color(red: 63 / 255, green: 136 / 255, blue: 1), location: 0),
        .init(color: Color(red: 24 / 255, green: 104 / 255, blue: 249 / 255), location: 0.36),
        .init(color: Color(red: 8 / 255, green: 95 / 255, blue: 246 / 255), location: 0.6),
        .init(color: Color(red: 3 / 255, green: 56 / 255, blue: 166 / 255), location: 1)
    ]
    static let bounce = Color(red: 94 / 255, green: 155 / 255, blue: 1)
    static let cutLip = Color(red: 156 / 255, green: 194 / 255, blue: 1)
    static let eyeLow = Color(red: 211 / 255, green: 226 / 255, blue: 1)
    static let eyeShadow = Color(red: 0, green: 18 / 255, blue: 55 / 255)
}

enum PebbleMood: Hashable {
    case neutral, glance, happy, proud, asleep, listening, thinking, apologetic

    var blinks: Bool { self == .neutral || self == .glance || self == .listening || self == .thinking }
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
        case .listening:
            return PebblePose(leftEye: .bar(10, at: CGPoint(x: -11.5, y: -6)),
                              rightEye: .bar(10, at: CGPoint(x: 11.5, y: -6)), eyeWidth: 13,
                              mouth: .arc(6.5, 0, at: CGPoint(x: 4, y: 13)), mouthWidth: 4.14,
                              leftBrow: hiddenBrow, rightBrow: hiddenBrow, browOpacity: 0,
                              exponent: 3.4, scaleX: 0.95, scaleY: 1.07, lift: 0, lean: 0, gaze: .zero)
        case .thinking:
            return PebblePose(leftEye: .arc(9.5, 0, at: CGPoint(x: -10, y: -5), rotation: -6),
                              rightEye: .bar(3.5, at: CGPoint(x: 10, y: -5)), eyeWidth: 8,
                              mouth: .arc(5.85, 0, at: CGPoint(x: 8, y: 12), rotation: -16), mouthWidth: 4.26,
                              leftBrow: .arc(0, 0, at: CGPoint(x: -11, y: -23)),
                              rightBrow: .arc(7, 1.4, at: CGPoint(x: 11, y: -23), rotation: -8), browOpacity: 1,
                              exponent: 3.7, scaleX: 1, scaleY: 1, lift: 0, lean: 2, gaze: CGSize(width: 6, height: -6))
        case .apologetic:
            return PebblePose(leftEye: .arc(10, -1.5, at: CGPoint(x: -11.5, y: 0), rotation: -14),
                              rightEye: .arc(10, -1.5, at: CGPoint(x: 11.5, y: 0), rotation: 14), eyeWidth: 6,
                              mouth: .arc(7.8, 1.4, at: CGPoint(x: 3, y: 15), rotation: 6), mouthWidth: 4.14,
                              leftBrow: .arc(7, 0, at: CGPoint(x: -11, y: -17), rotation: -13),
                              rightBrow: .arc(7, 0, at: CGPoint(x: 11, y: -17), rotation: 13), browOpacity: 1,
                              exponent: 3.6, scaleX: 1, scaleY: 0.94, lift: 2, lean: -2, gaze: CGSize(width: 0, height: 2))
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

    var landing: UUID? = nil
    var voiceLevel: CGFloat = 0

    @Environment(\.dayseraReduceMotion) private var reduceMotion
    @State private var landingPulse = 0
    @State private var landedEyesClosed = false
    @State private var squashed = false

    var body: some View {
        // Breathing and blinking run as SwiftUI animations rather than a per-frame timeline,
        // so the idle character costs the main thread almost nothing.
        let moving = !reduceMotion && isActive
        figure(blinks: moving && mood.blinks)
            .modifier(PebbleBreathing(active: moving, asleep: mood == .asleep))
            .scaleEffect(x: moving && squashed ? 1.08 : 1, y: moving && squashed ? 0.9 : 1, anchor: .bottom)
            .onChange(of: landing) { _, trigger in
                if trigger != nil && !reduceMotion { landingPulse += 1 }
            }
            .task(id: landingPulse) {
                guard landingPulse > 0, moving else { return }
                defer { squashed = false; landedEyesClosed = false }
                withAnimation(.easeOut(duration: 0.07)) { squashed = true }
                guard (try? await Task.sleep(for: .milliseconds(70))) != nil else { return }
                withAnimation(TodayMotion.slate(false)) { squashed = false }
                guard (try? await Task.sleep(for: .milliseconds(130))) != nil else { return }
                withAnimation(.easeIn(duration: 0.07)) { landedEyesClosed = true }
                guard (try? await Task.sleep(for: .milliseconds(70))) != nil else { return }
                withAnimation(.easeOut(duration: 0.12)) { landedEyesClosed = false }
            }
    }

    private func figure(blinks: Bool) -> some View {
        let pose = PebblePose.of(mood)
        let unit = size / 100
        let sy = pose.scaleY * 1.03 + (reduceMotion ? 0 : 0.016 * voiceLevel)
        let sx = pose.scaleX
        let eyesOnly = size < 28
        // The V8f finish (light from the upper left, a bounce along the bottom, shaded eyes, a lit lip under the cut).
        // Below 28 pt the body stays flat.
        let finished = !eyesOnly
        let tile = PebbleTileShape(exponent: pose.exponent)
        let lineScale: CGFloat = eyesOnly ? 1.1 : 1
        let minimumLine = size < 44 ? 1.5 / unit : 0
        let eyeLine = max(pose.eyeWidth * unit * lineScale, minimumLine)
        // Eyes fall from white to a cool tone low down. Their centre sits about 11 units above the frame's middle.
        let eyeFill = LinearGradient(stops: [.init(color: .white, location: 0), .init(color: .white, location: 0.5),
                                             .init(color: PebbleCharacter.eyeLow, location: 1)],
                                     startPoint: UnitPoint(x: 0.5, y: 0.29), endPoint: UnitPoint(x: 0.5, y: 0.5))
        let eyes = ZStack {
            PebbleMarkShape(stroke: pose.leftEye)
                .stroke(finished ? AnyShapeStyle(eyeFill) : AnyShapeStyle(Color.white),
                        style: StrokeStyle(lineWidth: eyeLine, lineCap: .round, lineJoin: .round))
            PebbleMarkShape(stroke: pose.rightEye)
                .stroke(finished ? AnyShapeStyle(eyeFill) : AnyShapeStyle(Color.white),
                        style: StrokeStyle(lineWidth: eyeLine, lineCap: .round, lineJoin: .round))
        }
        let face = ZStack {
            if finished {
                // A soft shadow under the eyes.
                ZStack {
                    PebbleMarkShape(stroke: pose.leftEye)
                        .stroke(PebbleCharacter.eyeShadow, style: StrokeStyle(lineWidth: eyeLine, lineCap: .round))
                    PebbleMarkShape(stroke: pose.rightEye)
                        .stroke(PebbleCharacter.eyeShadow, style: StrokeStyle(lineWidth: eyeLine, lineCap: .round))
                }
                // No blur: a soft offset copy reads the same at dock size and stays cheap while Slate breathes.
                .offset(x: 0.5 * unit, y: 1.6 * unit)
                .opacity(0.14)
            }
            eyes
            if size >= 44 {
                PebbleMarkShape(stroke: pose.leftBrow)
                    .stroke(.white, style: StrokeStyle(lineWidth: 3.3 * unit, lineCap: .round))
                    .opacity(pose.browOpacity)
                PebbleMarkShape(stroke: pose.rightBrow)
                    .stroke(.white, style: StrokeStyle(lineWidth: 3.3 * unit, lineCap: .round))
                    .opacity(pose.browOpacity)
            }
        }
        .modifier(PebbleBlink(active: blinks))
        .scaleEffect(x: 1, y: landedEyesClosed && !reduceMotion ? 0.08 : 1, anchor: UnitPoint(x: 0.5, y: 0.46))
        let bodyFill = RadialGradient(stops: PebbleCharacter.volume, center: UnitPoint(x: 0.263, y: 0.209),
                                  startRadius: 0, endRadius: 99.5 * unit)
        return ZStack {
            Group {
                if finished { tile.fill(bodyFill) } else { tile.fill(PebbleCharacter.tile) }
            }
            .overlay {
                if finished {
                    // Light bounced up from below, a faint lift along the bottom edge.
                    tile.fill(LinearGradient(colors: [PebbleCharacter.bounce.opacity(0.34), PebbleCharacter.bounce.opacity(0)],
                                             startPoint: .bottom, endPoint: UnitPoint(x: 0.5, y: 0.75)))
                }
            }
            .overlay {
                // A faint light along the top edge, inside the tile.
                tile.stroke(PebbleCharacter.edgeLight.opacity(0.5), lineWidth: 2 * unit)
                    .offset(y: 6 * unit)
                    .blur(radius: 3.5 * unit)
                    .mask(tile)
            }
            if !eyesOnly {
                if finished {
                    // The cut's lower edge catches the light: a thin lit lip just below the mouth.
                    PebbleMarkShape(stroke: pose.mouth)
                        .stroke(PebbleCharacter.cutLip.opacity(0.3),
                                style: StrokeStyle(lineWidth: max(pose.mouthWidth * unit, minimumLine) + 0.8 * unit,
                                                   lineCap: .round, lineJoin: .round))
                        .offset(x: 3 * unit, y: (-7 + 0.4) * unit)
                        .scaleEffect(0.92)
                        .mask(tile)
                }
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
        .id(reduceMotion ? mood : .neutral)
        .transition(.opacity)
        .animation(TodayMotion.tap(reduceMotion), value: mood)
        .accessibilityHidden(true)
    }
}

/// Breathing: the tile swells about 1.1% tall (2.5% asleep) on a 4.8 s cycle (6.5 s asleep),
/// narrowing by under half as much, anchored at the bottom.
private struct PebbleBreathing: ViewModifier {
    let active: Bool
    let asleep: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if active {
            let amplitude: CGFloat = asleep ? 0.025 : 0.011
            let half = (asleep ? 6.5 : 4.8) / 2
            content.phaseAnimator([false, true]) { view, inhaled in
                view.scaleEffect(x: inhaled ? 1 - amplitude * 0.45 : 1 + amplitude * 0.45,
                                 y: inhaled ? 1 + amplitude : 1 - amplitude, anchor: .bottom)
            } animation: { _ in .easeInOut(duration: half) }
        } else {
            content
        }
    }
}

/// Blinking: an uneven cycle of about 9.7 s with a quick double blink. Each blink closes in 70 ms
/// and opens in 120 ms, to 8% of the eye height.
private struct PebbleBlink: ViewModifier {
    let active: Bool

    private enum Phase: CaseIterable {
        case open, shut, reopened, shutAgain, between, shutQuick

        var height: CGFloat {
            switch self {
            case .shut, .shutAgain, .shutQuick: return 0.08
            default: return 1
            }
        }

        var animation: Animation {
            switch self {
            case .shut: return .easeIn(duration: 0.07).delay(5.39)
            case .shutAgain: return .easeIn(duration: 0.07).delay(3.49)
            case .shutQuick: return .easeIn(duration: 0.07).delay(0.25)
            default: return .easeOut(duration: 0.12)
            }
        }
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if active {
            content.phaseAnimator(Phase.allCases) { view, phase in
                view.scaleEffect(x: 1, y: phase.height, anchor: UnitPoint(x: 0.5, y: 0.46))
            } animation: { $0.animation }
        } else {
            content
        }
    }
}
