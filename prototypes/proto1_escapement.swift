import Foundation
import AVFoundation
import CoreVideo
import CoreGraphics
import Metal
import AppKit

// Analytical SwiftUI-compatible spring evaluation (duration, bounce)
struct SpringModel {
    let duration: Double
    let bounce: Double

    var omega: Double { (2.0 * Double.pi) / max(0.05, duration) }
    var zeta: Double { max(0.05, 1.0 - bounce) }

    /// Unit step response x(t) from 0 to 1 for t >= 0.
    func position(at t: Double) -> Double {
        if t <= 0 { return 0 }
        let wn = omega
        let z = zeta
        if z < 0.9999 {
            let wd = wn * sqrt(1.0 - z * z)
            let decay = exp(-z * wn * t)
            return 1.0 - decay * (cos(wd * t) + (z / sqrt(1.0 - z * z)) * sin(wd * t))
        } else if abs(z - 1.0) <= 0.0001 {
            return 1.0 - exp(-wn * t) * (1.0 + wn * t)
        } else {
            let s = sqrt(z * z - 1.0)
            let r1 = -wn * (z - s)
            let r2 = -wn * (z + s)
            let c1 = r2 / (r2 - r1)
            let c2 = -r1 / (r2 - r1)
            return 1.0 - (c1 * exp(r1 * t) + c2 * exp(r2 * t))
        }
    }
}

func synthesizeTestVideo(to url: URL, truth: SpringModel, startTime: Double) throws {
    try? FileManager.default.removeItem(at: url)
    let width = 640
    let height = 360
    let fps: Int32 = 60
    let frameCount = 90

    let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
    let videoSettings: [String: Any] = [
        AVVideoCodecKey: AVVideoCodecType.h264,
        AVVideoWidthKey: width,
        AVVideoHeightKey: height,
        AVVideoCompressionPropertiesKey: [
            AVVideoAverageBitRateKey: 3_500_000,
            AVVideoMaxKeyFrameIntervalKey: 30
        ]
    ]
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    input.expectsMediaDataInRealTime = false

    let attrs: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width,
        kCVPixelBufferHeightKey as String: height
    ]
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: attrs)
    guard writer.canAdd(input) else { throw NSError(domain: "Proto1", code: 1) }
    writer.add(input)
    guard writer.startWriting() else { throw writer.error ?? NSError(domain: "Proto1", code: 2) }
    writer.startSession(atSourceTime: .zero)

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

    for frame in 0..<frameCount {
        while !input.isReadyForMoreMediaData {
            Thread.sleep(forTimeInterval: 0.002)
        }
        guard let pool = adaptor.pixelBufferPool else { throw NSError(domain: "Proto1", code: 3) }
        var pbOut: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pbOut) == kCVReturnSuccess, let pb = pbOut else {
            throw NSError(domain: "Proto1", code: 4)
        }
        CVPixelBufferLockBaseAddress(pb, [])
        if let base = CVPixelBufferGetBaseAddress(pb) {
            let bpr = CVPixelBufferGetBytesPerRow(pb)
            if let ctx = CGContext(
                data: base,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bpr,
                space: colorSpace,
                bitmapInfo: bitmapInfo
            ) {
                // Dark drafting-surface background
                ctx.setFillColor(red: 0.10, green: 0.105, blue: 0.115, alpha: 1.0)
                ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

                let t = Double(frame) / Double(fps)
                let p = truth.position(at: t - startTime)
                let cardX = 80.0 + p * 360.0
                let cardRect = CGRect(x: cardX, y: 140.0, width: 120.0, height: 80.0)
                let path = CGPath(roundedRect: cardRect, cornerWidth: 14, cornerHeight: 14, transform: nil)
                ctx.addPath(path)
                ctx.setFillColor(red: 0.94, green: 0.54, blue: 0.22, alpha: 1.0)
                ctx.fillPath()
            }
        }
        CVPixelBufferUnlockBaseAddress(pb, [])
        let pts = CMTime(value: CMTimeValue(frame), timescale: fps)
        guard adaptor.append(pb, withPresentationTime: pts) else {
            throw writer.error ?? NSError(domain: "Proto1", code: 5)
        }
    }

    input.markAsFinished()
    let sem = DispatchSemaphore(value: 0)
    writer.finishWriting { sem.signal() }
    sem.wait()
    if writer.status != .completed {
        throw writer.error ?? NSError(domain: "Proto1", code: 6)
    }
}

func trackCardCentroids(from url: URL) throws -> [(t: Double, x: Double)] {
    let asset = AVURLAsset(url: url)
    let tracks = asset.tracks(withMediaType: .video)
    guard let track = tracks.first else { throw NSError(domain: "Proto1", code: 10) }

    let reader = try AVAssetReader(asset: asset)
    let outputSettings: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
    ]
    let output = AVAssetReaderTrackOutput(track: track, outputSettings: outputSettings)
    output.alwaysCopiesSampleData = false
    guard reader.canAdd(output) else { throw NSError(domain: "Proto1", code: 11) }
    reader.add(output)
    guard reader.startReading() else { throw reader.error ?? NSError(domain: "Proto1", code: 12) }

    var samples: [(Double, Double)] = []
    var bgRGB: (Double, Double, Double) = (25.5, 26.8, 29.3)
    var firstFrame = true

    while let sb = output.copyNextSampleBuffer() {
        let pts = CMSampleBufferGetPresentationTimeStamp(sb).seconds
        guard let pb = CMSampleBufferGetImageBuffer(sb) else { continue }
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { continue }
        let width = CVPixelBufferGetWidth(pb)
        let height = CVPixelBufferGetHeight(pb)
        let bpr = CVPixelBufferGetBytesPerRow(pb)
        let ptr = base.assumingMemoryBound(to: UInt8.self)

        if firstFrame {
            // Sample top-left background corner
            bgRGB = (Double(ptr[2]), Double(ptr[1]), Double(ptr[0]))
            firstFrame = false
        }

        var sumX = 0.0
        var sumW = 0.0
        for y in stride(from: 80, to: min(height, 280), by: 2) {
            let row = ptr + y * bpr
            for x in 0..<width {
                let b = Double(row[x * 4 + 0])
                let g = Double(row[x * 4 + 1])
                let r = Double(row[x * 4 + 2])
                let diff = abs(r - bgRGB.0) + abs(g - bgRGB.1) + abs(b - bgRGB.2)
                if diff > 60.0 {
                    sumX += Double(x) * diff
                    sumW += diff
                }
            }
        }
        if sumW > 100.0 {
            samples.append((pts, sumX / sumW))
        }
    }
    return samples
}

func fitSpring(samples: [(t: Double, y: Double)]) -> (duration: Double, bounce: Double, startTime: Double, rmse: Double, r2: Double) {
    func loss(_ duration: Double, _ bounce: Double, _ startTime: Double) -> Double {
        if duration < 0.08 || duration > 2.5 || bounce < -0.5 || bounce > 0.85 || startTime < -0.05 || startTime > 0.45 {
            return 1e9
        }
        let m = SpringModel(duration: duration, bounce: bounce)
        var sse = 0.0
        for s in samples {
            let err = m.position(at: s.t - startTime) - s.y
            sse += err * err
        }
        return sse / Double(samples.count)
    }

    // Coarse grid search
    var best = (d: 0.4, b: 0.0, t0: 0.0, mse: Double.greatestFiniteMagnitude)
    for d in stride(from: 0.15, through: 1.2, by: 0.05) {
        for b in stride(from: -0.2, through: 0.7, by: 0.1) {
            for t0 in stride(from: 0.0, through: 0.25, by: 0.02) {
                let mse = loss(d, b, t0)
                if mse < best.mse {
                    best = (d, b, t0, mse)
                }
            }
        }
    }

    // Nelder-Mead refinement in 3D: [duration, bounce, startTime]
    var simplex: [[Double]] = [
        [best.d, best.b, best.t0],
        [best.d + 0.05, best.b, best.t0],
        [best.d, best.b + 0.08, best.t0],
        [best.d, best.b, best.t0 + 0.02]
    ]
    func f(_ p: [Double]) -> Double { loss(p[0], p[1], p[2]) }

    for _ in 0..<250 {
        simplex.sort { f($0) < f($1) }
        let b0 = simplex[0]
        let worst = simplex[3]
        var c = [0.0, 0.0, 0.0]
        for i in 0..<3 {
            for j in 0..<3 { c[j] += simplex[i][j] / 3.0 }
        }
        let refl = [0, 1, 2].map { c[$0] + 1.0 * (c[$0] - worst[$0]) }
        let fr = f(refl)
        if fr < f(b0) {
            let expPt = [0, 1, 2].map { c[$0] + 2.0 * (refl[$0] - c[$0]) }
            simplex[3] = f(expPt) < fr ? expPt : refl
        } else if fr < f(simplex[2]) {
            simplex[3] = refl
        } else {
            let con = [0, 1, 2].map { c[$0] + 0.5 * (worst[$0] - c[$0]) }
            if f(con) < f(worst) {
                simplex[3] = con
            } else {
                for i in 1..<4 {
                    simplex[i] = [0, 1, 2].map { b0[$0] + 0.5 * (simplex[i][$0] - b0[$0]) }
                }
            }
        }
    }
    simplex.sort { f($0) < f($1) }
    let p = simplex[0]
    let mse = f(p)
    let meanY = samples.map(\.y).reduce(0, +) / Double(samples.count)
    let sst = samples.map { pow($0.y - meanY, 2) }.reduce(0, +) / Double(samples.count)
    let r2 = sst > 1e-12 ? 1.0 - (mse / sst) : 0.0
    return (p[0], p[1], p[2], sqrt(mse), r2)
}

print("=== PROTOTYPE 1: ESCAPEMENT (SPRING PHYSICS & VIDEO REVERSE-ENG) ===")
let tStart = CFAbsoluteTimeGetCurrent()
let truth = SpringModel(duration: 0.52, bounce: 0.35)
let truthStartTime = 0.10
let videoURL = URL(fileURLWithPath: "/tmp/escapement_test.mov")

do {
    try synthesizeTestVideo(to: videoURL, truth: truth, startTime: truthStartTime)
    let tSynth = CFAbsoluteTimeGetCurrent()
    let raw = try trackCardCentroids(from: videoURL)
    let tTrack = CFAbsoluteTimeGetCurrent()

    guard let x0 = raw.first?.x else { throw NSError(domain: "Proto1", code: 20) }
    // Estimate final resting X from last 8 frames
    let tail = raw.suffix(8).map(\.x)
    let x1 = tail.reduce(0, +) / Double(tail.count)
    let span = x1 - x0
    let normalized = raw.map { (t: $0.t, y: ($0.x - x0) / span) }
    let fit = fitSpring(samples: normalized)
    let tFit = CFAbsoluteTimeGetCurrent()

    print("FRAMES_TRACKED=\(raw.count)")
    print(String(format: "GROUND_TRUTH duration=%.3f bounce=%.3f startTime=%.3f", truth.duration, truth.bounce, truthStartTime))
    print(String(format: "RECOVERED    duration=%.3f bounce=%.3f startTime=%.3f", fit.duration, fit.bounce, fit.startTime))
    print(String(format: "ERRORS       dDur=%.4f dBounce=%.4f dStart=%.4f RMSE=%.5f R2=%.6f",
                 abs(fit.duration - truth.duration),
                 abs(fit.bounce - truth.bounce),
                 abs(fit.startTime - truthStartTime),
                 fit.rmse,
                 fit.r2))
    print(String(format: "TIMINGS_MS   synth=%.1f track=%.1f fit=%.1f total=%.1f",
                 (tSynth - tStart) * 1000,
                 (tTrack - tSynth) * 1000,
                 (tFit - tTrack) * 1000,
                 (tFit - tStart) * 1000))

    // Verify Metal shader compilation for phase portrait / displacement curve
    if let dev = MTLCreateSystemDefaultDevice() {
        let src = """
        #include <metal_stdlib>
        using namespace metal;
        float2 springPhase(float t, float wn, float zeta) {
            float wd = wn * sqrt(max(1e-4, 1.0 - zeta * zeta));
            float env = exp(-zeta * wn * t);
            float x = 1.0 - env * (cos(wd * t) + (zeta / sqrt(max(1e-4, 1.0 - zeta * zeta))) * sin(wd * t));
            float v = env * (wn / sqrt(max(1e-4, 1.0 - zeta * zeta))) * sin(wd * t);
            return float2(x, v);
        }
        kernel void eval_phase(device float2 *out [[buffer(0)]], constant float2 &params [[buffer(1)]], uint id [[thread_position_in_grid]]) {
            float t = float(id) / 256.0;
            out[id] = springPhase(t, params.x, params.y);
        }
        """
        let lib = try dev.makeLibrary(source: src, options: nil)
        print("METAL_SHADER_COMPILE=\(lib.makeFunction(name: "eval_phase") != nil ? "OK" : "FAIL")")
    } else {
        print("METAL_SHADER_COMPILE=NO_DEVICE")
    }

    // Verify haptics API + AVAudioEngine init
    _ = NSHapticFeedbackManager.defaultPerformer
    let audio = AVAudioEngine()
    print("HAPTICS_API=OK")
    print("AUDIO_ENGINE_INIT=\(audio.outputNode.outputFormat(forBus: 0).sampleRate)Hz")
    print("STATUS=OK")
} catch {
    print("STATUS=FAIL error=\(error)")
    exit(1)
}
