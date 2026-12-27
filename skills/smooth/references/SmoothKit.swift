// SmoothKit: 12 moments that make an iPhone app feel right. One file, no packages, iOS 17 and later.
// Free, from Sapientaste (sapientaste.com). Copy it in, use what you need, delete the rest.
import SwiftUI

// MARK: The only timings an app needs

enum Smooth {
    /// Sheets, pages, panels, anything big: arrives and stops, no bounce.
    static let surface = Animation.spring(response: 0.35, dampingFraction: 1)
    /// Things that sit on a surface: a pill, a card, a tick. A little life at the end.
    static let object = Animation.spring(response: 0.42, dampingFraction: 0.8)
    /// A card that opens and everything it pushes. One spring for all, so nothing overlaps.
    static let open = Animation.spring(response: 0.4, dampingFraction: 0.86)
    /// Finger down, finger up.
    static let press = Animation.spring(response: 0.22, dampingFraction: 0.9)
    /// Old words out, and every fade when Reduce Motion is on.
    static let fade = Animation.easeOut(duration: 0.18)
    /// Reduce Motion, for anything that changes place or size: it is simply there, and its words fade.
    static let still = Animation.linear(duration: 0.01)
}

/// Words that change in the same place: old ones out first, then the new ones. Never two texts on top of each other.
/// ZStack { Text(title).id(title).transition(.smoothWords) }   inside a withAnimation. Without the ZStack old and new stand one below the other for a moment.
extension AnyTransition {
    static var smoothWords: AnyTransition { .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.18).delay(0.08)), removal: .opacity.animation(.easeOut(duration: 0.08))) }
}

// MARK: 1 · Press. Every button answers while the finger is down.   Button("Save") { }.buttonStyle(.smooth)
// A button style takes away the blue (or red) iOS gave the words. They had it before → add .foregroundStyle(.tint) or .red to the label.

struct SmoothPress: ButtonStyle {
    var scale: CGFloat = 0.97
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(Smooth.press, value: configuration.isPressed)
    }
}
extension ButtonStyle where Self == SmoothPress { static var smooth: SmoothPress { SmoothPress() } }

// MARK: 2 · Choose. The pill travels to the new choice; it is never switched off here and on there.

struct SmoothSegments<ID: Hashable>: View {
    let options: [(id: ID, title: String)]
    @Binding var selection: ID
    var tint: Color = .primary
    @Namespace private var pill
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.id) { o in
                Button { withAnimation(still ? Smooth.still : Smooth.object) { selection = o.id } } label: {
                    Text(o.title).font(.subheadline.weight(.medium))
                        .foregroundStyle(selection == o.id ? AnyShapeStyle(.background) : AnyShapeStyle(.primary))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .matchedGeometryEffect(id: o.id, in: pill)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == o.id ? .isSelected : [])
            }
        }
        .background { Capsule().fill(tint).matchedGeometryEffect(id: selection, in: pill, isSource: false) }   // one pill that moves, never two that cross-fade
        .padding(4)
        .background(Capsule().fill(.quaternary.opacity(0.5)))
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: 3 · Done. The circle fills, the tick is drawn by a hand, one tap in the finger.

struct SmoothCheck: View {
    let done: Bool
    var tint: Color = .green, mark: Color = .white, ring: Color = .secondary, ringWidth: CGFloat = 1.75, size: CGFloat = 28
    var haptic = true        // false when the app already gives one
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        ZStack {
            Circle().strokeBorder(ring, lineWidth: ringWidth).opacity(done ? 0 : 1)
            Circle().fill(tint).scaleEffect(done || still ? 1 : 0.8).opacity(done ? 1 : 0)
            Tick().trim(from: 0, to: done ? 1 : 0)
                .stroke(mark, style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round, lineJoin: .round))
                .padding(size * 0.29)
                .animation(still ? nil : .easeOut(duration: done ? 0.22 : 0.08).delay(done ? 0.06 : 0), value: done)
        }
        .frame(width: size, height: size)
        .animation(still ? Smooth.fade : Smooth.object, value: done)
        .sensoryFeedback(.success, trigger: done) { _, now in now && haptic }
        .accessibilityElement().accessibilityLabel(done ? "Done" : "Not done")
    }
    private struct Tick: Shape {
        func path(in r: CGRect) -> Path { Path { p in
            p.move(to: CGPoint(x: r.minX, y: r.midY + r.height * 0.08)); p.addLine(to: CGPoint(x: r.minX + r.width * 0.36, y: r.maxY - r.height * 0.1)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.12)) } }
    }
}

// MARK: 4 · Count. Only the digits that change roll, and in the direction the number went.

struct SmoothNumber: View {
    let value: Double
    var format: FloatingPointFormatStyle<Double> = .number
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        Text(value, format: format).monospacedDigit()
            .contentTransition(still ? .identity : .numericText(value: value))   // a fade would lay old digits over new ones
            .animation(still ? nil : Smooth.surface, value: value)
    }
}

// MARK: 5 · Open in place. The card grows, the list makes room, the words come in while it is still moving.

struct SmoothCard<Head: View, More: View>: View {
    @Binding var isOpen: Bool
    @ViewBuilder var head: Head
    @ViewBuilder var more: More
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(still ? Smooth.still : Smooth.open) { isOpen.toggle() } } label: {
                HStack { head; Spacer(minLength: 12)
                    Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(.secondary).rotationEffect(.degrees(isOpen ? 180 : 0)) }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isOpen ? "Open" : "Closed")
            if isOpen {
                more.padding(.top, 12)
                    .transition(.asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.2).delay(0.06)), removal: .opacity.animation(.easeOut(duration: 0.09))))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .clipped()          // the words are uncovered by the card, never seen outside it
        .geometryGroup()    // the inside moves with the card, not on its own
    }
}

// MARK: 6 · Arrive. A list comes in as one wave, over before anyone waits for it.   row.smoothArrive(index)

private struct SmoothArrive: ViewModifier {
    let index: Int
    @State private var here = false
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content.opacity(here ? 1 : 0).offset(y: here || still ? 0 : 14)
            .onAppear { withAnimation((still ? Smooth.fade : Smooth.surface).delay(Double(min(index, 6)) * 0.03)) { here = true } }
    }
}
extension View { func smoothArrive(_ index: Int) -> some View { modifier(SmoothArrive(index: index)) } }

// MARK: 7 · Swap. The next step comes from the side it lives on, a short way; back is the same way back.

struct SmoothSwap<Page: Hashable, Content: View>: View {
    let page: Page
    var forward = true
    @ViewBuilder var content: (Page) -> Content
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        ZStack {
            content(page).id(page)
                .transition(still ? .smoothWords : .asymmetric(
                    insertion: .offset(x: forward ? 28 : -28).combined(with: .opacity.animation(.easeOut(duration: 0.2).delay(0.07))),
                    removal: .opacity.animation(.easeOut(duration: 0.08))))
        }
        .animation(still ? Smooth.fade : Smooth.surface, value: page)
    }
}

// MARK: 8 · Send. The button itself becomes the wait, then the answer.   Uses move 9. It stays on .done until you set .ready again (about 1.2 s).

enum SmoothSendState: Equatable { case ready, working, done, failed }

struct SmoothSendButton: View {
    let title: String
    let state: SmoothSendState
    var tint: Color = .blue, label: Color = .white, height: CGFloat = 54, font: Font = .body.weight(.semibold)
    var again = "Try again"
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    private var round: Bool { state == .working || state == .done }
    var body: some View {
        Button(action: action) {
            Capsule().fill(tint)
                .frame(maxWidth: round ? height : .infinity).frame(height: height)
                .overlay { face.fixedSize().font(font).foregroundStyle(label) }
                .geometryGroup()     // the spinner is born in the middle of the shrinking button, not at its old edge
                .contentShape(Capsule())
        }
        .buttonStyle(.smooth)
        .disabled(round)
        .frame(maxWidth: .infinity)
        .smoothShake(state == .failed)
        .animation(still ? Smooth.still : Smooth.open, value: state)
        .sensoryFeedback(trigger: state) { _, now in now == .done ? .success : now == .failed ? .error : nil }
        .accessibilityLabel(state == .working ? "\(title), working" : state == .done ? "Done" : state == .failed ? again : title)
    }
    @ViewBuilder private var face: some View {
        ZStack {
            switch state {
            case .ready: Text(title).transition(.smoothWords)
            case .failed: Text(again).transition(.smoothWords)
            case .working: ProgressView().tint(label).transition(.smoothWords)
            case .done: Image(systemName: "checkmark").font(.title3.weight(.bold)).transition(still ? .opacity : .scale(scale: 0.7).combined(with: .opacity))
            }
        }
    }
}

// MARK: 9 · No. Three small swings, a third of a second. Say what went wrong in words next to it.   field.smoothShake(isWrong)

private struct SmoothShake: ViewModifier {
    let wrong: Bool
    @State private var times = 0
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(0), trigger: times) { v, x in v.visualEffect { c, _ in c.offset(x: x) } } keyframes: { _ in
            KeyframeTrack { CubicKeyframe(-6, duration: 0.06); CubicKeyframe(6, duration: 0.09); CubicKeyframe(-3, duration: 0.09); CubicKeyframe(0, duration: 0.09) }
        }
        .onChange(of: wrong) { _, now in if now && !still { times += 1 } }
    }
}
extension View { func smoothShake(_ wrong: Bool) -> some View { modifier(SmoothShake(wrong: wrong)) } }

// MARK: 10 · Wait. First load: nothing for 0.3 s, then grey shapes in the size of what is coming. Loading again: what is there stays, a little paler.

struct SmoothWait<Real: View, Shape: View>: View {
    let loading: Bool
    @ViewBuilder var real: Real
    @ViewBuilder var shape: Shape
    @State private var seen = false      // real content has been on screen: never blank it again
    @State private var late = false
    @State private var dim = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        ZStack(alignment: .topLeading) {
            if !loading || seen { real.opacity(loading && late ? 0.45 : 1).transition(.opacity).onAppear { seen = true } }
            if loading && late && !seen {
                shape.opacity(dim ? 0.55 : 1).transition(.opacity).accessibilityLabel("Loading")
                    .onAppear { if !still { withAnimation(.easeInOut(duration: 0.9).repeatForever()) { dim = true } } }
                    .onDisappear { dim = false }
            }
        }
        .animation(Smooth.fade, value: loading)
        .animation(Smooth.fade, value: late)
        .task(id: loading) { late = false; guard loading else { return }; try? await Task.sleep(for: .seconds(0.3)); if !Task.isCancelled { late = true } }
    }
}

// MARK: 11 · Throw. The card stays under the finger, keeps the speed it was thrown with, and always has a button that does the same.

struct SmoothThrow<Content: View>: View {
    var away: (_ toRight: Bool) -> Void
    @ViewBuilder var content: Content
    @State private var x: CGFloat = 0
    @State private var grabbed: CGFloat?
    @State private var gone = false
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        content
            .offset(x: x).rotationEffect(.degrees(still ? 0 : Double(x) / 24), anchor: .bottom)
            .opacity(gone && still ? 0 : 1)
            .gesture(DragGesture(minimumDistance: 8)
                .onChanged { v in guard !gone else { return }; if grabbed == nil { grabbed = x - v.translation.width }; x = (grabbed ?? 0) + v.translation.width }
                .onEnded { v in
                    grabbed = nil; let speed = v.velocity.width, landing = x + speed * 0.15
                    if abs(landing) > 130 && landing * x > 0 { leave(landing > 0, speed) }
                    else { withAnimation(.interpolatingSpring(duration: 0.4, bounce: 0.15, initialVelocity: x == 0 ? 0 : -speed / x)) { x = 0 } }
                })
            .accessibilityAction(named: "Accept") { leave(true, 0) }
            .accessibilityAction(named: "Dismiss") { leave(false, 0) }
            .sensoryFeedback(.impact(weight: .light), trigger: gone) { _, now in now }
    }
    private func leave(_ right: Bool, _ speed: CGFloat) {
        guard !gone else { return }
        let end: CGFloat = right ? 520 : -520, left = end - x
        withAnimation(still ? Smooth.fade : .interpolatingSpring(duration: 0.4, bounce: 0, initialVelocity: speed / left)) { gone = true; if !still { x = end } } completion: { away(right) }
    }
}

// MARK: 12 · Undo. Slides up from where the thumb is, leaves by itself, can be pushed away.   .smoothToast($message) { undo() }

private struct SmoothToast: ViewModifier {
    @Binding var message: String?
    let fill: Color, ink: Color
    let undo: (() -> Void)?
    @Environment(\.accessibilityReduceMotion) private var still
    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let m = message {
                HStack(spacing: 16) {
                    Text(m).font(.subheadline.weight(.medium))
                    if let undo { Button("Undo") { undo(); message = nil }.font(.subheadline.weight(.semibold)).frame(minHeight: 44) }
                }
                .padding(.horizontal, 20).frame(minHeight: 50)
                .foregroundStyle(ink).tint(ink)
                .background(fill, in: Capsule())
                .padding(.bottom, 12).padding(.horizontal, 16)
                .gesture(DragGesture().onEnded { if $0.translation.height > 10 { message = nil } })
                .transition(still ? .opacity : .asymmetric(insertion: .move(edge: .bottom).combined(with: .opacity), removal: .offset(y: 24).combined(with: .opacity)))
                .task(id: m) { try? await Task.sleep(for: .seconds(4)); if !Task.isCancelled { message = nil } }
            }
        }
        .animation(still ? Smooth.fade : Smooth.surface, value: message)
    }
}
extension View { func smoothToast(_ message: Binding<String?>, fill: Color = Color(white: 0.13), ink: Color = .white, undo: (() -> Void)? = nil) -> some View { modifier(SmoothToast(message: message, fill: fill, ink: ink, undo: undo)) } }
