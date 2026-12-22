import SwiftUI

/// A folded glider. The mirrored version has its pointing tip at (3, 3)
/// in the overlay's 28 point coordinate space.
public struct Plane: View {
    private let pointer: Bool
    public init(pointer: Bool = false) { self.pointer = pointer }
    public var body: some View {
        Canvas { ctx, size in
            let scale = min(size.width, size.height) / 28
            ctx.scaleBy(x: scale, y: scale)
            if pointer { ctx.translateBy(x: 28, y: 0); ctx.scaleBy(x: -1, y: 1) }
            let nose = CGPoint(x: 25, y: 3), left = CGPoint(x: 2, y: 12)
            let fold = CGPoint(x: 8.6, y: 15.1), tail = CGPoint(x: 10.3, y: 23.8)
            let keel = CGPoint(x: 12.5, y: 17.3), end = CGPoint(x: 20, y: 21.6)
            let edge = Color(red: 0.115, green: 0.11, blue: 0.30)
            func facet(_ points: [CGPoint], _ a: Color, _ b: Color) {
                var p = Path()
                p.addLines(points)
                p.closeSubpath()
                ctx.fill(p, with: .linearGradient(Gradient(colors:[a,b]), startPoint: nose, endPoint: tail))
                ctx.stroke(p, with: .color(edge), style: StrokeStyle(lineWidth: 1.05, lineJoin: .round))
            }
            facet([nose,fold,tail,keel], Color(red:0.62,green:0.58,blue:1), Color(red:0.30,green:0.21,blue:0.79))
            facet([tail,keel,CGPoint(x:16.5,y:19)], .orange, Color(red:1,green:0.44,blue:0.38))
            facet([nose,left,fold], .white, Color(red:0.78,green:0.83,blue:1))
            facet([nose,keel,end], .white, Color(red:0.88,green:0.9,blue:1))
            var rim = Path()
            rim.addLines([nose,left,fold,tail,CGPoint(x:15.7,y:19.2),end])
            rim.closeSubpath()
            ctx.stroke(rim, with: .color(.white.opacity(0.96)), style: StrokeStyle(lineWidth: 0.72, lineJoin: .round))
        }.aspectRatio(1, contentMode: .fit).accessibilityHidden(true)
    }
}

public struct FlyingPlane: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @ViewState private var airborne = false
    public init() {}
    public var body: some View {
        Plane()
            .rotationEffect(.degrees(!reduce && airborne ? 4 : -3))
            .offset(y: !reduce && airborne ? -2 : 1)
            .onAppear {
                if !reduce {
                    withAnimation(.easeInOut(duration: 1.65).repeatForever(autoreverses: true)) { airborne = true }
                }
            }
    }
}
