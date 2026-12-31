// Slop Check: measures the AI-made tells on a real phone screen. macOS + Xcode only, nothing to install, no network.
// slopcheck <light.png> [--dark d.png] [--large l.png] [--src project-dir] [--brand] [--json] [--mark out.png]
import AppKit
import Foundation
import Vision

// MARK: colour
struct RGB: Hashable { var r: UInt8, g: UInt8, b: UInt8
  var hex: String { String(format: "#%02X%02X%02X", r, g, b) }
  static func lin(_ v: UInt8) -> Double { let c = Double(v) / 255; return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
  var lum: Double { 0.2126 * RGB.lin(r) + 0.7152 * RGB.lin(g) + 0.0722 * RGB.lin(b) }
  /// The same colour, only as much darker as white needs to reach `want`:1 on it.
  func deepened(_ want: Double) -> RGB {
    let k = min(1, (1.05 / want - 0.05) / max(lum, 0.001))
    func out(_ v: UInt8) -> UInt8 { let c = RGB.lin(v) * k; return UInt8(max(0, min(255, ((c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055) * 255).rounded(.down)))) }
    return RGB(r: out(r), g: out(g), b: out(b))
  }
  /// OKLCH: lightness 0-1, chroma, hue in degrees
  var lch: (l: Double, c: Double, h: Double) {
    let R = RGB.lin(r), G = RGB.lin(g), B = RGB.lin(b)
    let l = cbrt(0.4122214708 * R + 0.5363325363 * G + 0.0514459929 * B)
    let m = cbrt(0.2119034982 * R + 0.6806995451 * G + 0.1073969566 * B)
    let s = cbrt(0.0883024619 * R + 0.2817188376 * G + 0.6299787005 * B)
    let L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    let a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    let b2 = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    var h = atan2(b2, a) * 180 / .pi; if h < 0 { h += 360 }
    return (L, hypot(a, b2), h)
  }
}
func contrast(_ a: RGB, _ b: RGB) -> Double { let x = a.lum, y = b.lum; return (max(x, y) + 0.05) / (min(x, y) + 0.05) }

struct Line { var text: String; var x, y, w, h: Double; var size: Double; var ratio: Double?; var ink, back: RGB?; var fading = false }  // points

final class Shot {
  let path: String, W: Int, H: Int, scale: Double; var px: [UInt8]; let cg: CGImage; var lines: [Line] = []
  var counts: [RGB: Int] = [:]; var total = 0
  init?(_ path: String) {
    guard let src = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
    self.path = path; cg = img; W = img.width; H = img.height
    scale = W >= 1000 ? 3 : (W >= 600 ? 2 : 1)
    px = [UInt8](repeating: 0, count: W * H * 4)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ok = px.withUnsafeMutableBytes { p -> Bool in
      guard let c = CGContext(data: p.baseAddress, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: space,
                              bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
      c.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H)); return true }
    if !ok { return nil }
    let y0 = Int(59 * scale), y1 = H - Int(34 * scale)
    var raw: [UInt32: Int] = [:]
    for y in stride(from: y0, to: y1, by: 2) { for x in stride(from: 0, to: W, by: 2) {
      let i = (y * W + x) * 4; raw[UInt32(px[i]) << 16 | UInt32(px[i+1]) << 8 | UInt32(px[i+2]), default: 0] += 1; total += 1 } }
    for (k, v) in raw { counts[RGB(r: UInt8(k >> 16), g: UInt8(k >> 8 & 255), b: UInt8(k & 255))] = v }
    readText()
  }
  func at(_ x: Int, _ y: Int) -> RGB { let i = (y * W + x) * 4; return RGB(r: px[i], g: px[i+1], b: px[i+2]) }
  var isDark: Bool { page.lum < 0.18 }
  var tall: Double { Double(H) / scale }
  /// lines that belong to the screen: no tab bar labels, and no blurred leftovers showing through a bottom bar
  var body: [Line] { lines.filter { $0.y + $0.h < tall - 100 } }
  /// with a tab bar on screen, words in its band that are not tab labels are page text sliding behind it
  var real: [Line] {
    let low = lines.filter { $0.y > tall - 70 }
    let tabs = low.filter { a in low.filter { abs($0.y - a.y) < 4 }.count >= 2 }
    return lines.filter { l in !l.fading && l.size > 5 && !((l.ratio ?? 9) < 2.6 && l.y + l.h > tall - 100) && (l.y + l.h < tall - (tabs.isEmpty ? 0 : 95) || tabs.contains { abs($0.y - l.y) < 4 && $0.x == l.x }) }
  }
  var page: RGB { counts.max { $0.value < $1.value }!.key }

  func readText() {
    let req = VNRecognizeTextRequest(); req.recognitionLevel = .accurate; req.usesLanguageCorrection = false
    do { try VNImageRequestHandler(cgImage: cg).perform([req]) } catch {
      // Inside an AI tool's sandbox the Mac's text reader refuses to start. Never go on: every text check would pass on nothing.
      FileHandle.standardError.write("TEXT_READER_BLOCKED: \(error.localizedDescription)\n".data(using: .utf8)!); exit(4)
    }
    for o in req.results ?? [] {
      guard let t = o.topCandidates(1).first, t.confidence >= 0.5 else { continue }
      let s = t.string.trimmingCharacters(in: .whitespaces); guard s.count >= 2 else { continue }
      let b = o.boundingBox
      let x0 = max(0, Int(b.minX * Double(W))), x1 = min(W - 1, Int(b.maxX * Double(W)))
      let y0 = max(0, Int((1 - b.maxY) * Double(H))), y1 = min(H - 1, Int((1 - b.minY) * Double(H)))
      guard x1 - x0 > 6, y1 - y0 > 6, Double(y0) / scale > 54, Double(y1) / scale < Double(H) / scale - 18 else { continue }
      var line = Line(text: s, x: Double(x0) / scale, y: Double(y0) / scale, w: Double(x1 - x0) / scale, h: Double(y1 - y0) / scale, size: 0)
      measure(&line, x0, y0, x1, y1); lines.append(line)
    }
  }
  /// a soft vertical ramp beside the line = the page is dissolving into a bottom bar or button, so its colours are not the design
  func ramp(_ x: Int, _ y0: Int, _ y1: Int) -> Bool {
    guard Double(y1) / scale > tall * 0.72 else { return false }
    let pad = Int(3 * scale), a = max(0, y0 - pad), b = min(H - 1, y1 + pad); var seen: [RGB] = []
    for y in a...b { let c = at(x, y); if c != seen.last { seen.append(c) } }
    // longest run of tiny steps through near-neutral colours; a hard edge (the bar itself) ends the run
    var run: [RGB] = [], best = 0
    for c in seen { if let p = run.last, contrast(p, c) >= 1.03 || c.lch.c > 0.03 { run = [] }; run.append(c)
      if run.count >= 5, contrast(run[0], c) > 1.04 { best = max(best, run.count) } }
    return best >= 5
  }
  /// a bar's edge runs through the line at the same height on both sides = the bar hides half of the words
  func covered(_ xl: Int, _ xr: Int, _ y0: Int, _ y1: Int) -> Bool {
    guard Double(y1) / scale > tall * 0.72 else { return false }
    let end = min(H - 2, y1 + Int(3 * scale))
    func edges(_ x: Int) -> [Int] { (y0...end).filter { contrast(at(x, $0), at(x, $0 + 1)) > 1.08 } }
    let r = edges(xr); return edges(xl).contains { a in r.contains { abs($0 - a) <= 2 } }
  }
  /// ink colour, contrast and point size of one line, from its own pixels. No clear background (a photo) = no contrast number.
  func measure(_ l: inout Line, _ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int) {
    var c: [RGB: Int] = [:]; var n = 0
    for y in y0...y1 { for x in x0...x1 { c[at(x, y), default: 0] += 1; n += 1 } }
    let xl = max(0, x0 - Int(5 * scale)), xr = min(W - 1, x1 + Int(5 * scale))
    if (ramp(xl, y0, y1) && ramp(xr, y0, y1)) || covered(xl, xr, y0, y1) { l.fading = true }
    let top = c.max { $0.value < $1.value }!; var near = 0
    for (k, v) in c where contrast(k, top.key) < 1.06 { near += v }
    var rows: [Int] = []
    for y in y0...y1 { var hit = 0; for x in x0...x1 where contrast(at(x, y), top.key) > 1.35 { hit += 1 }; if hit >= 2 { rows.append(y) } }
    if let a = rows.first, let b = rows.last {
      let ink = Double(b - a + 1) / scale
      let up = l.text.contains { $0.isUppercase || $0.isNumber || "bdfhklt$€£₹%/()".contains($0) }, down = l.text.contains { "gjpqy;()/".contains($0) }, money = l.text.contains("$") && !down
      l.size = ink / (money ? 0.86 : up ? (down ? 0.92 : 0.72) : (down ? 0.73 : 0.54))
    }
    guard Double(near) / Double(n) > 0.45 else { return }
    let far = c.map { ($0.key, $0.value, contrast($0.key, top.key)) }.filter { $0.2 > 1.12 }.sorted { $0.2 > $1.2 }
    let inkN = far.reduce(0) { $0 + $1.1 }; guard inkN > 20 else { return }
    var seen = 0; for f in far { seen += f.1; if seen >= max(4, inkN / 25) { l.ink = f.0; l.ratio = f.2; break } }
    l.back = top.key
    // Words sliding under a bar fade from top to bottom (or side to side). That is scrolling, not a colour choice.
    func peak(_ xs: ClosedRange<Int>, _ ys: ClosedRange<Int>) -> Double { var a: [Double] = []
      for y in ys { for x in xs { a.append(contrast(at(x, y), top.key)) } }; a.sort(); return a.isEmpty ? 1 : a[max(0, a.count - 1 - a.count / 60)] }
    if let a = rows.first, let b = rows.last, b - a > 8 { let m = (a + b) / 2, t = peak(x0...x1, a...m), u = peak(x0...x1, m...b)
      if max(t, u) / min(t, u) > 1.3 { l.fading = true } }
  }
}

// MARK: checks
struct Check { let id: Int; let name: String; var state: String; var found: String; var fix: String; var marks: [(Line, String)] = [] }
let args = Array(CommandLine.arguments.dropFirst())
func opt(_ n: String) -> String? { guard let i = args.firstIndex(of: n), i + 1 < args.count else { return nil }; return args[i + 1] }
func has(_ n: String) -> Bool { args.contains(n) }
func die(_ s: String) -> Never { FileHandle.standardError.write((s + "\n").data(using: .utf8)!); exit(2) }
guard let first = args.first, !first.hasPrefix("--") else { die("usage: slopcheck <light.png> [--dark d.png] [--large l.png] [--src dir] [--brand] [--json] [--mark out.png]") }
func load(_ p: String?) -> Shot? { guard let p else { return nil }; guard let s = Shot(p) else { die("can't read \(p)") }; return s }
let light = load(first)!, dark = load(opt("--dark")), large = load(opt("--large"))
for s in [light, dark, large].compactMap({ $0 }) where s.lines.contains(where: { let t = $0.text.lowercased().filter(\.isLetter); return (t.hasPrefix("don") && t.hasSuffix("allow") && t.count < 16) || ["askappnottotrack", "allowonce"].contains(t) }) {
  die("A system pop-up is covering the screen (\(s.path)). Answer it in the Simulator, then run Slop Check again.")
}
if light.body.count < 2, light.counts.filter({ contrast($0.key, light.page) < 1.05 }).reduce(0, { $0 + $1.value }) > light.total * 96 / 100 {
  die("The screen is almost empty (\(light.path)): nothing to judge. Wait for it to load, or open a screen with content.")
}
var out: [Check] = []
func q(_ s: String) -> String { "“\(s.count > 28 ? String(s.prefix(27)) + "…" : s)”" }
func num(_ d: Double) -> String { String(format: "%.1f", d) }

func faint(_ s: Shot, _ id: Int, _ name: String) -> Check {
  let bad = s.real.filter { l in guard let r = l.ratio else { return false }; return r < (l.size >= 18 ? 3.0 : 4.5) - 0.1 }.sorted { $0.ratio! < $1.ratio! }
  guard let w = bad.first else { return Check(id: id, name: name, state: "ok", found: s.real.compactMap(\.ratio).min().map { "every line is readable, the faintest is \(num($0)):1" } ?? "no text found to measure", fix: "") }
  return Check(id: id, name: name, state: "slop", found: "\(bad.count) line\(bad.count == 1 ? "" : "s") too faint. Worst: \(q(w.text)) at \(num(w.ratio!)):1 (\(w.ink!.hex) on \(w.back!.hex))",
               fix: "Small text needs 4.5:1, text of 18 pt and up needs 3:1. Change the text colour, not the size.", marks: bad.map { ($0, "\(num($0.ratio!)):1") })
}
out.append(faint(light, 1, "Faint text"))
if let dark { out.append(faint(dark, 2, "Faint text in dark mode")) } else { out.append(Check(id: 2, name: "Faint text in dark mode", state: "skipped", found: "no dark capture", fix: "")) }

let tiny = light.body.filter { !$0.fading && $0.size > 4 && $0.size < 10 && $0.text.filter { $0.isLetter || $0.isNumber }.count >= 3 }.sorted { $0.size < $1.size }
out.append(Check(id: 3, name: "Tiny text", state: tiny.isEmpty ? "ok" : "slop",
  found: tiny.isEmpty ? "nothing under 11 pt" : "\(tiny.count) line\(tiny.count == 1 ? "" : "s") under 11 pt. Smallest: \(q(tiny[0].text)) at about \(num(tiny[0].size)) pt", fix: "Use 11 pt or more, even for tab labels and captions.", marks: tiny.map { ($0, "\(num($0.size)) pt") }))

// Flat fills only: one exact colour covering a real area. Photos and gradients never repeat one exact colour this much.
let flats = light.counts.filter { Double($0.value) / Double(light.total) > 0.0012 && $0.key.lch.c > 0.06 }
var purple = 0; for (k, v) in light.counts { let o = k.lch; if o.c > 0.09 && o.h >= 275 && o.h <= 322 { purple += v } }
let pShare = Double(purple) / Double(light.total) * 100
out.append(has("--brand") ? Check(id: 4, name: "Default AI purple", state: "skipped", found: "you said it is your brand colour", fix: "") :
  Check(id: 4, name: "Default AI purple", state: pShare > 0.4 ? "slop" : "ok", found: pShare > 0.4 ? "purple or indigo covers \(num(pShare))% of the screen" : "no purple or indigo",
        fix: "Purple is what AI picks when nobody chose a colour. Pick one that fits the app, or say it is your brand."))

let p = light.page.lch, cream = p.l > 0.9 && p.c > 0.006 && p.h > 35 && p.h < 115
out.append(Check(id: 5, name: "Cream page", state: cream ? "slop" : "ok", found: cream ? "the page is \(light.page.hex), a warm off-white" : "the page is \(light.page.hex)", fix: "Use plain white or a neutral grey such as #F5F5F5."))

// Small coloured icon tiles and thin bars (categories, a settings list) are labels, not decoration: a fill counts from 44 x 20 pt.
var rows: [RGB: Int] = [:]; do { let want = Set(flats.map(\.key)), need = Int(44 * light.scale)
  for y in stride(from: Int(59 * light.scale), to: light.H - Int(34 * light.scale), by: Int(4 * light.scale)) {
    var last = light.at(0, y), run = 1, seen: Set<RGB> = []
    for x in 1..<light.W { let c = light.at(x, y); if c == last { run += 1 } else { last = c; run = 1 }; if run == need && want.contains(c) { seen.insert(c) } }
    for c in seen { rows[c, default: 0] += 1 } } }
var hues: [Double: Int] = [:]
for (k, v) in flats.filter({ rows[$0.key, default: 0] >= 5 }).sorted(by: { $0.value > $1.value }) { let h = k.lch.h
  if let near = hues.keys.first(where: { let d = abs($0 - h); return min(d, 360 - d) < 28 }) { hues[near]! += v } else { hues[h] = v } }
out.append(Check(id: 6, name: "Too many colours", state: hues.count > 3 ? "slop" : "ok", found: "\(hues.count) colour \(hues.count == 1 ? "family" : "families") in flat fills", fix: "Keep one main colour and at most one more. Everything else is grey, black or white."))

let stock = ["unlock your", "elevate your", "seamless", "effortless", "supercharge", "your journey", "full potential", "next level", "lorem ipsum", "john doe", "jane doe", "all-in-one", "revolutioni"]
var words = light.lines.filter { l in stock.contains { l.text.lowercased().contains($0) } }
let title = light.lines.filter { $0.y < 170 && $0.size >= 20 && ["home", "dashboard"].contains($0.text.lowercased()) }; words += title
out.append(Check(id: 7, name: "Stock words", state: words.isEmpty ? "ok" : "slop", found: words.isEmpty ? "no stock phrases" : words.prefix(3).map { q($0.text) }.joined(separator: ", "), fix: "Name the real thing on this screen, in words your user would say.", marks: words.map { ($0, "stock") }))

func emoji() -> (Int, [String])? {
  guard let dir = opt("--src"), let e = FileManager.default.enumerator(at: URL(fileURLWithPath: dir), includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return nil }
  let skip: Set<String> = ["node_modules", "Pods", "build", "DerivedData", "dist", "ios", "android", "Tests", "__tests__"]
  var n = 0, hits: [String] = [], files = 0
  for case let u as URL in e {
    if skip.contains(u.lastPathComponent) { e.skipDescendants(); continue }
    guard ["swift", "tsx", "jsx", "ts", "js"].contains(u.pathExtension), let s = try? String(contentsOf: u, encoding: .utf8) else { continue }
    if ["debug", "test", "preview", "mock", "sample", "example", "seed", "fixture", "demo"].contains(where: { u.deletingPathExtension().lastPathComponent.lowercased().contains($0) }) { files += 1; continue }
    files += 1
    for (i, raw) in s.components(separatedBy: "\n").enumerated() {
      let t = raw.trimmingCharacters(in: .whitespaces); if t.hasPrefix("//") || t.hasPrefix("*") || t.hasPrefix("/*") || t.contains("print(") || t.contains("#\"") || t.contains("RegExp(") || t.contains("Regex(") || t.contains("console.") { continue }
      let c = t.filter { $0.unicodeScalars.contains { $0.properties.isEmojiPresentation } || ($0.unicodeScalars.count > 1 && $0.unicodeScalars.contains { $0.value == 0xFE0F }) }.count
      if c > 0 { n += c; hits.append("\(u.lastPathComponent):\(i + 1)") } } }
  return files == 0 ? nil : (n, hits)
}
if let (n, hits) = emoji() { out.append(Check(id: 8, name: "Emoji as icons", state: n > 0 ? "slop" : "ok", found: n > 0 ? "\(n) emoji in the code, first at \(hits.prefix(3).joined(separator: ", "))" : "no emoji in the code", fix: "Use one real icon set. Emoji a person typed themselves are fine.")) }
else { out.append(Check(id: 8, name: "Emoji as icons", state: "skipped", found: "no app code given", fix: "")) }

if let dark { let on = dark.page.lum < 0.18
  out.append(Check(id: 9, name: "No dark mode", state: on ? "ok" : "slop", found: on ? "the page turns \(dark.page.hex)" : "the page stays \(dark.page.hex) when the phone is dark", fix: "Give every colour a dark partner.")) }
else { out.append(Check(id: 9, name: "No dark mode", state: "skipped", found: "no dark capture", fix: "")) }

if let large {
  let pairs = light.body.compactMap { l -> Double? in guard l.size > 8, l.size < 24, let m = large.body.first(where: { $0.text == l.text }) else { return nil }; return m.size / l.size }.sorted()
  // Segmented controls and tabs keep their size on every iPhone, so one group that grows is enough to pass.
  func high(_ a: [Double]) -> Double { a.isEmpty ? 0 : a.sorted()[min(a.count - 1, a.count * 4 / 5)] }
  let byLine = light.body.count >= 4 && large.body.count >= 2 ? high(large.body.map(\.size)) / max(1, high(light.body.map(\.size))) : 0
  let growth = max(pairs.count >= 3 ? high(pairs) : 0, byLine)
  let was = Set(light.lines.filter { $0.text.hasSuffix("…") || $0.text.hasSuffix("...") }.map(\.text))
  let cut = large.body.filter { ($0.text.hasSuffix("…") || $0.text.hasSuffix("...")) && !was.contains($0.text) }
  let wide = Double(large.W) / large.scale   // big text running off the side of the phone
  func touches(_ l: Line, _ px: Int) -> Bool {   // letters really reach the edge: the text reader's boxes are loose
    guard let ink = l.ink, let back = l.back else { return false }
    return stride(from: max(0, Int(l.y * large.scale)), to: min(large.H, Int((l.y + l.h) * large.scale)), by: 1).filter { y in let c = large.at(px, y); return contrast(c, ink) < 1.3 && contrast(c, back) > 1.5 }.count > Int(2 * large.scale) }
  // A row that already runs off the right side at normal size is a row you swipe, not a fault.
  let swipes = light.lines.contains { $0.x + $0.w > Double(light.W) / light.scale - 6 && $0.y > 100 }
  let off = large.body.filter { l in l.size > 14 && l.text.count >= 3 && ((l.x < 4 && touches(l, 1)) || (!swipes && l.x + l.w > wide - 4 && touches(l, large.W - 2))) }
  let measured = growth > 0 || !cut.isEmpty || !off.isEmpty, still = growth > 0 && growth < 1.12
  out.append(Check(id: 10, name: "Ignores large text", state: still || !cut.isEmpty || !off.isEmpty ? "slop" : (measured ? "ok" : "skipped"),
    found: still ? "text stays the same size when the person asks for bigger text" : (!cut.isEmpty ? "\(cut.count) line\(cut.count == 1 ? "" : "s") cut off with “…”: \(q(cut[0].text))" : !off.isEmpty ? "\(off.count) line\(off.count == 1 ? "" : "s") running off the side of the screen: \(q(off[0].text))" : (measured ? "text grows and nothing is cut off" : "too little text to compare")),
    fix: "Use the system text styles and let boxes grow with their words."))
} else { out.append(Check(id: 10, name: "Ignores large text", state: "skipped", found: "no large-text capture", fix: "")) }

/// A tick, icon or label in near-black on a strong green, red, orange, blue or teal button or circle. Yellow, lime and pale fills are fine.
func darkMarks(_ s: Shot) -> [(Line, RGB)] {
  let st = max(1, Int(s.scale)), w = s.W / st, h = s.H / st; var seen = [Bool](repeating: false, count: w * h), hits: [(Line, RGB)] = []
  func strong(_ c: RGB) -> Bool { let o = c.lch; return o.c > 0.085 && o.l > 0.42 && o.l < 0.86 && !(o.h > 75 && o.h < 125 && o.l > 0.78) }
  func ink(_ c: RGB) -> Bool { c.lum < 0.05 && c.lch.c < 0.05 }
  for y0 in stride(from: 59, to: h - 20, by: 3) { for x0 in stride(from: 0, to: w, by: 3) where !seen[y0 * w + x0] {
    let k = s.at(x0 * st, y0 * st); guard strong(k) else { continue }
    var todo = [(x0, y0)], box = (x0, y0, x0, y0), n = 0; seen[y0 * w + x0] = true
    while let (x, y) = todo.popLast() { n += 1; box = (min(box.0, x), min(box.1, y), max(box.2, x), max(box.3, y))
      for (a, b) in [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)] where a >= 0 && b >= 0 && a < w && b < h && !seen[b * w + a] {
        let c = s.at(a * st, b * st); if strong(c) && contrast(c, k) < 1.12 { seen[b * w + a] = true; todo.append((a, b)) } } }
    let bw = box.2 - box.0 + 1, bh = box.3 - box.1 + 1
    guard bh >= 16, bh <= 76, bw >= 16, bw <= 385, Double(n) > Double(bw * bh) * 0.55 else { continue }   // button, chip, badge or tick circle, not artwork
    // black drawn round the shape = an outlined illustration
    let mx = (box.0 + box.2) / 2, my = (box.1 + box.3) / 2
    func line(_ dx: Int, _ dy: Int, _ x: Int, _ y: Int) -> Bool { (1...4).contains { let a = x + dx * $0, b = y + dy * $0; return a >= 0 && b >= 0 && a < w && b < h && ink(s.at(a * st, b * st)) } }
    if !s.isDark, [line(-1, 0, box.0, my), line(1, 0, box.2, my), line(0, -1, mx, box.1), line(0, 1, mx, box.3)].filter({ $0 }).count >= 2 { continue }
    var dark = 0, edge = 0
    for y in box.1...box.3 {   // only between the shape's own left and right edge: a black page shows at the round corners
      let own = (box.0...box.2).filter { strong(s.at($0 * st, y * st)) }
      guard let a = own.first, let b = own.last else { continue }
      for x in a...b where ink(s.at(x * st, y * st)) { dark += 1; if y == box.1 || y == box.3 { edge += 1 } } }
    if Double(dark) > max(8, Double(bw * bh) * 0.012), Double(dark) < Double(bw * bh) * 0.4, edge == 0 {
      hits.append((Line(text: "", x: Double(box.0), y: Double(box.1), w: Double(bw), h: Double(bh), size: 0), k)) } } }
  // iOS draws the picked tab's icon itself: a tick cut out of it shows the dark bar behind.
  let low = s.lines.filter { $0.y > s.tall - 70 }, tabs = low.contains { a in low.filter { abs($0.y - a.y) < 4 }.count >= 2 }
  return hits.filter { !(tabs && $0.0.y > s.tall - 95) }
}
// Light mode only: on a dark page a bright green or blue button with a black label is normal and looks right.
do { let l = light.isDark ? [] : darkMarks(light)
  out.append(Check(id: 11, name: "Black on a strong colour", state: l.isEmpty ? "ok" : "slop",
    found: l.isEmpty ? "no black ticks, icons or labels on strong colours in light mode" : "\(l.count) black mark\(l.count == 1 ? "" : "s") on \(l[0].1.hex), \(Int(l[0].0.x)) pt from the left, \(Int(l[0].0.y)) pt from the top",
    fix: l.isEmpty ? "" : "Make the mark white and deepen the fill: \(l[0].1.hex) becomes \(l[0].1.deepened(3.05).hex) for an icon or bold text, \(l[0].1.deepened(4.6).hex) for small text.", marks: l.map { ($0.0, "black on colour") })) }

// MARK: report
let ran = out.filter { $0.state != "skipped" }, slop = out.filter { $0.state == "slop" }
if has("--json") {
  let o: [String: Any] = ["slop": slop.count, "ran": ran.count, "checks": out.map { ["id": $0.id, "name": $0.name, "state": $0.state, "found": $0.found, "fix": $0.fix] }]
  print(String(data: try! JSONSerialization.data(withJSONObject: o, options: [.prettyPrinted, .sortedKeys]), encoding: .utf8)!)
} else {
  print("Slop Check: \(slop.count) of \(ran.count) AI tells found\n")
  for c in out { print("\(c.state == "slop" ? "✗" : c.state == "ok" ? "✓" : "–") \(c.id). \(c.name): \(c.found)"); if c.state == "slop" { print("     → \(c.fix)") } }
}
if has("--lines") { for l in light.lines { print(num(l.x), num(l.y), "size", num(l.size), "ratio", l.ratio.map(num) ?? "-", l.text) } }
if let to = opt("--mark") {
  let c = CGContext(data: nil, width: light.W, height: light.H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  c.draw(light.cg, in: CGRect(x: 0, y: 0, width: light.W, height: light.H)); let s = light.scale
  NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
  for k in out where k.state == "slop" && k.id != 2 { for (l, tag) in k.marks {
    let r = CGRect(x: (l.x - 4) * s, y: Double(light.H) - (l.y + l.h + 3) * s, width: (l.w + 8) * s, height: (l.h + 6) * s)
    c.setStrokeColor(CGColor(red: 0.86, green: 0.1, blue: 0.1, alpha: 1)); c.setLineWidth(1.5 * s); c.addPath(CGPath(roundedRect: r, cornerWidth: 4 * s, cornerHeight: 4 * s, transform: nil)); c.strokePath()
    let a = NSAttributedString(string: " \(tag) ", attributes: [.font: NSFont.systemFont(ofSize: 10 * s, weight: .semibold), .foregroundColor: NSColor.white, .backgroundColor: NSColor(red: 0.8, green: 0.08, blue: 0.08, alpha: 1)])
    a.draw(at: CGPoint(x: min(r.maxX + 3 * s, Double(light.W) - a.size().width - 2 * s), y: r.midY - a.size().height / 2)) } }
  let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: to) as CFURL, "public.png" as CFString, 1, nil)!; CGImageDestinationAddImage(d, c.makeImage()!, nil); CGImageDestinationFinalize(d)
}
// Close-ups for the look review: a whole phone screen gets shrunk when an AI opens it, and small faults vanish.
if let dir = opt("--look") {
  func save(_ i: CGImage, _ n: String) { let d = CGImageDestinationCreateWithURL(URL(fileURLWithPath: "\(dir)/\(n).png") as CFURL, "public.png" as CFString, 1, nil)!; CGImageDestinationAddImage(d, i, nil); CGImageDestinationFinalize(d) }
  let part = light.H / 3, over = Int(24 * light.scale)
  for (i, n) in ["look-1-top", "look-2-middle", "look-3-bottom"].enumerated() {
    let y = max(0, i * part - over); if let c = light.cg.cropping(to: CGRect(x: 0, y: y, width: light.W, height: min(light.H - y, part + 2 * over))) { save(c, n) } }
  // the squint test: light, dark and large side by side, each the size of a thumb
  let all = [light, dark, large].compactMap { $0 }, tw = 180, th = tw * light.H / light.W
  let c = CGContext(data: nil, width: all.count * (tw + 24) + 24, height: th + 48, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  c.setFillColor(CGColor(gray: 0.6, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: c.width, height: c.height)); c.interpolationQuality = .high
  for (i, s) in all.enumerated() { c.draw(s.cg, in: CGRect(x: 24 + i * (tw + 24), y: 24, width: tw, height: th)) }
  save(c.makeImage()!, "look-small")
}
exit(0)
