// SafeZone AR App Store preview renderer (886x1920, 30 fps).
// The screen recordings play inside an iPhone layer that is animated in 3D with Core Animation:
// flip, zoom-through, swing, lift, quake-jolt transitions, punch-ins, and a phone-to-icon morph.
//
//   swiftc -O -swift-version 5 render.swift -o render && ./render <clips-dir> <app-icon.png> <out.mov>

import AVFoundation
import AppKit
import QuartzCore

let W: CGFloat = 886, H: CGFloat = 1920
let fps: Double = 30
let args = CommandLine.arguments
let clipsDir = args[1], iconPath = args[2], outPath = args[3]
struct Config: Decodable { let lang: String; let headlines: [String]; let tagline: String; let font: String? }
let config: Config = args.count > 4
    ? try! JSONDecoder().decode(Config.self, from: Data(contentsOf: URL(fileURLWithPath: args[4])))
    : Config(lang: "en", headlines: ["[Scan] your room|with LiDAR", "Your room,|[in 3D]", "[Shake test]|your own room",
                                     "Find where to|[take cover]", "[Secure] what|falls first", "[Earthquake Mode]|works offline"],
             tagline: "Be ready before it shakes", font: nil)

let orange = CGColor(srgbRed: 0.949, green: 0.384, blue: 0.157, alpha: 1)
let ink = CGColor(srgbRed: 0.08, green: 0.08, blue: 0.08, alpha: 1)

// Phone geometry in top-left canvas coordinates.
let screenW: CGFloat = 640, screenH: CGFloat = 1390, bezel: CGFloat = 18
let phoneW = screenW + 2 * bezel, phoneH = screenH + 2 * bezel          // 676 x 1426
let phoneX = (W - phoneW) / 2, phoneTop: CGFloat = 404
let phoneCenterTL = CGPoint(x: W / 2, y: phoneTop + phoneH / 2)          // (443, 1117)
let screenRadius: CGFloat = 82

// MARK: - Easing

func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
func easeInQuad(_ p: Double) -> Double { p * p }
func easeOutQuad(_ p: Double) -> Double { 1 - (1 - p) * (1 - p) }
func easeInCubic(_ p: Double) -> Double { p * p * p }
func easeOutCubic(_ p: Double) -> Double { 1 - pow(1 - p, 3) }
func easeInOutCubic(_ p: Double) -> Double { p < 0.5 ? 4 * p * p * p : 1 - pow(-2 * p + 2, 3) / 2 }
func easeOutBack(_ p: Double) -> Double { let c1 = 1.70158, c3 = c1 + 1; return 1 + c3 * pow(p - 1, 3) + c1 * pow(p - 1, 2) }

// MARK: - Storyboard

enum Transition { case flip, zoomThrough, swing, lift, quake, morphToIcon }

struct Punch { let start: Double, end: Double, scale: Double }

struct Scene {
    let clip: String
    let headline: String          // "[orange] black|second line"
    var maxDuration: Double? = nil
    let out: Transition
    var punch: Punch? = nil
    var duration: Double = 0
    var start: Double = 0
}

var scenes = [
    Scene(clip: "1-scan", headline: config.headlines[0], out: .flip,
          punch: Punch(start: 0.35, end: 99, scale: 1.16)),
    Scene(clip: "2-room", headline: config.headlines[1], out: .zoomThrough),
    Scene(clip: "3-shake", headline: config.headlines[2], out: .swing,
          punch: Punch(start: 0.55, end: 4.95, scale: 1.34)),
    Scene(clip: "4-cover", headline: config.headlines[3], out: .lift,
          punch: Punch(start: 0.25, end: 1.85, scale: 1.14)),
    Scene(clip: "5-fix", headline: config.headlines[4], maxDuration: 4.3, out: .quake,
          punch: Punch(start: 0.25, end: 1.35, scale: 1.18)),
    Scene(clip: "6-quake", headline: config.headlines[5], out: .morphToIcon),
]
let endCard: Double = 2.0

// MARK: - Composition (one video track, scenes back to back)

let composition = AVMutableComposition()
let track = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)!
var cursor = CMTime.zero
var naturalSize = CGSize.zero
for i in scenes.indices {
    let asset = AVURLAsset(url: URL(fileURLWithPath: "\(clipsDir)/\(scenes[i].clip).mp4"))
    let src = try await asset.loadTracks(withMediaType: .video)[0]
    naturalSize = try await src.load(.naturalSize)
    var dur = try await asset.load(.duration)
    if let cap = scenes[i].maxDuration { dur = min(dur, CMTime(seconds: cap, preferredTimescale: 600)) }
    try track.insertTimeRange(CMTimeRange(start: .zero, duration: dur), of: src, at: cursor)
    scenes[i].start = cursor.seconds
    scenes[i].duration = dur.seconds
    cursor = cursor + dur
    if i == scenes.count - 1 {
        // Hold the last frame under the phone-to-icon morph and the end card.
        let tail = CMTimeRange(start: dur - CMTime(value: 1, timescale: 30), duration: CMTime(value: 1, timescale: 30))
        try track.insertTimeRange(tail, of: src, at: cursor)
        track.scaleTimeRange(CMTimeRange(start: cursor, duration: tail.duration), toDuration: CMTime(seconds: endCard, preferredTimescale: 600))
    }
}
let endStart = cursor.seconds
let total = endStart + endCard
print(String(format: "scenes end at %.2f s, total %.2f s", endStart, total))

// MARK: - Phone motion

struct PhoneState { var tx = 0.0, ty = 0.0, s = 1.0, rx = 0.0, ry = 0.0, rz = 0.0, alpha = 1.0 }

func phoneState(_ t: Double) -> PhoneState {
    var st = PhoneState()
    // Intro: rise from below with a slight backward tilt.
    if t < 0.75 {
        let p = easeOutCubic(clamp(t / 0.75))
        st.ty += 900 * (1 - p); st.rx += -0.35 * (1 - p); st.s *= 0.92 + 0.08 * p
    }
    for (i, sc) in scenes.enumerated() {
        let local = t - sc.start
        // Punch-in inside the scene (keeps the phone's top edge in place).
        if let pu = sc.punch, local >= 0, local < sc.duration {
            let inP = easeInOutCubic(clamp((local - pu.start) / 0.5))
            let outP = easeInOutCubic(clamp((local - pu.end) / 0.5))
            let k = 1 + (pu.scale - 1) * inP * (1 - outP)
            st.s *= k
            st.ty += (k - 1) * Double(phoneH / 2) * 0.92
        }
        let cut = sc.start + sc.duration
        let isLast = i == scenes.count - 1
        switch sc.out {
        case .flip:
            let h = 0.3
            if t >= cut - h && t < cut { let p = (t - (cut - h)) / h; st.ry += .pi / 2 * easeInQuad(p); st.s *= 1 - 0.08 * p }
            if t >= cut && t < cut + h { let p = (t - cut) / h; st.ry += -.pi / 2 * (1 - easeOutQuad(p)); st.s *= 0.92 + 0.08 * p }
        case .zoomThrough:
            if t >= cut - 0.32 && t < cut { let p = (t - (cut - 0.32)) / 0.32; st.s *= 1 + 1.5 * easeInCubic(p); st.alpha *= 1 - easeInQuad(p) }
            if t >= cut && t < cut + 0.5 { let p = (t - cut) / 0.5; st.s *= 0.72 + 0.28 * easeOutBack(p); st.alpha *= clamp(easeOutQuad(p) * 1.4) }
        case .swing:
            if t >= cut - 0.34 && t < cut { let p = (t - (cut - 0.34)) / 0.34; let e = easeInCubic(p); st.tx += -1100 * e; st.ry += -0.65 * p; st.rz += -0.06 * e }
            if t >= cut && t < cut + 0.5 { let p = (t - cut) / 0.5; let e = 1 - easeOutCubic(p); st.tx += 1100 * e; st.ry += 0.65 * e; st.rz += 0.06 * e }
        case .lift:
            if t >= cut - 0.32 && t < cut { let p = (t - (cut - 0.32)) / 0.32; st.ty += -1650 * easeInCubic(p); st.rx += 0.55 * p }
            if t >= cut && t < cut + 0.5 { let p = (t - cut) / 0.5; let e = 1 - easeOutCubic(p); st.ty += 1650 * e; st.rx += -0.55 * e }
        case .quake:
            if t >= cut - 0.26 && t < cut { let p = (t - (cut - 0.26)) / 0.26; st.s *= 1 - 0.1 * easeInQuad(p); st.alpha *= 1 - p }
            if t >= cut && t < cut + 0.4 { let p = (t - cut) / 0.4; st.alpha *= clamp(p * 2.5); st.s *= 0.9 + 0.1 * easeOutBack(p) }
            // The jolt lands as Earthquake Mode turns the screen red (~0.6 s into the clip).
            let jolt = cut + 0.6
            if t >= jolt && t < jolt + 0.95 {
                let p = (t - jolt) / 0.95, decay = pow(1 - p, 1.6)
                st.s *= 1.07 - 0.07 * easeOutCubic(p)
                st.tx += 26 * sin(2 * .pi * 6.5 * p) * decay
                st.ty += 12 * sin(2 * .pi * 8.0 * p + 0.7) * decay
                st.rz += 0.05 * sin(2 * .pi * 5.5 * p + 1.3) * decay
            }
        case .morphToIcon:
            if isLast && t >= cut {
                let p = clamp((t - cut) / 0.6), e = easeInOutCubic(p)
                st.s *= 1 - 0.7 * e
                st.ty += Double(790 - phoneCenterTL.y) * e
                st.alpha *= 1 - clamp((p - 0.45) / 0.55)
            }
        }
    }
    return st
}

// MARK: - Drawing helpers (images are drawn upright; layout below uses bottom-left layer coordinates)

func image(_ w: CGFloat, _ h: CGFloat, _ draw: (CGContext) -> Void) -> CGImage {
    let ctx = CGContext(data: nil, width: Int(w), height: Int(h), bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: h); ctx.scaleBy(x: 1, y: -1)        // draw with a top-left origin
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)
    draw(ctx)
    NSGraphicsContext.restoreGraphicsState()
    return ctx.makeImage()!
}

func headlineFont(_ size: CGFloat) -> NSFont {
    if let name = config.font, let f = NSFont(name: name, size: size) { return f }
    return NSFont.systemFont(ofSize: size, weight: .heavy)
}

/// Two-tone line ([brackets] = orange), centred, shrunk until it fits the canvas width.
func textImage(_ line: String, size: CGFloat = 82, maxWidth: CGFloat = W - 70) -> CGImage {
    func build(_ size: CGFloat) -> NSMutableAttributedString {
        let font = headlineFont(size)
        let s = NSMutableAttributedString()
        var isOrange = false, buf = ""
        func flush() {
            guard !buf.isEmpty else { return }
            s.append(NSAttributedString(string: buf, attributes: [.font: font, .foregroundColor: NSColor(cgColor: isOrange ? orange : ink)!,
                                                                   .kern: ["ja", "ko", "zh-Hant", "ar-SA"].contains(config.lang) ? 0 : -2.2 * size / 82,
                                                                   NSAttributedString.Key(kCTLanguageAttributeName as String): config.lang]))
            buf = ""
        }
        for ch in line { if ch == "[" { flush(); isOrange = true } else if ch == "]" { flush(); isOrange = false } else { buf.append(ch) } }
        flush()
        return s
    }
    var fs = size
    var s = build(fs)
    while s.size().width > maxWidth && fs > 40 { fs -= 2; s = build(fs) }
    let p = NSMutableParagraphStyle(); p.alignment = .center
    s.addAttribute(.paragraphStyle, value: p, range: NSRange(location: 0, length: s.length))
    let h = s.size().height
    return image(W, 110) { _ in s.draw(in: NSRect(x: 10, y: max(0, (110 - h) / 2), width: W - 20, height: h + 2)) }
}

let background = image(W, H) { c in
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let g = CGGradient(colorsSpace: space, colors: [CGColor(srgbRed: 0.985, green: 0.975, blue: 0.960, alpha: 1),
                                                    CGColor(srgbRed: 0.945, green: 0.925, blue: 0.895, alpha: 1)] as CFArray, locations: [0, 1])!
    c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: H), options: [])
    let glow = CGGradient(colorsSpace: space, colors: [orange.copy(alpha: 0.20)!, orange.copy(alpha: 0)!] as CFArray, locations: [0, 1])!
    let center = CGPoint(x: W / 2, y: 1180)
    c.drawRadialGradient(glow, startCenter: center, startRadius: 0, endCenter: center, endRadius: 640, options: [])
}

// Phone body: 8 px margin each side for the buttons.
let bodyMargin: CGFloat = 8
let body = image(phoneW + 2 * bodyMargin, phoneH) { c in
    let r = CGRect(x: bodyMargin, y: 0, width: phoneW, height: phoneH)
    c.setFillColor(CGColor(srgbRed: 0.40, green: 0.39, blue: 0.37, alpha: 1))
    for (y, h) in [(130.0, 70.0), (230.0, 110.0), (365.0, 110.0)] { c.fill(CGRect(x: bodyMargin - 5, y: y, width: 7, height: h)) }
    c.fill(CGRect(x: bodyMargin + phoneW - 2, y: 300, width: 7, height: 160))
    let path = CGPath(roundedRect: r, cornerWidth: screenRadius + bezel, cornerHeight: screenRadius + bezel, transform: nil)
    c.addPath(path); c.setFillColor(CGColor(srgbRed: 0.07, green: 0.07, blue: 0.08, alpha: 1)); c.fillPath()
    c.addPath(CGPath(roundedRect: r.insetBy(dx: 1.5, dy: 1.5), cornerWidth: screenRadius + bezel - 1.5, cornerHeight: screenRadius + bezel - 1.5, transform: nil))
    c.setStrokeColor(CGColor(srgbRed: 0.58, green: 0.56, blue: 0.53, alpha: 1)); c.setLineWidth(3); c.strokePath()
}

let iconImage: CGImage = {
    let ns = NSImage(contentsOfFile: iconPath)!
    var rect = CGRect(x: 0, y: 0, width: 1024, height: 1024)
    return ns.cgImage(forProposedRect: &rect, context: nil, hints: nil)!
}()
let titleImage: CGImage = {
    let f = NSFont.systemFont(ofSize: 96, weight: .heavy)
    let t = NSMutableAttributedString(string: "SafeZone ", attributes: [.font: f, .foregroundColor: NSColor(cgColor: ink)!, .kern: -2.5])
    t.append(NSAttributedString(string: "AR", attributes: [.font: f, .foregroundColor: NSColor(cgColor: orange)!, .kern: -2.5]))
    let p = NSMutableParagraphStyle(); p.alignment = .center
    t.addAttribute(.paragraphStyle, value: p, range: NSRange(location: 0, length: t.length))
    return image(W, 110) { _ in t.draw(in: NSRect(x: 10, y: 0, width: W - 20, height: 110)) }
}()
let taglineImage = image(W, 70) { _ in
    let p = NSMutableParagraphStyle(); p.alignment = .center
    var size: CGFloat = 46
    func attr(_ size: CGFloat) -> NSAttributedString {
        let tagFont = config.font.map { $0.hasPrefix("Hiragino") ? "HiraginoSans-W6" : $0.hasPrefix("AppleSDGothicNeo") ? "AppleSDGothicNeo-SemiBold" : $0 }
        let font = tagFont.flatMap { NSFont(name: $0, size: size) } ?? NSFont.systemFont(ofSize: size, weight: .semibold)
        return NSAttributedString(string: config.tagline, attributes: [.font: font, .foregroundColor: NSColor(white: 0.35, alpha: 1), .paragraphStyle: p,
                                                                      NSAttributedString.Key(kCTLanguageAttributeName as String): config.lang])
    }
    var a = attr(size)
    while a.size().width > W - 80 && size > 28 { size -= 2; a = attr(size) }
    a.draw(in: NSRect(x: 0, y: 4, width: W, height: 66))
}

// MARK: - Layers (bottom-left coordinates: yBL = H - yTL - height)

func blRect(x: CGFloat, yTop: CGFloat, w: CGFloat, h: CGFloat) -> CGRect { CGRect(x: x, y: H - yTop - h, width: w, height: h) }

let parent = CALayer(); parent.frame = CGRect(x: 0, y: 0, width: W, height: H)
let bgLayer = CALayer(); bgLayer.frame = parent.bounds; bgLayer.contents = background; parent.addSublayer(bgLayer)

let stage = CALayer(); stage.frame = parent.bounds
var persp = CATransform3DIdentity; persp.m34 = -1.0 / 1700
stage.sublayerTransform = persp
parent.addSublayer(stage)

let phone = CALayer()
phone.frame = blRect(x: phoneX, yTop: phoneTop, w: phoneW, h: phoneH)
phone.allowsGroupOpacity = true
stage.addSublayer(phone)

let shadow = CALayer()
shadow.frame = phone.bounds
shadow.shadowPath = CGPath(roundedRect: phone.bounds.insetBy(dx: 18, dy: 10), cornerWidth: 100, cornerHeight: 100, transform: nil)
shadow.shadowColor = CGColor(gray: 0, alpha: 1)
shadow.shadowOpacity = 0.30
shadow.shadowRadius = 34
shadow.shadowOffset = CGSize(width: 0, height: -38)     // downward only — no haze above the phone
phone.addSublayer(shadow)

let bodyLayer = CALayer()
bodyLayer.frame = CGRect(x: -bodyMargin, y: 0, width: phoneW + 2 * bodyMargin, height: phoneH)
bodyLayer.contents = body
phone.addSublayer(bodyLayer)

let screen = CALayer()
screen.frame = CGRect(x: bezel, y: bezel, width: screenW, height: screenH)
screen.cornerRadius = screenRadius
screen.masksToBounds = true
screen.backgroundColor = CGColor(gray: 0, alpha: 1)
phone.addSublayer(screen)
let videoLayer = CALayer()
videoLayer.frame = screen.bounds
screen.addSublayer(videoLayer)

// End card
let iconSize: CGFloat = 300
let iconCenterTL = CGPoint(x: W / 2, y: 790)
let iconShadow = CALayer()
iconShadow.frame = blRect(x: iconCenterTL.x - iconSize / 2, yTop: iconCenterTL.y - iconSize / 2, w: iconSize, h: iconSize)
iconShadow.shadowPath = CGPath(roundedRect: iconShadow.bounds, cornerWidth: 68, cornerHeight: 68, transform: nil)
iconShadow.shadowOpacity = 0.25; iconShadow.shadowRadius = 26; iconShadow.shadowOffset = CGSize(width: 0, height: -22)
let icon = CALayer(); icon.frame = iconShadow.bounds; icon.contents = iconImage; icon.cornerRadius = 68; icon.masksToBounds = true
iconShadow.addSublayer(icon)
parent.addSublayer(iconShadow)
let title = CALayer(); title.frame = blRect(x: 0, yTop: 990, w: W, h: 110); title.contents = titleImage; parent.addSublayer(title)
let tagline = CALayer(); tagline.frame = blRect(x: 0, yTop: 1100, w: W, h: 70); tagline.contents = taglineImage; parent.addSublayer(tagline)

// MARK: - Keyframe animation helpers

let frameCount = Int((total * fps).rounded()) + 1
let keyTimes = (0..<frameCount).map { NSNumber(value: Double($0) / Double(frameCount - 1)) }

func animate(_ layer: CALayer, _ keyPath: String, _ value: (Double) -> Any) {
    let a = CAKeyframeAnimation(keyPath: keyPath)
    a.values = (0..<frameCount).map { value(Double($0) / fps) }
    a.keyTimes = keyTimes
    a.duration = total
    a.beginTime = AVCoreAnimationBeginTimeAtZero
    a.isRemovedOnCompletion = false
    a.fillMode = .both
    a.calculationMode = .linear
    layer.add(a, forKey: keyPath)
}

func transform(tx: Double, ty: Double, s: Double, rx: Double = 0, ry: Double = 0, rz: Double = 0) -> NSValue {
    var m = CATransform3DMakeScale(CGFloat(s), CGFloat(s), 1)
    m = CATransform3DConcat(m, CATransform3DMakeRotation(CGFloat(rx), 1, 0, 0))
    m = CATransform3DConcat(m, CATransform3DMakeRotation(CGFloat(ry), 0, 1, 0))
    m = CATransform3DConcat(m, CATransform3DMakeRotation(CGFloat(rz), 0, 0, 1))
    m = CATransform3DConcat(m, CATransform3DMakeTranslation(CGFloat(tx), CGFloat(-ty), 0))   // ty is top-left (down = +)
    return NSValue(caTransform3D: m)
}

// Phone
let states = (0..<frameCount).map { phoneState(Double($0) / fps) }
animate(phone, "transform") { t in let s = states[Int((t * fps).rounded())]; return transform(tx: s.tx, ty: s.ty, s: s.s, rx: s.rx, ry: s.ry, rz: -s.rz) }
animate(phone, "opacity") { t in NSNumber(value: states[Int((t * fps).rounded())].alpha) }

// Headlines: each line slides up and fades in with a stagger, and leaves upward before the cut.
for (i, sc) in scenes.enumerated() {
    let lines = sc.headline.components(separatedBy: "|")
    let cut = sc.start + sc.duration
    for (k, line) in lines.enumerated() {
        let layer = CALayer()
        let yTop = (lines.count == 1 ? 175 : 120 + CGFloat(k) * 100) - 4
        layer.frame = blRect(x: 0, yTop: yTop, w: W, h: 110)
        layer.contents = textImage(line)
        parent.addSublayer(layer)
        let inStart = (i == 0 ? 0.25 : sc.start + 0.12) + 0.08 * Double(k)
        let outStart = cut - (sc.out == .lift ? 0.5 : 0.3) + 0.05 * Double(k)
        animate(layer, "opacity") { t in
            NSNumber(value: easeOutQuad(clamp((t - inStart) / 0.35)) * (1 - easeInQuad(clamp((t - outStart) / 0.22))))
        }
        animate(layer, "transform") { t in
            let dy = -42 * (1 - easeOutCubic(clamp((t - inStart) / 0.45))) + 34 * easeInQuad(clamp((t - outStart) / 0.25))
            return NSValue(caTransform3D: CATransform3DMakeTranslation(0, CGFloat(dy), 0))
        }
    }
}

// End card: the icon grows out of the shrinking phone, then the name and tagline rise in.
let iconIn = endStart + 0.32
animate(iconShadow, "opacity") { t in NSNumber(value: clamp((t - iconIn) / 0.2)) }
animate(iconShadow, "transform") { t in
    let p = clamp((t - iconIn) / 0.55)
    let s = 0.55 + 0.45 * easeOutBack(p)
    let dy = (1 - easeOutCubic(p)) * 40
    return NSValue(caTransform3D: CATransform3DConcat(CATransform3DMakeScale(CGFloat(s), CGFloat(s), 1), CATransform3DMakeTranslation(0, CGFloat(-dy), 0)))
}
for (layer, delay) in [(title, 0.55), (tagline, 0.68)] {
    let start = endStart + delay
    animate(layer, "opacity") { t in NSNumber(value: easeOutQuad(clamp((t - start) / 0.35))) }
    animate(layer, "transform") { t in NSValue(caTransform3D: CATransform3DMakeTranslation(0, CGFloat(-40 * (1 - easeOutCubic(clamp((t - start) / 0.45)))), 0)) }
}

// MARK: - Export

let videoComposition = AVMutableVideoComposition()
videoComposition.renderSize = CGSize(width: W, height: H)
videoComposition.frameDuration = CMTime(value: 1, timescale: 30)
let instruction = AVMutableVideoCompositionInstruction()
instruction.timeRange = CMTimeRange(start: .zero, duration: composition.duration)
let layerInstruction = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
layerInstruction.setTransform(CGAffineTransform(scaleX: W / naturalSize.width, y: H / naturalSize.height), at: .zero)
instruction.layerInstructions = [layerInstruction]
videoComposition.instructions = [instruction]
videoComposition.animationTool = AVVideoCompositionCoreAnimationTool(postProcessingAsVideoLayer: videoLayer, in: parent)

let outURL = URL(fileURLWithPath: outPath)
try? FileManager.default.removeItem(at: outURL)
let export = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality)!
export.videoComposition = videoComposition
try await export.export(to: outURL, as: .mov)
print("wrote \(outPath)")
