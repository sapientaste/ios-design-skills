// SmoothMoves: 12 bigger moves for iPhone apps, the ones a finger drives and the ones that carry you between screens.
// Goes next to SmoothKit.swift (it uses its springs). Keep the part above move 13: the moves share it.
// No packages, iOS 17 and later. Free, from Sapientaste (sapientaste.com).
import SwiftUI
import UIKit

// MARK: The four things every good drag has

extension Smooth {
    /// Finger up: a spring that starts with the speed the finger had. Bounce only after a real throw.
    static func release(from: CGFloat, to: CGFloat, speed: CGFloat, bounce: Double = 0) -> Animation {
        let way = to - from
        return .interpolatingSpring(duration: 0.35, bounce: bounce, initialVelocity: abs(way) < 1 ? 0 : max(-40, min(40, Double(speed / way))))
    }
    /// Where a thing would come to rest if you let go now. Choose the stop from this, not from where the finger is.
    static func landing(_ at: CGFloat, _ speed: CGFloat) -> CGFloat { at + speed * 0.18 }
    /// Past the end it gives way less and less. Never a wall.
    static func rubber(_ past: CGFloat, _ size: CGFloat) -> CGFloat { past < 0 ? -rubber(-past, size) : (1 - 1 / (past * 0.55 / size + 1)) * size }
    /// Finger down: 1 to 1, no animation. `first` stops a spring that is still running, at the place where it is on screen.
    static func follow(first: Bool, _ change: () -> Void) {
        var t = Transaction(animation: first ? .linear(duration: 0) : nil); t.disablesAnimations = true
        withTransaction(t, change)
    }
}

/// Knows where a moving view is on screen right now. State only knows where it is going, so a catch in mid-move would jump.
final class SmoothGrip { var x: CGFloat = 0, y: CGFloat = 0, p: CGFloat = 0 }

/// Moves a view and keeps its grip true on every frame. Use it instead of .offset on anything a finger can catch.
struct SmoothFollow: ViewModifier, Animatable {
    var x: CGFloat = 0, y: CGFloat = 0
    let grip: SmoothGrip
    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> { get { .init(x, y) } set { x = newValue.first; y = newValue.second } }
    func body(content: Content) -> some View {
        let _ = (grip.x = x, grip.y = y)
        content.visualEffect { [x, y] c, _ in c.offset(x: x, y: y) }
    }
}

/// A drag that lives in peace with buttons and scrolling. `starts` gets the first direction of the finger and whether the list under it is at its top.
/// `moved` gets how far the finger went, and true on the first call. `ended` gets its speed: zero when the finger rested before it let go.
extension View {
    func smoothDrag(starts: @escaping (_ way: CGSize, _ listAtTop: Bool) -> Bool, moved: @escaping (CGSize, Bool) -> Void, ended: @escaping (CGSize) -> Void) -> some View {
        modifier(SmoothDrag(starts: starts, moved: moved, ended: ended))
    }
}
private struct SmoothDrag: ViewModifier {
    let starts: (CGSize, Bool) -> Bool, moved: (CGSize, Bool) -> Void, ended: (CGSize) -> Void
    func body(content: Content) -> some View {
        if #available(iOS 18, *) { content.gesture(SmoothPan(starts: starts, moved: moved, ended: ended)) }
        else { content.modifier(SmoothDrag17(starts: starts, moved: moved, ended: ended)) }
    }
}
@available(iOS 18, *)
private struct SmoothPan: UIGestureRecognizerRepresentable {
    let starts: (CGSize, Bool) -> Bool, moved: (CGSize, Bool) -> Void, ended: (CGSize) -> Void
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var starts: (CGSize, Bool) -> Bool = { _, _ in true }, last = CGPoint.zero, when = 0.0
        private func list(_ g: UIGestureRecognizer) -> UIScrollView? {
            var v = g.view?.hitTest(g.location(in: g.view), with: nil)
            while let s = v { if let l = s as? UIScrollView, l.contentSize.height > l.bounds.height { return l }; v = s.superview }
            return nil
        }
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let v = (g as? UIPanGestureRecognizer)?.velocity(in: nil) else { return true }
            let l = list(g)
            return starts(CGSize(width: v.x, height: v.y), l.map { $0.contentOffset.y <= -$0.adjustedContentInset.top + 1 } ?? true)
        }
        // The list waits until this drag has said yes or no, so the two never move together.
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldBeRequiredToFailBy o: UIGestureRecognizer) -> Bool { o is UIPanGestureRecognizer && o.view is UIScrollView }
    }
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }
    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let g = UIPanGestureRecognizer(); g.maximumNumberOfTouches = 1; g.delegate = context.coordinator; context.coordinator.starts = starts; return g
    }
    func updateUIGestureRecognizer(_ g: UIPanGestureRecognizer, context: Context) { context.coordinator.starts = starts }
    func handleUIGestureRecognizerAction(_ g: UIPanGestureRecognizer, context: Context) {
        let c = context.coordinator, now = CACurrentMediaTime()
        switch g.state {
        case .began: g.setTranslation(.zero, in: nil); c.last = .zero; c.when = now; moved(.zero, true)
        case .changed:
            let t = g.translation(in: nil)
            if hypot(t.x - c.last.x, t.y - c.last.y) > 1 { c.last = t; c.when = now }
            moved(CGSize(width: t.x, height: t.y), false)
        case .ended: let v = g.velocity(in: nil); ended(now - c.when > 0.09 ? .zero : CGSize(width: v.x, height: v.y))
        case .cancelled, .failed: ended(.zero)
        default: break
        }
    }
}
/// iOS 17: the same drag, but a list under the finger keeps its own scrolling.
private struct SmoothDrag17: ViewModifier {
    let starts: (CGSize, Bool) -> Bool, moved: (CGSize, Bool) -> Void, ended: (CGSize) -> Void
    @State private var from: CGSize?
    @State private var no = false
    @State private var last = CGPoint.zero
    @State private var when = Date.distantPast
    @GestureState private var down = false
    func body(content: Content) -> some View {
        content.gesture(DragGesture(minimumDistance: 10, coordinateSpace: .global)
            .updating($down) { _, s, _ in s = true }
            .onChanged { v in
                if no { return }
                if hypot(v.location.x - last.x, v.location.y - last.y) > 1 { last = v.location; when = v.time }
                if let f = from { moved(CGSize(width: v.translation.width - f.width, height: v.translation.height - f.height), false) }
                else if starts(v.translation, true) { from = v.translation; moved(.zero, true) } else { no = true }
            }
            .onEnded { v in if from != nil { ended(v.time.timeIntervalSince(when) > 0.09 ? .zero : v.velocity) }; from = nil; no = false })
            .onChange(of: down) { _, now in if !now { if from != nil { ended(.zero) }; from = nil; no = false } }   // a call, a second finger: settle
    }
}

/// Remembers where things are, so something can fly to them or grow out of them. Costs nothing while you scroll.
final class SmoothSpots { var at: [AnyHashable: CGRect] = [:] }
private struct SmoothSpotsKey: EnvironmentKey { static let defaultValue = SmoothSpots() }
private struct SmoothLiftedKey: EnvironmentKey { static let defaultValue: AnyHashable? = nil }
extension EnvironmentValues {
    var smoothSpots: SmoothSpots { get { self[SmoothSpotsKey.self] } set { self[SmoothSpotsKey.self] = newValue } }
    fileprivate var smoothLifted: AnyHashable? { get { self[SmoothLiftedKey.self] } set { self[SmoothLiftedKey.self] = newValue } }
}
private struct SmoothSpot: ViewModifier {
    let id: AnyHashable
    @Environment(\.smoothSpots) private var spots
    @Environment(\.smoothLifted) private var lifted
    func body(content: Content) -> some View {
        content.opacity(lifted == id ? 0 : 1).onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { spots.at[id] = $0 }
    }
}
extension View {
    /// Give a tile, a basket or a counter a name, so that 14 · Open and 19 · Fly can find it.
    func smoothSpot(_ id: some Hashable) -> some View { modifier(SmoothSpot(id: AnyHashable(id))) }
}

private struct SmoothScaleKey: EnvironmentKey { static let defaultValue: CGFloat = 1 }
private struct SmoothAwayKey: EnvironmentKey { static let defaultValue: () -> Void = {} }
extension EnvironmentValues {
    var smoothScale: CGFloat { get { self[SmoothScaleKey.self] } set { self[SmoothScaleKey.self] = newValue } }                 // how big the page of move 14 is drawn right now
    var smoothSwipeAway: () -> Void { get { self[SmoothAwayKey.self] } set { self[SmoothAwayKey.self] = newValue } }           // sends the row of move 15 away
}

// MARK: 13 · Sheet. Follows the finger, stops at your heights, can be caught on its way.   ZStack { Screen(); SmoothSheet(isOpen: $open) { … } }
// Use Apple's .sheet first. This one is for a sheet that must live inside your screen (a map, a player).

struct SmoothSheet<Content: View>: View {
    @Binding var isOpen: Bool
    var stops: [CGFloat] = [0.45, 0.9]        // parts of the screen height, small to big
    var fill: Color = Color(.systemBackground), corner: CGFloat = 32, dims = true
    @ViewBuilder var content: Content
    @State private var h: CGFloat = 0          // how much of the sheet is showing
    @State private var from: CGFloat = 0
    @State private var alive = false
    @State private var stop = 0
    @State private var grip = SmoothGrip()
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        GeometryReader { g in
            let H = g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom, tops = stops.map { $0 * H }, top = tops.last ?? H
            ZStack(alignment: .top) {
                if alive {
                    Color.black.opacity(dims ? 0.2 * min(1, h / tops[0]) : 0).allowsHitTesting(dims && isOpen).onTapGesture { isOpen = false }.accessibilityHidden(true)
                    VStack(spacing: 0) {
                        Capsule().fill(.tertiary).frame(width: 36, height: 5).padding(.vertical, 8).accessibilityHidden(true)
                        content.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                    .frame(height: top)
                    .background(alignment: .top) { UnevenRoundedRectangle(topLeadingRadius: corner, topTrailingRadius: corner, style: .continuous).fill(fill).frame(height: top + 200) }   // no gap under it when pulled past the top
                    .opacity(still ? min(1, h / tops[0]) : 1)
                    .contentShape(Rectangle())
                    .modifier(SmoothFollow(y: still ? H - max(h, tops[0]) : H - h, grip: grip))
                    .smoothDrag(starts: { way, atTop in abs(way.height) > abs(way.width) && (way.height > 0 ? atTop : h < top - 1) }) { d, first in
                        if first { from = H - grip.y }
                        let want = from - d.height
                        Smooth.follow(first: first) { h = want > top ? top + Smooth.rubber(want - top, 160) : max(0, want) }
                    } ended: { v in
                        let land = Smooth.landing(h, -v.height)
                        if land < tops[0] * 0.5 { leave(speed: -v.height) }
                        else { let i = tops.indices.min { abs(tops[$0] - land) < abs(tops[$1] - land) } ?? 0; go(tops[i], speed: -v.height); stop = i }
                    }
                    .accessibilityAddTraits(.isModal)
                    .accessibilityAction(.escape) { isOpen = false }
                    .sensoryFeedback(.selection, trigger: stop)
                }
            }
            .frame(width: g.size.width, height: H, alignment: .top)
            .ignoresSafeArea()
            .offset(y: -g.safeAreaInsets.top)
            .onChange(of: isOpen, initial: true) { _, now in
                if now { alive = true; stop = 0; go(tops[0], speed: 0) } else if h > 0 { leave(speed: 0) }
            }
        }
    }
    private func go(_ to: CGFloat, speed: CGFloat) { withAnimation(still ? Smooth.fade : Smooth.release(from: h, to: to, speed: speed)) { h = to } }
    private func leave(speed: CGFloat) {
        withAnimation(still ? Smooth.fade : Smooth.release(from: h, to: 0, speed: speed)) { h = 0 } completion: { if h == 0 { alive = false } }
        isOpen = false
    }
}

// MARK: 14 · Open. The tile itself grows into the page, and goes back into its place. Pull the page down to put it back.
// SmoothOpen(open: $id) { grid of  Cover(x).smoothSpot(x.id)  } page: { id, top in  Cover on top, words below  }
// Cover must be the same view with the same shape in both places (for example both .aspectRatio(1, …)). Inside a NavigationStack on iOS 18: use .navigationTransition(.zoom).
// top is the height of the status bar, for a Close button that sits on the cover. pageCorner: the corner of the phone's own screen; 0 on phones with square corners.
// The page is scaled as a whole. Something in the cover with a fixed size (an icon, a word) must keep it, or it jumps at both ends:
//    @Environment(\.smoothScale) var scale      Image(systemName: "leaf").font(.system(size: 54)).scaleEffect(1 / scale)

struct SmoothOpen<ID: Hashable, Home: View, Page: View>: View {
    @Binding var open: ID?
    var corner: CGFloat = 20, pageCorner: CGFloat = 44, fill: Color = Color(.systemBackground)
    @ViewBuilder var home: Home
    @ViewBuilder var page: (_ id: ID, _ top: CGFloat) -> Page
    @State private var shown: ID?
    @State private var p: CGFloat = 0              // 0 = in the grid, 1 = the page
    @State private var pull = CGSize.zero
    @State private var from = CGSize.zero
    @State private var grip = SmoothGrip()
    @State private var spots = SmoothSpots()
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        home.environment(\.smoothSpots, spots).environment(\.smoothLifted, still ? nil : shown.map(AnyHashable.init))
            .accessibilityHidden(open != nil)
            .overlay {
                GeometryReader { g in
                    let full = CGRect(x: 0, y: 0, width: g.size.width, height: g.size.height + g.safeAreaInsets.top + g.safeAreaInsets.bottom)
                    if let id = shown {
                        ZStack(alignment: .topLeading) {
                            Color.black.opacity(0.2 * p).allowsHitTesting(open != nil)
                            page(id, g.safeAreaInsets.top)
                                .frame(width: full.width, height: full.height, alignment: .top).background(fill)
                                .modifier(SmoothGrow(p: p, dx: pull.width, dy: pull.height, home: still ? nil : spots.at[AnyHashable(id)], full: full, corner: corner, pageCorner: pageCorner, grip: grip))
                                .smoothDrag(starts: { way, atTop in atTop && way.height > abs(way.width) }) { d, first in
                                    if first { from = CGSize(width: grip.x, height: grip.y); let live = grip.p; Smooth.follow(first: true) { p = live; pull = from } }
                                    else { Smooth.follow(first: false) { pull = CGSize(width: from.width + d.width, height: { $0 > 0 ? $0 : Smooth.rubber($0, 80) }(from.height + d.height)) } }
                                } ended: { v in
                                    if Smooth.landing(pull.height, v.height) > 140 && v.height > -100 { close(speed: v.height) }
                                    else { withAnimation(Smooth.release(from: pull.height, to: 0, speed: v.height)) { pull = .zero; p = 1 }; open = id }
                                }
                                .accessibilityAddTraits(.isModal).accessibilityAction(.escape) { open = nil }
                        }
                        .frame(width: full.width, height: full.height).ignoresSafeArea().offset(y: -g.safeAreaInsets.top)
                    }
                }
            }
            .onChange(of: open) { old, now in
                if let now { shown = now; pull = .zero; withAnimation(still ? Smooth.fade : .spring(response: 0.4, dampingFraction: 1)) { p = 1 } }
                else if old != nil, p > 0 { close(speed: 0) }
            }
    }
    private func close(speed: CGFloat) {
        withAnimation(still ? Smooth.fade : .spring(response: 0.36, dampingFraction: 1)) { p = 0 } completion: { if p == 0 { shown = nil } }
        withAnimation(Smooth.release(from: pull.height, to: 0, speed: speed)) { pull = .zero }
        open = nil
    }
}
private struct SmoothGrow: ViewModifier, Animatable {
    var p: CGFloat, dx: CGFloat, dy: CGFloat
    let home: CGRect?, full: CGRect, corner: CGFloat, pageCorner: CGFloat, grip: SmoothGrip
    nonisolated var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {      // p × 100: springs stop a little early, and 0 to 1 would show it as a last jump
        get { .init(p * 100, .init(dx, dy)) } set { p = newValue.first / 100; dx = newValue.second.first; dy = newValue.second.second }
    }
    func body(content: Content) -> some View {
        let _ = (grip.x = dx, grip.y = dy, grip.p = p)
        let r = home ?? full, away = 1 - min(0.18, max(0, dy) / 2200)                                  // pulled down: a little smaller, still under the finger
        let w = (r.width + (full.width - r.width) * p) * away, s = w / full.width
        let x = r.minX + (full.minX - r.minX) * p + full.width * (1 - away) / 2 * p + dx, y = r.minY + (full.minY - r.minY) * p + dy
        let tall = r.height / (r.width / full.width), h = tall + (full.height - tall) * p
        content
            .clipShape(SmoothWindow(height: h, radius: (corner + (pageCorner - corner) * p) / max(s, 0.01)))
            .environment(\.smoothScale, max(s, 0.01))
            .opacity(home == nil ? p : 1)
            .visualEffect { c, _ in c.scaleEffect(s, anchor: .topLeading).offset(x: x, y: y) }
    }
}
private struct SmoothWindow: Shape {
    let height: CGFloat, radius: CGFloat
    func path(in r: CGRect) -> Path { Path(roundedRect: CGRect(x: 0, y: 0, width: r.width, height: height), cornerRadius: radius, style: .continuous) }
}

// MARK: 15 · Swipe. A row that slides under the finger. A bit: the button shows. Far or fast: done, and the list closes the gap.
// In a List use Apple's .swipeActions. This is for cards in a ScrollView.
// A button inside the row can send it away the same way:   @Environment(\.smoothSwipeAway) var away      Button { away() } …   (read it in a view of its own, inside the row)

struct SmoothSwipe<Row: View>: View {
    let title: String, icon: String
    var tint: Color = .red, mark: Color = .white, corner: CGFloat = 16
    let action: () -> Void
    @ViewBuilder var row: Row
    @State private var x: CGFloat = 0
    @State private var from: CGFloat = 0
    @State private var width: CGFloat = 360
    @State private var far = false
    @State private var gone = false
    @State private var grip = SmoothGrip()
    @Environment(\.accessibilityReduceMotion) private var still
    private let rest: CGFloat = 80
    var body: some View {
        row.environment(\.smoothSwipeAway) { go() }.modifier(SmoothFollow(x: x, grip: grip))
            .background(alignment: .trailing) {
                Button { go() } label: {
                    Image(systemName: icon).font(.title3.weight(.semibold)).foregroundStyle(mark)
                        .scaleEffect(far ? 1.2 : min(1, 0.6 - x / rest * 0.4)).animation(Smooth.press, value: far)
                        .frame(width: rest).frame(maxHeight: .infinity).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityHidden(true)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .background(tint, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
                .animation(x < -0.5 ? nil : Smooth.surface) { $0.opacity(x < -0.5 ? 1 : 0) }      // there at once, fades only when the row is back
            }
            .opacity(gone && still ? 0 : 1)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .smoothDrag(starts: { way, _ in abs(way.width) > abs(way.height) && !gone && (way.width < 0 || x < 0) }) { d, first in
                if first { from = grip.x }
                let want = from + d.width
                Smooth.follow(first: first) { x = want > 0 ? Smooth.rubber(want, 40) : want }
                if want < -width * 0.42 { far = true } else if want > -width * 0.36 { far = false }     // two lines, so it can't flicker between them
            } ended: { v in
                let land = Smooth.landing(x, v.width)
                if (far && v.width < 300) || (land < -width * 0.6 && x < -rest / 2) { go(speed: v.width) }
                else { let to: CGFloat = land < -rest / 2 ? -rest : 0; far = false; withAnimation(Smooth.release(from: x, to: to, speed: v.width)) { x = to } }
            }
            .sensoryFeedback(.selection, trigger: far) { _, now in now && !gone }
            .accessibilityAction(named: title) { go() }
    }
    private func go(speed: CGFloat = 0) {
        guard !gone else { return }
        withAnimation(still ? Smooth.fade : Smooth.release(from: x, to: -width, speed: speed)) { gone = true; if !still { x = -width } }
        DispatchQueue.main.asyncAfter(deadline: .now() + (still ? 0.1 : 0.18)) { withAnimation(still ? Smooth.still : Smooth.open) { action() } }   // the gap closes while the row is still leaving
    }
}

// MARK: 16 · Slide. Tap: it glides there. Drag: under the finger. Past the end: the track stretches a little.

struct SmoothSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1
    var step: Double?
    var label = "Value", tint: Color = .accentColor, track: Color = Color(.systemGray5), knob: Color = .white
    @State private var x: CGFloat = 0
    @State private var over: CGFloat = 0
    @State private var from: CGFloat?
    @State private var grip = SmoothGrip()
    @State private var mine = false
    @GestureState private var down = false
    @Environment(\.accessibilityReduceMotion) private var still
    private let ball: CGFloat = 28
    var body: some View {
        GeometryReader { g in
            let way = g.size.width - ball, at = mine ? x : place(value, way)      // read, not copied: a value that changes twice in one frame can't leave it behind
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                    .overlay(alignment: .leading) { Capsule().fill(tint).offset(x: at + ball - g.size.width) }      // the fill slides, it is never resized
                    .clipShape(Capsule())
                    .frame(height: 8).animation(Smooth.press) { $0.scaleEffect(y: down ? 1.5 : 1) }
                    .scaleEffect(x: 1 + abs(over) / g.size.width, anchor: over < 0 ? .trailing : .leading)
                Circle().fill(knob).shadow(color: .black.opacity(0.18), radius: 4, y: 1).frame(width: ball, height: ball)
                    .animation(Smooth.press) { $0.scaleEffect(down ? 1.12 : 1) }.modifier(SmoothFollow(x: at + over, grip: grip))
            }
            .frame(maxHeight: .infinity).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .updating($down) { _, s, _ in s = true }
                .onChanged { v in
                    let first = from == nil
                    if first {
                        Smooth.follow(first: true) { x = grip.x; mine = true }
                        if abs(v.startLocation.x - ball / 2 - grip.x) < 30 { from = grip.x }                         // took the knob
                        else { from = v.startLocation.x - ball / 2; let to = snapped(min(way, max(0, from!)), way); set(to, way); withAnimation(still ? Smooth.still : Smooth.surface) { x = to }; return }
                    }
                    if abs(v.translation.width) < 2 && !first { return }                                                // still only a tap: let it glide
                    let want = from! + v.translation.width, inside = min(way, max(0, want))
                    Smooth.follow(first: first || abs(grip.x - x - over) > 1) { x = inside; over = still ? 0 : Smooth.rubber(want - inside, 24) }
                    set(inside, way)
                }
                .onEnded { _ in end(way) })
            .onChange(of: down) { _, now in if !now, from != nil { end(way) } }
        }
        .frame(height: 44)
        .sensoryFeedback(.selection, trigger: step == nil ? 0 : value)
        .accessibilityRepresentation { if let step { Slider(value: $value, in: range, step: step) { Text(label) } } else { Slider(value: $value, in: range) { Text(label) } } }
    }
    private func place(_ v: Double, _ way: CGFloat) -> CGFloat { way * CGFloat((v - range.lowerBound) / (range.upperBound - range.lowerBound)) }
    private func read(_ x: CGFloat, _ way: CGFloat) -> Double {
        let v = range.lowerBound + Double(x / max(way, 1)) * (range.upperBound - range.lowerBound)
        return step.map { min(range.upperBound, range.lowerBound + ((v - range.lowerBound) / $0).rounded() * $0) } ?? v
    }
    private func snapped(_ x: CGFloat, _ way: CGFloat) -> CGFloat { place(read(x, way), way) }
    private func set(_ x: CGFloat, _ way: CGFloat) { let v = read(x, way); if v != value { value = v } }
    private func end(_ way: CGFloat) {
        from = nil
        withAnimation(still ? Smooth.still : Smooth.surface) { x = snapped(x, way); over = 0 }
        DispatchQueue.main.async { mine = false }
    }
}

// MARK: 17 · Reorder. Hold a row: it lifts. Drag: the others make room. Let go: it lands in the gap.
// Short lists (they fit on the screen). For long ones Apple's List with .onMove scrolls by itself at the edges.

struct SmoothReorder<Item: Identifiable, Row: View>: View {
    @Binding var items: [Item]
    var spacing: CGFloat = 10
    @ViewBuilder var row: (_ item: Item, _ lifted: Bool) -> Row
    @State private var held: Item.ID?
    @State private var up = false
    @State private var dy: CGFloat = 0
    @State private var slot = 0
    @State private var sizes: [Item.ID: CGFloat] = [:]
    @Environment(\.accessibilityReduceMotion) private var still
    private var home: Int { items.firstIndex { $0.id == held } ?? 0 }
    var body: some View {
        VStack(spacing: spacing) {
            ForEach(items) { item in
                let mine = item.id == held
                row(item, mine && up)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sizes[item.id] = $0 }
                    .scaleEffect(mine && up && !still ? 1.03 : 1)
                    .shadow(color: .black.opacity(mine && up ? 0.16 : 0), radius: 16, y: 6)
                    .visualEffect { [move = mine ? dy : room(for: item)] c, _ in c.offset(y: move) }
                    .zIndex(mine ? 1 : 0)
                    .modifier(SmoothHoldDrag(lift: { lift(item) }, moved: drag, ended: drop))
                    .accessibilityAction(named: "Move up") { step(item, -1) }
                    .accessibilityAction(named: "Move down") { step(item, 1) }
            }
        }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: up) { _, now in now }
        .sensoryFeedback(.selection, trigger: slot) { _, _ in up }
    }
    private func tall(_ i: Int) -> CGFloat { (sizes[items[i].id] ?? 0) + spacing }
    /// How far a neighbour steps aside.
    private func room(for item: Item) -> CGFloat {
        guard held != nil, let i = items.firstIndex(where: { $0.id == item.id }) else { return 0 }
        if i > home && i <= slot { return -tall(home) }
        if i < home && i >= slot { return tall(home) }
        return 0
    }
    private func lift(_ item: Item) {
        land()
        held = item.id; slot = home; dy = 0
        withAnimation(Smooth.press) { up = true }
    }
    private func drag(_ d: CGFloat) {
        guard up else { return }
        dy = d
        var to = home, edge: CGFloat = 0                                     // a neighbour moves when half of it is covered
        if d > 0 { while to < items.count - 1, d > edge + tall(to + 1) / 2 { to += 1; edge += tall(to) } }
        else { while to > 0, -d > edge + tall(to - 1) / 2 { to -= 1; edge += tall(to) } }
        if to != slot { withAnimation(still ? Smooth.still : .spring(response: 0.3, dampingFraction: 0.9)) { slot = to } }
    }
    private func drop() {
        guard up else { return }
        let gap = slot > home ? (home + 1...slot).map(tall).reduce(0, +) : slot < home ? -(slot..<home).map(tall).reduce(0, +) : 0
        let who = held
        withAnimation(still ? Smooth.still : Smooth.surface) { dy = gap; up = false } completion: { if held == who, !up { land() } }
    }
    /// The array changes only now, in the same frame the offsets go back to zero: nothing moves on screen.
    private func land() {
        guard held != nil else { return }
        var t = Transaction(animation: .linear(duration: 0)); t.disablesAnimations = true
        withTransaction(t) { let a = home, b = slot; if a != b { items.insert(items.remove(at: a), at: b) }; held = nil; dy = 0; up = false }
    }
    private func step(_ item: Item, _ by: Int) {
        guard let i = items.firstIndex(where: { $0.id == item.id }), items.indices.contains(i + by) else { return }
        withAnimation(still ? Smooth.still : Smooth.surface) { items.swapAt(i, i + by) }
    }
}
private struct SmoothHoldDrag: ViewModifier {
    let lift: () -> Void, moved: (CGFloat) -> Void, ended: () -> Void
    @GestureState private var on = false
    @State private var held = false
    func body(content: Content) -> some View {
        if #available(iOS 18, *) { content.gesture(SmoothPress18(lift: lift, moved: moved, ended: ended)) }
        else {
            content.gesture(LongPressGesture(minimumDuration: 0.3).sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global)).updating($on) { v, s, _ in if case .second(true, _) = v { s = true } }
                .onChanged { v in if case .second(true, let d) = v { if !held { held = true; lift() }; if let d { moved(d.translation.height) } } })
                .onChange(of: on) { _, now in if !now, held { held = false; ended() } }
        }
    }
}
@available(iOS 18, *)
private struct SmoothPress18: UIGestureRecognizerRepresentable {
    let lift: () -> Void, moved: (CGFloat) -> Void, ended: () -> Void
    final class Coordinator { var start: CGFloat = 0 }
    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }
    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer { let g = UILongPressGestureRecognizer(); g.minimumPressDuration = 0.3; return g }
    func handleUIGestureRecognizerAction(_ g: UILongPressGestureRecognizer, context: Context) {
        let y = g.location(in: nil).y
        switch g.state {
        case .began: context.coordinator.start = y; lift()
        case .changed: moved(y - context.coordinator.start)
        case .ended, .cancelled, .failed: ended()
        default: break
        }
    }
}

// MARK: 18 · Menu. The round button itself grows into the panel, and folds back into the button.
// Put it in a corner: .overlay(alignment: .bottomTrailing) { SmoothMenu(isOpen: $open) { rows } .padding(20) }

struct SmoothMenu<Rows: View>: View {
    @Binding var isOpen: Bool
    var icon = "plus", label = "Add", width: CGFloat = 250, size: CGFloat = 56, corner: CGFloat = 28
    var fill: Color = .primary, mark: Color = Color(.systemBackground)
    @ViewBuilder var rows: Rows
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let shape = SmoothCorner(p: isOpen ? 1 : 0, size: size, corner: corner)
        VStack(alignment: .leading, spacing: 0) { rows }
            .foregroundStyle(mark)
            .frame(width: width, alignment: .leading)
            .padding(.vertical, 8).padding(.bottom, size - 8)
            .scaleEffect(isOpen || still ? 1 : size / width, anchor: .bottomTrailing)           // the rows grow with the panel, so its edge never cuts a word
            .animation(still ? Smooth.still : .spring(response: 0.34, dampingFraction: 0.86), value: isOpen)
            .opacity(isOpen ? 1 : 0).animation(isOpen ? .easeOut(duration: 0.2).delay(0.06) : .easeOut(duration: 0.08), value: isOpen)
            .allowsHitTesting(isOpen).accessibilityHidden(!isOpen)
            .overlay(alignment: .bottomTrailing) {
                Button { isOpen.toggle() } label: {
                    Image(systemName: icon).font(.title2.weight(.semibold)).foregroundStyle(mark).rotationEffect(.degrees(isOpen ? 45 : 0))
                        .frame(width: size, height: size).contentShape(Circle())
                }
                .buttonStyle(.smooth).accessibilityLabel(isOpen ? "Close" : label)
            }
            .clipShape(shape)
            .background { shape.fill(fill).shadow(color: .black.opacity(0.16), radius: 14, y: 6) }
            .contentShape(shape)
            .animation(still ? Smooth.still : .spring(response: 0.34, dampingFraction: 0.86), value: isOpen)
            .accessibilityAction(.escape) { isOpen = false }
    }
}
private struct SmoothCorner: Shape {
    var p: CGFloat
    let size: CGFloat, corner: CGFloat
    var animatableData: CGFloat { get { p * 100 } set { p = newValue / 100 } }
    func path(in r: CGRect) -> Path {
        let w = size + (r.width - size) * p, h = size + (r.height - size) * p
        return Path(roundedRect: CGRect(x: r.maxX - w, y: r.maxY - h, width: w, height: h), cornerRadius: min(size / 2 + (corner - size / 2) * min(max(p, 0), 1), w / 2, h / 2), style: .continuous)
    }
}

// MARK: 19 · Fly. The thing you added travels on a curve to where it now lives. THEN the number changes.
// @State var fly = SmoothFlyer()   screen.smoothFlights(fly) { id in Thumb(id) }   fly.go(item.id, to: "basket") { count += 1 }
// Both places need a name: Thumb(x).smoothSpot(x.id)   BasketIcon().smoothSpot("basket")

@Observable final class SmoothFlyer {
    struct Flight: Identifiable { let id = UUID(); let what: AnyHashable, to: AnyHashable, landed: () -> Void }
    fileprivate(set) var flights: [Flight] = []
    func go(_ what: some Hashable, to: some Hashable, landed: @escaping () -> Void) { flights.append(.init(what: AnyHashable(what), to: AnyHashable(to), landed: landed)) }
}
private struct SmoothFlights<Thing: View>: ViewModifier {
    let flyer: SmoothFlyer
    let thing: (AnyHashable) -> Thing
    @State private var spots = SmoothSpots()
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content.environment(\.smoothSpots, spots).overlay {
            GeometryReader { g in
                let o = g.frame(in: .global).origin
                ForEach(flyer.flights) { f in
                    if let a = spots.at[f.what], let b = spots.at[f.to] {
                        SmoothFlying(from: a.offsetBy(dx: -o.x, dy: -o.y), to: b.offsetBy(dx: -o.x, dy: -o.y), still: still, thing: thing(f.what), landed: f.landed) { flyer.flights.removeAll { $0.id == f.id } }
                    } else { Color.clear.onAppear { flyer.flights.removeAll { $0.id == f.id }; f.landed() } }
                }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}
private struct SmoothFlying<Thing: View>: View {
    let from: CGRect, to: CGRect, still: Bool, thing: Thing, landed: () -> Void, gone: () -> Void
    @State private var t: CGFloat = 0
    var body: some View {
        thing.frame(width: from.width, height: from.height).modifier(SmoothArc(t: t, from: from, to: to))
            .opacity(still ? 0 : 1)
            .onAppear {
                if still { landed(); gone(); return }
                withAnimation(.timingCurve(0.4, 0, 0.3, 1, duration: 0.55)) { t = 1 } completion: { gone() }
                Task { try? await Task.sleep(for: .seconds(0.4)); landed() }                                       // it touches here, the last frames only settle
            }
    }
}
private struct SmoothArc: ViewModifier, Animatable {
    var t: CGFloat
    let from: CGRect, to: CGRect
    nonisolated var animatableData: CGFloat { get { t * 100 } set { t = newValue / 100 } }
    func body(content: Content) -> some View {
        let lift = min(120, 40 + hypot(to.midX - from.midX, to.midY - from.midY) * 0.18, max(16, from.minY + (to.midY - from.midY) / 2 - 50)), end = max(0.2, min(1, max(to.width, 24) / from.width))
        let x = from.minX + (to.midX - from.midX) * t, y = from.minY + (to.midY - from.midY) * t - lift * 4 * t * (1 - t)
        let s = 1 + (end - 1) * t + 0.08 * 4 * t * (1 - t)
        content.opacity(t > 0.9 ? Double((1 - t) * 10) : 1).visualEffect { c, _ in c.scaleEffect(s).offset(x: x, y: y) }
    }
}
extension View {
    func smoothFlights(_ flyer: SmoothFlyer, @ViewBuilder thing: @escaping (AnyHashable) -> some View) -> some View { modifier(SmoothFlights(flyer: flyer, thing: thing)) }
}

// MARK: 20 · Rearrange. The same cards as a pile, a list or a grid. Nothing is replaced, every card walks to its new place.
// SmoothArrange(shape: .pile) { ForEach(cards) { Card($0) } }   withAnimation(Smooth.open) { shape = .grid }

struct SmoothArrange: Layout {
    enum Look: Equatable { case pile, list, grid }
    var shape: Look
    var spacing: CGFloat = 12, peek: CGFloat = 14, card: CGFloat = 1.2        // card = width / height in the pile and the grid
    var row: CGFloat = 84                                                      // height of a row in the list
    private func frames(_ width: CGFloat, _ n: Int) -> [CGRect] {
        (0..<n).map { i in
            switch shape {
            case .pile: let back = CGFloat(min(i, 2)), w = width - back * 28; return CGRect(x: back * 14, y: (2 - back) * peek, width: w, height: width / card - back * 28 / card + 0)
            case .list: return CGRect(x: 0, y: CGFloat(i) * (row + spacing), width: width, height: row)
            case .grid: let w = (width - spacing) / 2, h = w / card; return CGRect(x: CGFloat(i % 2) * (w + spacing), y: CGFloat(i / 2) * (h + spacing), width: w, height: h)
            }
        }
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: w, height: frames(w, subviews.count).map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (f, v) in zip(frames(b.width, subviews.count), subviews) { v.place(at: CGPoint(x: b.minX + f.minX, y: b.minY + f.minY), proposal: ProposedViewSize(f.size)) }
    }
}

// MARK: 21 · Hold. For things you can't take back: it fills while the finger is down, and runs back fast when you let go.

struct SmoothHold: View {
    let title: String
    var tint: Color = .red, mark: Color = .white, seconds = 1.0
    let action: () -> Void
    @State private var down = false
    @State private var done = 0
    var body: some View {
        GeometryReader { g in
            ZStack {
                Text(title).foregroundStyle(tint).frame(maxWidth: .infinity, maxHeight: .infinity).background(tint.opacity(0.14))
                Text(title).foregroundStyle(mark).frame(maxWidth: .infinity, maxHeight: .infinity).background(tint)
                    .mask { Rectangle().visualEffect { [down] c, p in c.offset(x: down ? 0 : -p.size.width) } }      // the words change colour exactly at the edge
                    .accessibilityHidden(true)
            }
            .font(.body.weight(.semibold))
        }
        .frame(height: 54).clipShape(Capsule()).contentShape(Capsule())
        .animation(Smooth.press) { $0.scaleEffect(down ? 0.97 : 1) }                       // only the press. `.animation(_, value: down)` here would take over the fill inside too
        .onLongPressGesture(minimumDuration: seconds, maximumDistance: 44) { done += 1; action(); withAnimation(Smooth.fade) { down = false } } onPressingChanged: { now in
            withAnimation(now ? .linear(duration: seconds) : .easeOut(duration: 0.2)) { down = now }                  // time is the one thing that runs at an even speed
        }
        .sensoryFeedback(.success, trigger: done)
        .accessibilityElement().accessibilityLabel(title).accessibilityAddTraits(.isButton).accessibilityAction { action() }
    }
}

// MARK: 22 · Stretch. The picture on top grows when you pull and falls behind when you scroll. It follows the scroll, never a clock.
// Put it on the first thing in a ScrollView, and give what comes below it a solid .background: it slides over the picture.

extension View {
    func smoothStretch() -> some View { modifier(SmoothStretch()) }
}
struct SmoothStretch: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content.visualEffect { [still] c, g in
            let y = g.frame(in: .scrollView).minY, h = max(g.size.height, 1)
            return c.scaleEffect(1 + max(0, y) / h, anchor: .bottom).offset(y: y < 0 && !still ? -y * 0.35 : 0)
        }
    }
}

// MARK: 23 · Photo. One picture becomes the next with no dark dip in the middle.   SmoothPhoto(id: page) { Image(…) }

struct SmoothPhoto<ID: Hashable, Photo: View>: View {
    let id: ID
    @ViewBuilder var photo: Photo
    var body: some View {
        ZStack { photo.compositingGroup().blendMode(.plusLighter).id(id).transition(.opacity) }
            .compositingGroup()
            .animation(.linear(duration: 0.3), value: id)          // linear here on purpose: old and new must always add up to one
    }
}

// MARK: 24 · Carousel. Cards that stop in the middle; the next one waits a little smaller; the dot stretches to the page.

struct SmoothCarousel<Item: Identifiable, Card: View>: View {
    let items: [Item]
    @Binding var current: Item.ID?
    var side: CGFloat = 32, tint: Color = .primary
    @ViewBuilder var card: (Item) -> Card
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        VStack(spacing: 16) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: 12) {
                    ForEach(items) { item in
                        card(item).containerRelativeFrame(.horizontal)
                            .scrollTransition(.interactive, axis: .horizontal) { [still] c, phase in c.scaleEffect(phase.isIdentity || still ? 1 : 0.93) }
                    }
                }
                .scrollTargetLayout()
            }
            .contentMargins(.horizontal, side, for: .scrollContent).scrollTargetBehavior(.viewAligned).scrollPosition(id: $current)
            .scrollIndicators(.hidden).scrollClipDisabled().fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                ForEach(items) { item in
                    let on = item.id == (current ?? items.first?.id)
                    Capsule().fill(tint).opacity(on ? 1 : 0.2).frame(width: on ? 22 : 7, height: 7)
                }
            }
            .animation(still ? Smooth.fade : Smooth.object, value: current).accessibilityHidden(true)
        }
        .sensoryFeedback(.selection, trigger: current) { old, _ in old != nil }
    }
}
