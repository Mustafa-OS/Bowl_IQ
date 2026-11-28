import SwiftUI

/// A cricket ball, lit.
///
/// Drawn rather than shipped: a four-ounce sphere is a radial falloff, a
/// specular highlight, a bounce light along the shaded rim and a seam that
/// narrows as it turns away — all of which a gradient can do, and none of
/// which needs a model file, a texture atlas or a renderer. It stays sharp at
/// any size, it re-colours with the palette, and it costs nothing to ship.
///
/// The lighting is fixed: one source above and to the left, the way a ball
/// looks under a floodlight, which is the only consistent way to make a flat
/// screen read as round.
struct CricketBall: View {
    var size: CGFloat
    /// How far the seam has rotated out of the plane of the screen, 0 for
    /// edge-on (the classic two-stitch-line view) to 1 for face-on.
    var seamTurn: Double = 0.42
    /// Slowly turns the ball, for a hero. Off everywhere else: a control
    /// that never stops moving is a control you stop seeing.
    var rolling = false

    @State private var phase: Double = 0

    private var light: UnitPoint { .init(x: 0.32, y: 0.26) }

    var body: some View {
        ZStack {
            // The body of the ball: lit face through to a deep shadowed limb.
            Circle()
                .fill(RadialGradient(
                    colors: [Color(hex: 0xF0665C), Color.ballRedLight,
                             Color.ballRed, Color(hex: 0x7E1B16),
                             Color(hex: 0x3A0906)],
                    center: light, startRadius: 0, endRadius: size * 0.92))

            // Leather. Fine, uneven, and almost invisible — which is what
            // stops the gradient reading as a plastic button.
            LeatherGrain()
                .clipShape(Circle())
                .opacity(0.45)

            seam

            // Bounce light along the dark limb. Without it the shaded side
            // goes flat and the ball looks like a disc with a gradient.
            Circle()
                .strokeBorder(
                    AngularGradient(
                        colors: [.clear, .clear, Color(hex: 0xFF9A86).opacity(0.55),
                                 Color(hex: 0xFFC2A8).opacity(0.75),
                                 Color(hex: 0xFF9A86).opacity(0.4), .clear, .clear],
                        center: .center,
                        angle: .degrees(20)),
                    lineWidth: max(size * 0.035, 1))

            // The lacquer: one hard, small highlight where the light sits.
            Ellipse()
                .fill(Color.white.opacity(0.40))
                .frame(width: size * 0.22, height: size * 0.13)
                .rotationEffect(.degrees(-28))
                .offset(x: -size * 0.18, y: -size * 0.24)
                .blur(radius: size * 0.045)
        }
        // Every blend inside has to resolve against the ball and nothing
        // else. Without this the multiplied leather composites against
        // whatever is behind the button and turns the ball to chalk.
        .compositingGroup()
        .clipShape(Circle())
        .frame(width: size, height: size)
        .rotationEffect(.degrees(rolling ? phase : 0))
        .shadow(color: Color.ballRedDark.opacity(0.5), radius: size * 0.22,
                y: size * 0.07)
        .task {
            guard rolling, !UIAccessibility.isReduceMotionEnabled else { return }
            withAnimation(.linear(duration: 14).repeatForever(autoreverses: false)) {
                phase = 360
            }
        }
    }

    /// The seam, with the stitches thinning and fading as the leather turns
    /// away from the light.
    private var seam: some View {
        Canvas { context, box in
            let w = box.width, h = box.height
            let centre = CGPoint(x: w / 2, y: h / 2)
            let radius = w / 2

            for (index, offset) in [-0.085, 0.085].enumerated() {
                var path = Path()
                let steps = 44
                for step in 0...steps {
                    // A great circle seen at an angle: the across-axis is
                    // squashed by how far the seam has turned.
                    let t = Double(step) / Double(steps) * .pi - .pi / 2
                    let along = sin(t)
                    let across = cos(t) * seamTurn + offset * 2
                    let p = CGPoint(x: centre.x + across * radius * 0.95,
                                    y: centre.y + along * radius * 0.95)
                    if step == 0 { path.move(to: p) } else { path.addLine(to: p) }
                }

                let dash = max(w * 0.055, 1.5)
                context.stroke(
                    path,
                    with: .linearGradient(
                        Gradient(colors: [Color(hex: 0x2A0604).opacity(0.25),
                                          Color(hex: 0xF6E6CF).opacity(index == 0 ? 0.9 : 0.75),
                                          Color(hex: 0x2A0604).opacity(0.3)]),
                        startPoint: .zero, endPoint: CGPoint(x: 0, y: h)),
                    style: StrokeStyle(lineWidth: max(w * 0.028, 1),
                                       lineCap: .round, dash: [dash * 0.55, dash * 0.6]))
            }
        }
        .rotationEffect(.degrees(-16))
    }
}

/// Fine leather mottle, generated once.
///
/// The same trick as the film grain over the whole app, at a different scale:
/// a small tile of noise, drawn at run time so there is no asset to keep in
/// step with the palette, multiplied over whatever it covers.
struct LeatherGrain: View {
    var body: some View {
        Image(uiImage: LeatherGrain.tile)
            .resizable(resizingMode: .tile)
            .opacity(0.5)
            .blendMode(.multiply)
            .allowsHitTesting(false)
    }

    nonisolated(unsafe) static let tile: UIImage = {
        let side = 56
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side))
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: side, height: side))
            // Pebbled, not speckled: overlapping soft blobs read as hide,
            // single pixels read as dirt on the lens.
            for _ in 0..<420 {
                let x = Double.random(in: 0..<Double(side))
                let y = Double.random(in: 0..<Double(side))
                let r = Double.random(in: 0.6..<2.1)
                let dark = Double.random(in: 0.82...1.0)
                UIColor(white: dark, alpha: 0.5).setFill()
                context.cgContext.fillEllipse(
                    in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            }
        }
    }()
}
