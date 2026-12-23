import FreefallClient
import SwiftUI

/// Shared only by the setup pages and the command panel.
struct FridayGlass: View {
  var radius: CGFloat = 20
  var accent: Color = .clear
  @Environment(\.accessibilityReduceTransparency) private var solid
  @Environment(\.onboardingStatic) private var snapshot
  @Environment(\.colorScheme) private var scheme

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
    Group {
      if solid || snapshot {
        shape.fill(OB.card).overlay(shape.fill(accent))
      } else if #available(macOS 26.0, *) {
        Color.clear.glassEffect(.regular.tint(accent), in: shape)
      } else {
        shape.fill(.thinMaterial).overlay(shape.fill(accent))
      }
    }
    .overlay(
      shape.strokeBorder(
        LinearGradient(
          colors: [
            .white.opacity(scheme == .dark ? 0.23 : 0.85),
            .white.opacity(0.04), OB.line.opacity(0.5),
          ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.75)
    )
    .allowsHitTesting(false)
  }
}

struct FridayAtmosphere: View {
  @Environment(\.accessibilityReduceTransparency) private var solid
  var body: some View {
    ZStack {
      if solid {
        OB.surface
      } else {
        Rectangle().fill(.regularMaterial)
        Color(red: 0.042, green: 0.054, blue: 0.094).opacity(0.76)
        LinearGradient(
          colors: [.indigo.opacity(0.13), .clear, .cyan.opacity(0.05)],
          startPoint: .topLeading, endPoint: .bottomTrailing)
        RadialGradient(
          colors: [.blue.opacity(0.16), .clear],
          center: .topTrailing, startRadius: 0, endRadius: 300)
      }
    }.allowsHitTesting(false)
  }
}

/// Friday's flight path. The landscape is drawn once per size and appearance.
struct FridayHorizon: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.onboardingStatic) private var snapshot
  @ViewState private var airborne = false

  var body: some View {
    ZStack(alignment: .trailing) {
      Canvas { c, size in
        c.scaleBy(x: size.width / 640, y: size.height / 134)
        let rect = CGRect(x: 0, y: 0, width: 640, height: 134)
        func color(_ rgb: UInt32) -> Color { Color(nsColor: NSColor(hex: rgb)) }
        func gradient(_ colors: [UInt32]) -> Gradient { Gradient(colors: colors.map(color)) }
        c.fill(
          Path(rect),
          with: .linearGradient(
            gradient([0x253986, 0x7588EE, 0xF7B5C8, 0xFFDBAC]),
            startPoint: CGPoint(x: 400, y: -20), endPoint: CGPoint(x: 445, y: 133)))
        for i in 0..<45 {
          let r = CGFloat(i % 5 == 0 ? 1.8 : 1)
          let dot = CGRect(
            x: CGFloat(i * 127 % 632), y: CGFloat(i * i * 19 % 73), width: r, height: r)
          c.fill(Path(ellipseIn: dot), with: .color(.white.opacity(0.7)))
        }
        let sun = CGPoint(x: 478, y: 92)
        c.fill(
          Path(rect),
          with: .radialGradient(
            Gradient(colors: [.orange.opacity(0.48), .clear]),
            center: sun, startRadius: 13, endRadius: 112))
        c.fill(
          Path(ellipseIn: CGRect(x: 459, y: 73, width: 38, height: 38)),
          with: .color(color(0xFFF3D9)))
        func ridge(_ points: [CGPoint], _ tint: UInt32) {
          var p = Path()
          p.move(to: CGPoint(x: 0, y: 134))
          for point in points { p.addLine(to: point) }
          p.addLine(to: CGPoint(x: 640, y: 134))
          p.closeSubpath()
          c.fill(p, with: .color(color(tint)))
        }
        ridge(
          [
            .init(x: 0, y: 96), .init(x: 302, y: 104), .init(x: 366, y: 79), .init(x: 389, y: 87),
            .init(x: 416, y: 80), .init(x: 472, y: 105), .init(x: 530, y: 86), .init(x: 563, y: 96),
            .init(x: 640, y: 70),
          ], 0x827BC1)
        ridge(
          [
            .init(x: 0, y: 122), .init(x: 260, y: 86), .init(x: 298, y: 94), .init(x: 333, y: 88),
            .init(x: 389, y: 107), .init(x: 428, y: 100), .init(x: 468, y: 116),
            .init(x: 520, y: 108), .init(x: 578, y: 80), .init(x: 601, y: 87), .init(x: 640, y: 68),
          ], 0x4F579F)
        ridge(
          [
            .init(x: 0, y: 105), .init(x: 282, y: 92), .init(x: 366, y: 118), .init(x: 389, y: 115),
            .init(x: 480, y: 134), .init(x: 550, y: 115), .init(x: 590, y: 109),
            .init(x: 640, y: 91),
          ], 0x303A76)
        c.fill(
          Path(rect),
          with: .linearGradient(
            Gradient(colors: [color(0x16204C), color(0x202F68).opacity(0.92), .clear]),
            startPoint: .zero, endPoint: CGPoint(x: 454, y: 0)))
        var route = Path()
        route.move(to: .init(x: 312, y: 46))
        route.addCurve(
          to: .init(x: 411, y: 47), control1: .init(x: 352, y: 10), control2: .init(x: 396, y: 91))
        route.addCurve(
          to: .init(x: 390, y: 43), control1: .init(x: 427, y: 8), control2: .init(x: 375, y: 20))
        route.addCurve(
          to: .init(x: 541, y: 51), control1: .init(x: 413, y: 76), control2: .init(x: 482, y: 25))
        c.stroke(
          route, with: .color(.white.opacity(0.75)),
          style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 5]))
      }
      Plane().frame(width: 65, height: 65)
        .shadow(color: .black.opacity(0.2), radius: 6, y: 5)
        .padding(.trailing, 36)
        .offset(x: airborne ? 0 : -24, y: airborne ? -19 : -6)
        .onAppear {
          withAnimation(
            reduceMotion || snapshot ? nil : .spring(response: 0.72, dampingFraction: 0.78)
          ) { airborne = true }
        }
    }.accessibilityHidden(true)
  }
}
