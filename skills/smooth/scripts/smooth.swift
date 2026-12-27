// Smooth · checks how an app moves. Two modes, no network, nothing to install.
//   smooth code <folder> [--json]          reads the source: 15 habits that make motion feel cheap
//   smooth film <video.mov> <out folder>   reads a recording: starts, length, pauses, jumps + a film strip
import AVFoundation
import AppKit

// MARK: code

struct Hit { let file: String; let line: Int; let text: String }
struct Finding { let id: Int; let name: String; let why: String; let fix: String; var hits: [Hit] }

func rx(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: [.anchorsMatchLines]) }

struct Source {
    let path: String, text: String, ns: NSString, isSwift: Bool
    private let starts: [Int]
    init?(_ url: URL, root: String) {
        guard let raw = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        isSwift = url.pathExtension == "swift"
        // blank the comments, keep every character position
        let m = NSMutableString(string: raw)
        for r in rx("(?<!:)//[^\\n]*|/\\*[\\s\\S]*?\\*/").matches(in: raw, range: NSRange(location: 0, length: m.length)).reversed() {
            let old = m.substring(with: r.range)
            m.replaceCharacters(in: r.range, with: String(old.utf16.map { $0 == 10 ? "\n" : " " }))
        }
        text = m as String; ns = m
        let full = url.resolvingSymlinksInPath().path
        path = full.hasPrefix(root + "/") ? String(full.dropFirst(root.count + 1)) : full
        var s = [0]; for i in 0..<m.length where m.character(at: i) == 10 { s.append(i + 1) }
        starts = s
    }
    func line(_ at: Int) -> Int { var a = 0, b = starts.count; while b - a > 1 { let c = (a + b) / 2; if starts[c] <= at { a = c } else { b = c } }; return a + 1 }
    func hit(_ at: Int) -> Hit {
        let r = ns.lineRange(for: NSRange(location: at, length: 0))
        return Hit(file: path, line: line(at), text: String(ns.substring(with: r).trimmingCharacters(in: .whitespacesAndNewlines).prefix(90)))
    }
    func all(_ p: String) -> [NSTextCheckingResult] { rx(p).matches(in: text, range: NSRange(location: 0, length: ns.length)) }
    func number(_ m: NSTextCheckingResult, _ g: Int = 1) -> Double? { m.range(at: g).location == NSNotFound ? nil : Double(ns.substring(with: m.range(at: g))) }
    /// the text around a position, for "is this inside …" questions
    func near(_ at: Int, before: Int, after: Int) -> String {
        let a = max(0, at - before), b = min(ns.length, at + after); return ns.substring(with: NSRange(location: a, length: b - a))
    }
    /// everything inside the brackets that open at or after `at`
    func brackets(_ at: Int, limit: Int = 600) -> String {
        var i = at, depth = 0; let end = min(ns.length, at + limit)
        while i < end { let c = ns.character(at: i); if c == 40 { depth += 1 } else if c == 41 { depth -= 1; if depth == 0 { return ns.substring(with: NSRange(location: at, length: i - at + 1)) } }; i += 1 }
        return ns.substring(with: NSRange(location: at, length: end - at))
    }
}

func scan(_ folder: String) -> (files: Int, moves: Int, findings: [Finding]) {
    let root = URL(fileURLWithPath: folder).resolvingSymlinksInPath().path
    let skip: Set<String> = ["node_modules", "Pods", ".build", "build", "DerivedData", ".git", "dist", ".expo", "Carthage", "vendor", ".claude", ".agents"]
    var src: [Source] = []
    if let e = FileManager.default.enumerator(at: URL(fileURLWithPath: root), includingPropertiesForKeys: nil) {
        for case let u as URL in e {
            if skip.contains(u.lastPathComponent) || u.hasDirectoryPath && u.lastPathComponent.lowercased().range(of: "^(backup|before|old|archive)", options: .regularExpression) != nil { e.skipDescendants(); continue }
            guard ["swift", "tsx", "jsx", "ts", "js"].contains(u.pathExtension), !u.lastPathComponent.contains("Tests"), !u.lastPathComponent.contains(".test."), !u.lastPathComponent.contains(".config.") else { continue }
            if let s = Source(u, root: root) { src.append(s) }
        }
    }
    var f: [Int: Finding] = [:]
    func add(_ id: Int, _ name: String, _ why: String, _ fix: String, _ h: Hit) { if f[id] == nil { f[id] = Finding(id: id, name: name, why: why, fix: fix, hits: []) }; f[id]!.hits.append(h) }
    var moves = 0, reduce = false, haptics = false, feels = Set<String>(), feelHits: [Hit] = [], firstMove: Hit?, touches = 0
    let endless = "repeatForever|withRepeat|Animated\\.loop|repeatCount"

    for s in src {
        if s.text.range(of: "accessibilityReduceMotion|isReduceMotionEnabled|useReducedMotion|ReduceMotion\\.", options: .regularExpression) != nil { reduce = true }
        if s.text.range(of: "sensoryFeedback|FeedbackGenerator|CHHapticEngine|expo-haptics|Haptics\\.", options: .regularExpression) != nil { haptics = true }
        touches += s.all(s.isSwift ? "\\bButton\\b|onTapGesture" : "<Pressable|<Touchable|<Button").count
        let m = s.all("withAnimation|\\.animation\\(|withSpring|withTiming|Animated\\.(spring|timing)|\\.transition\\(|keyframeAnimator|phaseAnimator|UIView\\.animate")
        moves += m.count; if firstMove == nil, let a = m.first { firstMove = s.hit(a.range.location) }

        if s.path.range(of: "Smooth(Kit|Moves)\\.(swift|tsx)$", options: .regularExpression) != nil { continue }      // the skill's own files: tested by hand and film
        // 1 slow
        for m in s.all(s.isSwift ? "\\.(?:easeInOut|easeIn|easeOut|linear|smooth|snappy|bouncy|timingCurve|spring)\\([^()\\n]*?(?:duration|response): *([0-9.]+)" : "duration: *([0-9.]+)") {
            guard var d = s.number(m) else { continue }; if !s.isSwift { d /= 1000 }
            if d > 0.55, d < 20, s.near(m.range.location, before: 160, after: 160).range(of: endless, options: .regularExpression) == nil {
                add(1, "Too slow", "a move the person waits for is over by 0.45 s", "0.35 s for sheets and pages, 0.2 s for small changes. Keep it longer only for a rare moment (first launch, a goal reached).", s.hit(m.range.location)) }
            if d <= 20 { let t = s.ns.substring(with: m.range); if feels.insert(t).inserted { feelHits.append(s.hit(m.range.location)) } }
        }
        // 2 robot
        for m in s.all("\\.linear\\b(?!\\(duration: *0?\\.0)|Easing\\.linear") where s.near(m.range.location, before: 160, after: 160).range(of: endless + "|otation|rogress|shimmer|TimelineView|marquee|velocity", options: .regularExpression) == nil {
            add(2, "Moves like a robot", "constant speed: nothing real starts and stops like that", "use a spring: .spring(response: 0.35, dampingFraction: 1)", s.hit(m.range.location)) }
        // 3 from nothing
        for m in s.all("scaleEffect\\([^()\\n]*\\? *(?:1(?:\\.0)? *: *0(?:\\.0+)?|0(?:\\.0+)? *: *1(?:\\.0)?) *[,)]|\\.transition\\(\\.scale\\)|\\.scale\\(scale: *0(?:\\.0+)?\\)|scale: *(?:useSharedValue|new Animated\\.Value)\\(0\\)") {
            add(3, "Grows from nothing", "things don't appear out of a dot", "start at 0.92 with a fade: .scale(scale: 0.92).combined(with: .opacity)", s.hit(m.range.location)) }
        // 4 timers
        for m in s.all("asyncAfter\\(|Task\\.sleep\\(|setTimeout\\(") where s.near(m.range.location, before: 0, after: 200).range(of: "withAnimation|withSpring|withTiming|Animated\\.(spring|timing|parallel|sequence)", options: .regularExpression) != nil && !s.near(m.range.location, before: 200, after: 0).contains("oading") {
            add(4, "Held together by timers", "a second tap while it waits breaks it, and the person sees a pause", "start everything on the tap; use .delay() on the animation if one part must follow", s.hit(m.range.location)) }
        // 5 waterfall
        for m in s.all("\\.delay\\((?:[0-9.]+ *\\+ *)?(?:Double|CGFloat|TimeInterval)?\\(?[^()\\n]*\\)? *\\* *([0-9.]+)|withDelay\\([^,\\n]*\\* *([0-9.]+)|delay: *[a-zA-Z.]+ *\\* *([0-9.]+)") {
            guard var d = s.number(m, 1) ?? s.number(m, 2) ?? s.number(m, 3) else { continue }; if d > 1.5 { d /= 1000 }
            if d > 0.05 || d > 0.02 && s.near(m.range.location, before: 0, after: 120).contains("min(") == false && s.near(m.range.location, before: 80, after: 80).contains("min(") == false {
                add(5, "Waterfall list", d > 0.05 ? "\(Int(d * 1000)) ms between rows: the tenth row arrives \(Int(d * 10000)) ms late" : "no limit: a long list keeps arriving", "30 ms apart, first 6 rows only: .delay(Double(min(i, 6)) * 0.03)", s.hit(m.range.location)) } }
        // 14 late start
        for m in s.all("\\.delay\\(([0-9.]+)|withDelay\\(([0-9.]+)") {
            guard var d = s.number(m, 1) ?? s.number(m, 2) else { continue }; if !s.isSwift { d /= 1000 }
            if d >= 0.3, s.near(m.range.location, before: 200, after: 120).range(of: endless, options: .regularExpression) == nil {
                add(14, "Waits before it moves", "\(Int(d * 1000)) ms where nothing happens looks like a missed tap", "start with the rest, or at most 60 ms after it", s.hit(m.range.location)) } }
        // 15 double buzz
        for m in s.all("\\.sensoryFeedback\\([^\\n]*trigger: *[A-Za-z.]*(?:isPressed|pressed|isDown)\\) *(\\{)?") where m.range(at: 1).location == NSNotFound {
            add(15, "Buzzes twice", "it fires on finger down and again on finger up", "tie it to what happened, not to the press: trigger: savedCount", s.hit(m.range.location)) }
        // 6 jelly
        for m in s.all("dampingFraction: *([0-9.]+)|bounce: *([0-9.]+)") {
            let damp = s.number(m, 1), b = s.number(m, 2)
            if (damp ?? 1) < 0.6 || (b ?? 0) > 0.35 { add(6, "Wobbles like jelly", "it swings past the end more than once", "0.75 to 0.85 for objects, 1 for sheets and pages", s.hit(m.range.location)) } }
        // 7 never rests
        for m in s.all("repeatForever|withRepeat\\([^\\n]*-1|Animated\\.loop") where s.near(m.range.location, before: 400, after: 300).range(of: "oading|pinner|himmer|keleton|rogress|ecording|istening|yping", options: .regularExpression) == nil {
            add(7, "Never rests", "something moves while the person reads", "stop it, unless it means work is going on", s.hit(m.range.location)) }
        if s.isSwift {
            // 8 no value
            for m in s.all("\\.animation\\(") {
                let b = s.brackets(m.range.location + m.range.length - 1)
                let rest = s.near(m.range.location + 10 + b.utf16.count, before: 0, after: 4)
                if !b.contains("value:"), !rest.contains("{"), b.contains("("), s.near(m.range.location, before: 60, after: 0).range(of: "insertion:|removal:|\\.transition\\(|\\.opacity$", options: .regularExpression) == nil, s.near(m.range.location, before: 40, after: 0).contains("$") == false, b != "(nil)" {
                    add(8, "Animates everything", ".animation() with no value also moves things you never meant to move", "say what it follows: .animation(.spring(), value: isOpen)", s.hit(m.range.location)) } }
            // 9 no press
            for m in s.all("\\.onTapGesture") { add(9, "No answer to a touch", "onTapGesture shows nothing while the finger is down", "make it a Button with a press style (scale 0.97)", s.hit(m.range.location)) }
        } else {
            for m in s.all("<TouchableWithoutFeedback") { add(9, "No answer to a touch", "nothing changes while the finger is down", "a Pressable that scales to 0.97 on press-in", s.hit(m.range.location)) }
            for m in s.all("useNativeDriver: *false|PanResponder\\.create|LayoutAnimation\\.configureNext") {
                add(10, "Runs on the busy thread", "it stutters whenever the app is doing anything else", "move it to Reanimated (useSharedValue + withSpring) and Gesture Handler", s.hit(m.range.location)) }
        }
    }
    if moves > 0, !reduce, let h = firstMove { add(11, "Ignores Reduce Motion", "people who get dizzy asked their phone for less movement", "with Reduce Motion on, fade in 0.18 s instead of moving", h) }
    if moves > 0, !haptics, touches > 0, let h = firstMove { add(12, "Nothing to feel", "no haptic anywhere in the app", "a light tap when something is chosen or done, never on scroll", h) }
    if feels.count > 6, let h = feelHits.first { add(13, "Every move has its own speed", "\(feels.count) different timings in one app: " + feels.sorted().prefix(8).joined(separator: "  "), "two are enough: one spring for surfaces, one for objects", h) }
    return (src.count, moves, f.values.sorted { $0.id < $1.id })
}

// MARK: film

struct Frame { let t: Double; let px: [UInt8] }
struct Burst { var from: Int; var to: Int }

func film(_ path: String, _ out: String) async throws {
    let asset = AVURLAsset(url: URL(fileURLWithPath: path))
    guard let track = try await asset.loadTracks(withMediaType: .video).first else { print("No picture in \(path)"); exit(2) }
    let size = try await track.load(.naturalSize)
    let w = 120, h = max(1, Int(Double(w) * size.height / size.width))
    let reader = try AVAssetReader(asset: asset)
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange])
    reader.add(output); reader.startReading()
    var fr: [Frame] = []
    while let sb = output.copyNextSampleBuffer() {
        guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
        CVPixelBufferLockBaseAddress(pb, .readOnly); defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        let base = CVPixelBufferGetBaseAddressOfPlane(pb, 0)!.assumingMemoryBound(to: UInt8.self), row = CVPixelBufferGetBytesPerRowOfPlane(pb, 0)
        let W = CVPixelBufferGetWidthOfPlane(pb, 0), H = CVPixelBufferGetHeightOfPlane(pb, 0)
        var px = [UInt8](repeating: 0, count: w * h); let bx = W / w, by = H / h
        for y in 0..<h { for x in 0..<w {                       // average a block, so thin text still counts
            var sum = 0, n = 0; var j = 0
            while j < by { var i = 0; while i < bx { sum += Int(base[(y * H / h + j) * row + x * W / w + i]); n += 1; i += 3 }; j += 3 }
            px[y * w + x] = UInt8(sum / max(n, 1)) } }
        fr.append(Frame(t: CMSampleBufferGetPresentationTimeStamp(sb).seconds, px: px))
    }
    guard fr.count > 1 else { print("Nothing big enough to measure moved. Tap after FILMING appears. A very small change, like a short word shrinking 3 %, is below what this can see."); return }
    // how much of the screen changed since the frame before (status bar left out: the clock and the recording dot live there)
    let top = h * 6 / 100
    var ch = [0.0]
    for i in 1..<fr.count { var c = 0; for k in (top * w)..<(w * h) where abs(Int(fr[i].px[k]) - Int(fr[i - 1].px[k])) > 5 { c += 1 }; ch.append(Double(c) / Double(w * h - top * w)) }
    // a burst = frames that change, with less than 0.25 s of stillness between them
    var bursts: [Burst] = []
    for i in 1..<fr.count where ch[i] > 0.0008 {
        if var b = bursts.last, fr[i].t - fr[b.to].t < 0.25 { b.to = i; bursts[bursts.count - 1] = b } else { bursts.append(Burst(from: i, to: i)) }
    }
    bursts = bursts.filter { fr[$0.to].t - fr[$0.from].t > 0.05 || ch[$0.from...$0.to].max()! > 0.004 }
    guard !bursts.isEmpty else { print("Nothing big enough to measure moved. Tap after FILMING appears. A very small change, like a short word shrinking 3 %, is below what this can see."); return }
    print("Smooth: \(bursts.count) move\(bursts.count == 1 ? "" : "s") on film\n")
    func ms(_ s: Double) -> Int { Int((s * 1000).rounded()) }
    for (n, b) in bursts.enumerated() {
        // finger down answers first (a small change), then a wait while the finger is still down: that is not part of the move
        var b = b, press = 0.0
        let whole = ch[b.from...b.to].reduce(0, +); var early = 0.0
        if b.to > b.from { for i in b.from..<b.to { early += ch[i]
            if fr[i].t - fr[b.from].t > 0.35 || early > whole * 0.3 { break }
            if fr[i + 1].t - fr[i].t > 0.08 { press = fr[i + 1].t - fr[b.from].t; b.from = i + 1; break } } }
        let start = max(fr[max(b.from - 1, 0)].t, fr[b.from].t - 0.017)
        let total = ch[b.from...b.to].reduce(0, +); var run = 0.0, t90 = fr[b.to].t
        for i in b.from...b.to { run += ch[i]; if run >= total * 0.9 { t90 = fr[i].t; break } }
        let len = fr[b.to].t - start, done = t90 - start
        // stillness inside the move, and the biggest single step
        var pause = 0.0, gaps = 0
        if b.to > b.from { for i in (b.from + 1)...b.to { let g = fr[i].t - fr[i - 1].t; pause = max(pause, g); if g > 0.030 && g < 0.09 { gaps += 1 } } }
        let k = (b.from...b.to).max { ch[$0] < ch[$1] }!
        let around = [k - 1, k + 1].filter { $0 >= b.from && $0 <= b.to }.map { ch[$0] }.max() ?? 0
        let jump = b.to - b.from < 2 ? ch[k] > 0.004 : ch[k] > 0.06 && ch[k] > around * 3
        print("Move \(n + 1), \(String(format: "%.2f", start)) s into the film: \(ms(len)) ms long, 90 % done at \(ms(done)) ms" + (press > 0 ? " (counted from the finger lifting, \(ms(press)) ms after it touched)" : ""))
        if n > 0 { let still = fr[b.from].t - fr[bursts[n - 1].to].t; if still < 3 { print("? Nothing moved for \(ms(still)) ms before this. If one tap caused both, that is a wait the person feels") } }
        if fr[b.from].t < 0.1 { print("? It was already moving when the film began, so the start is missing. Film it again") }
        var bad = 0
        if done > 0.55 { bad += 1; print("✗ Too slow: 90 % done at \(ms(done)) ms. Aim for 450 ms or less. Two events on the strip (sent, then typing)? Judge each on its own") }
        if pause > 0.09 { bad += 1; print("✗ Stops and starts again: nothing moves for \(ms(pause)) ms in the middle. Look at the strip: a part waits for another one, or something vanishes and comes back") }
        if jump { bad += 1; print("✗ Jumps: \(max(1, Int(ch[k] * 100))) % of the screen changes in one frame, \(ms(fr[k].t - start)) ms in. Something appears instead of moving") }
        if bad == 0 { print("✓ no stop and no jump inside the move. The strip decides the rest") }
        if gaps > 3 { print("? \(gaps) uneven frames. The recorder can cause this: film it twice, believe it if it stays") }
        print("")
        var y0 = h, y1 = 0          // only the part of the screen that moves goes in the strip
        for i in b.from...b.to { for y in top..<h { var c = 0; for x in 0..<w where abs(Int(fr[i].px[y * w + x]) - Int(fr[i - 1].px[y * w + x])) > 5 { c += 1 }; if c > 0 { y0 = min(y0, y); y1 = max(y1, y) } } }
        var lo = Double(y0) / Double(h) - 0.05, hi = Double(y1 + 1) / Double(h) + 0.05
        if hi - lo < 0.3 { let m = (lo + hi) / 2; lo = m - 0.15; hi = m + 0.15 }
        try strip(asset, rows: (max(0, lo), min(1, hi)), from: max(0, start - 0.02), to: fr[b.to].t + 0.05, ch: Array(ch[b.from...b.to]), times: fr[b.from...b.to].map { $0.t }, out: out + "/move-\(n + 1).png")
        if n == 5 { print("Only the first 6 moves are shown."); break }
    }
    // a chain of three or more little moves close together = one thing that arrives in pieces
    var i = 0
    while i < bursts.count { var j = i
        while j + 1 < bursts.count, fr[bursts[j + 1].from].t - fr[bursts[j].to].t < 0.6 { j += 1 }
        if j - i >= 2 { print("✗ Comes in \(j - i + 1) pieces over \(ms(fr[bursts[j].to].t - fr[bursts[i].from].t)) ms, if that was one tap. One wave instead: 30 ms apart, first 6 only\n") }
        i = j + 1 }
    print("Film strips: \(out)/move-*.png")
}

/// Ten frames side by side with their times, and under them how much moved: a smooth hill is good, spikes and gaps are not.
func strip(_ asset: AVAsset, rows: (Double, Double), from: Double, to: Double, ch: [Double], times: [Double], out: String) throws {
    let g = AVAssetImageGenerator(asset: asset); g.requestedTimeToleranceBefore = .zero; g.requestedTimeToleranceAfter = .zero; g.maximumSize = CGSize(width: 420, height: 920)
    let n = to - from > 0.7 ? 16 : 10, cw = 200.0, gap = 10.0; var imgs: [(CGImage, Double)] = []
    for i in 0..<n { let t = from + (to - from) * Double(i) / Double(n - 1)
        if let im = try? g.copyCGImage(at: CMTime(seconds: t, preferredTimescale: 6000), actualTime: nil), let cut = im.cropping(to: CGRect(x: 0, y: rows.0 * Double(im.height), width: Double(im.width), height: (rows.1 - rows.0) * Double(im.height))) { imgs.append((cut, t - from)) } }
    guard let f = imgs.first?.0 else { return }
    let ih = cw * Double(f.height) / Double(f.width), W = gap + Double(n) * (cw + gap), H = ih + 170
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor(white: 0.93, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
    let at: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 17, weight: .medium), .foregroundColor: NSColor(white: 0.15, alpha: 1)]
    for (i, (im, t)) in imgs.enumerated() { let x = gap + Double(i) * (cw + gap)
        NSGraphicsContext.current!.cgContext.draw(im, in: CGRect(x: x, y: H - ih - 36, width: cw, height: ih))
        ("\(Int(t * 1000)) ms" as NSString).draw(at: NSPoint(x: x + 4, y: H - 28), withAttributes: at) }
    let mx = max(ch.max() ?? 1, 0.0001), cH = 88.0
    NSColor(srgbRed: 0.05, green: 0.42, blue: 0.95, alpha: 1).setFill()
    for (c, t) in zip(ch, times) { let x = gap + (t - from) / max(to - from, 0.001) * (W - 2 * gap); NSRect(x: x - 2, y: 30, width: 4, height: max(2, c / mx * cH)).fill() }
    ("how much moves, frame by frame" as NSString).draw(at: NSPoint(x: gap, y: 6), withAttributes: [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: NSColor(white: 0.35, alpha: 1)])
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
}

// MARK: main

let a = Array(CommandLine.arguments.dropFirst())
switch a.first {
case "code":
    let dir = a.count > 1 && !a[1].hasPrefix("-") ? a[1] : "."
    let r = scan(dir)
    if a.contains("--json") {
        let o = r.findings.map { ["id": $0.id, "name": $0.name, "count": $0.hits.count, "fix": $0.fix, "at": $0.hits.map { "\($0.file):\($0.line)" }] as [String: Any] }
        print(String(data: try! JSONSerialization.data(withJSONObject: ["files": r.files, "moves": r.moves, "findings": o], options: [.prettyPrinted, .sortedKeys]), encoding: .utf8)!)
    } else if r.files == 0 { print("No Swift or React Native source in \(dir)") }
    else if r.moves == 0 { print("Smooth: nothing moves in this app yet (\(r.files) files read). Start with the press style in references.") }
    else {
        print("Smooth: \(r.findings.count) habits found · \(r.moves) animations in \(r.files) files\n")
        for x in r.findings {
            print("✗ \(x.name)\(x.hits.count > 1 ? " (\(x.hits.count) places)" : ""): \(x.why)")
            for h in x.hits.prefix(3) { print("     \(h.file):\(h.line)  \(h.text)") }
            if x.hits.count > 3 { print("     also " + x.hits.dropFirst(3).prefix(12).map { "\($0.file):\($0.line)" }.joined(separator: ", ") + (x.hits.count > 15 ? " and \(x.hits.count - 15) more (--json lists all)" : "")) }
            print("     → \(x.fix)") }
        if r.findings.isEmpty { print("✓ Clean. Now film it: the code can be right and the move still wrong.") }
    }
case "film" where a.count > 2: try await film(a[1], a[2])
default: print("smooth code <folder> [--json]  |  smooth film <video> <out folder>")
}
