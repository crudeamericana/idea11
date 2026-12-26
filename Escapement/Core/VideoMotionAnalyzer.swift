import Foundation
import AVFoundation
import CoreVideo
import CoreGraphics
import AppKit

enum TrackingAxis: String, CaseIterable, Identifiable, Sendable {
    case auto = "Auto"
    case horizontal = "X Axis"
    case vertical = "Y Axis"

    var id: String { rawValue }
}

enum SampleClipKind: String, CaseIterable, Identifiable, Sendable {
    case sheetPop = "macOS Sheet Pop"
    case islandBounce = "Dynamic Island"
    case heavyDrawer = "Heavy Drawer"

    var id: String { rawValue }

    var filename: String {
        switch self {
        case .sheetPop: return "sample-sheet-pop.mov"
        case .islandBounce: return "sample-island-bounce.mov"
        case .heavyDrawer: return "sample-heavy-drawer.mov"
        }
    }

    var truth: SpringParameters {
        switch self {
        case .sheetPop: return SpringParameters(duration: 0.48, bounce: 0.22)
        case .islandBounce: return SpringParameters(duration: 0.56, bounce: 0.38)
        case .heavyDrawer: return SpringParameters(duration: 0.68, bounce: -0.10)
        }
    }

    var isVertical: Bool {
        self == .sheetPop
    }

    var subtitle: String {
        switch self {
        case .sheetPop: return "Vertical · 0.48s · +0.22"
        case .islandBounce: return "Horizontal · 0.56s · +0.38"
        case .heavyDrawer: return "Horizontal · 0.68s · -0.10"
        }
    }
}

struct TrackedPoint: Identifiable, Equatable, Sendable {
    let id: Int
    let time: Double
    let normalizedValue: Double
}

struct VideoFitResult: Sendable {
    let clipName: String
    let fps: Double
    let frameCount: Int
    let durationSeconds: Double
    let axisUsed: String
    let rawSamples: [TrackedPoint]
    let fittedParams: SpringParameters
    let startTime: Double
    let rmse: Double
    let r2: Double
    let previewFramePNG: Data?
    let trackedCrosshairNormalized: CGPoint?
    let peakFrameIndex: Int
    let processingMillis: Double
}

enum VideoAnalysisError: LocalizedError, Sendable {
    case unreadableFile(String)
    case noVideoTrack
    case tooFewFrames
    case insufficientMotion
    case synthesisFailed(String)

    var errorDescription: String? {
        switch self {
        case .unreadableFile(let name):
            return "Could not open “\(name)”. Choose a valid .mov, .mp4, or .m4v screen recording."
        case .noVideoTrack:
            return "This file does not contain a readable video track."
        case .tooFewFrames:
            return "The clip is too short to fit a spring (needs at least 12 frames)."
        case .insufficientMotion:
            return "No distinct moving object was detected. Try a shorter clip with a clear start and end position."
        case .synthesisFailed(let reason):
            return "Could not synthesize sample clip: \(reason)"
        }
    }
}

enum VideoMotionAnalyzer: Sendable {
    private struct RawFrameCentroid: Sendable {
        let time: Double
        let cx: Double
        let cy: Double
        let width: Int
        let height: Int
        let weight: Double
    }

    static func analyze(
        url: URL,
        preferredAxis: TrackingAxis = .auto
    ) async throws -> VideoFitResult {
        let startClock = CFAbsoluteTimeGetCurrent()
        let clipName = url.lastPathComponent
        guard FileManager.default.isReadableFile(atPath: url.path) else {
            throw VideoAnalysisError.unreadableFile(clipName)
        }

        // Load and decode frames on a background executor (avoids non-Sendable AVAssetTrack capture in Swift 6)
        let decoded = try await Task.detached(priority: .userInitiated) { () throws -> (fps: Double, centroids: [RawFrameCentroid], previewData: Data?, peakIndex: Int, crosshair: CGPoint?) in
            let asset = AVURLAsset(url: url)
            let tracks: [AVAssetTrack]
            do {
                tracks = try await asset.loadTracks(withMediaType: .video)
            } catch {
                throw VideoAnalysisError.unreadableFile(clipName)
            }
            guard let track = tracks.first else {
                throw VideoAnalysisError.noVideoTrack
            }

            let nominalFPS = Double(try await track.load(.nominalFrameRate))
            let fps = nominalFPS > 1.0 ? nominalFPS : 60.0

            let reader = try AVAssetReader(asset: asset)
            let outputSettings: [String: Any] = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
            ]
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: outputSettings)
            output.alwaysCopiesSampleData = false
            guard reader.canAdd(output) else {
                throw VideoAnalysisError.unreadableFile(clipName)
            }
            reader.add(output)
            guard reader.startReading() else {
                throw VideoAnalysisError.unreadableFile(clipName)
            }

            var centroids: [RawFrameCentroid] = []
            var bgRGB: (Double, Double, Double) = (26.0, 26.0, 28.0)
            var firstFrame = true
            var maxFrameBytes = 300
            var peakSnapshot: Data?
            var peakDisp = -1.0
            var peakIdx = 0
            var peakCrosshair: CGPoint?
            var anchor: (Double, Double) = (0, 0)
            var frameIndex = 0

            while let sb = output.copyNextSampleBuffer(), maxFrameBytes > 0 {
                maxFrameBytes -= 1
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
                    // Sample average of 4 corners for robust background color estimation
                    let ptsC = [(4, 4), (max(0, width - 5), 4), (4, max(0, height - 5)), (max(0, width - 5), max(0, height - 5))]
                    var sr = 0.0, sg = 0.0, sbSum = 0.0
                    for (px, py) in ptsC {
                        let row = ptr + py * bpr
                        sbSum += Double(row[px * 4 + 0])
                        sg += Double(row[px * 4 + 1])
                        sr += Double(row[px * 4 + 2])
                    }
                    bgRGB = (sr / 4.0, sg / 4.0, sbSum / 4.0)
                }

                let stepY = max(1, height / 180)
                let stepX = max(1, width / 320)
                var sumX = 0.0
                var sumY = 0.0
                var sumW = 0.0

                for y in stride(from: 0, to: height, by: stepY) {
                    let row = ptr + y * bpr
                    for x in stride(from: 0, to: width, by: stepX) {
                        let b = Double(row[x * 4 + 0])
                        let g = Double(row[x * 4 + 1])
                        let r = Double(row[x * 4 + 2])
                        let diff = abs(r - bgRGB.0) + abs(g - bgRGB.1) + abs(b - bgRGB.2)
                        if diff > 55.0 {
                            sumX += Double(x) * diff
                            sumY += Double(y) * diff
                            sumW += diff
                        }
                    }
                }

                if sumW > 120.0 {
                    let cx = sumX / sumW
                    let cy = sumY / sumW
                    if firstFrame {
                        anchor = (cx, cy)
                    }
                    centroids.append(RawFrameCentroid(time: pts, cx: cx, cy: cy, width: width, height: height, weight: sumW))
                    let disp = hypot(cx - anchor.0, cy - anchor.1)
                    if disp > peakDisp {
                        peakDisp = disp
                        peakIdx = frameIndex
                        peakCrosshair = CGPoint(x: cx / Double(max(1, width)), y: cy / Double(max(1, height)))
                        peakSnapshot = Self.encodePreviewPNG(ptr: ptr, width: width, height: height, bytesPerRow: bpr)
                    }
                }

                firstFrame = false
                frameIndex += 1
            }
            return (fps, centroids, peakSnapshot, peakIdx, peakCrosshair)
        }.value

        let fps = decoded.fps
        guard decoded.centroids.count >= 12 else {
            throw VideoAnalysisError.tooFewFrames
        }

        let xs = decoded.centroids.map(\.cx)
        let ys = decoded.centroids.map(\.cy)
        let rangeX = (xs.max() ?? 0) - (xs.min() ?? 0)
        let rangeY = (ys.max() ?? 0) - (ys.min() ?? 0)

        let useHorizontal: Bool
        switch preferredAxis {
        case .horizontal: useHorizontal = true
        case .vertical: useHorizontal = false
        case .auto: useHorizontal = rangeX >= rangeY
        }

        let activeSpan = useHorizontal ? rangeX : rangeY
        guard activeSpan > 8.0 else {
            throw VideoAnalysisError.insufficientMotion
        }

        let values = useHorizontal ? xs : ys
        let times = decoded.centroids.map(\.time)
        let tBase = times[0]
        let x0 = values.prefix(3).reduce(0, +) / Double(min(3, values.count))
        let tailCount = min(8, values.count)
        let x1 = values.suffix(tailCount).reduce(0, +) / Double(tailCount)
        let signedSpan = x1 - x0
        guard abs(signedSpan) > 6.0 else {
            throw VideoAnalysisError.insufficientMotion
        }

        let normalized: [(t: Double, y: Double)] = zip(times, values).map { (t: $0 - tBase, y: ($1 - x0) / signedSpan) }
        let fit = fitSpring(samples: normalized)
        let trackedPoints = normalized.enumerated().map { TrackedPoint(id: $0.offset, time: $0.element.t, normalizedValue: $0.element.y) }
        let elapsedMS = (CFAbsoluteTimeGetCurrent() - startClock) * 1000.0
        let totalDur = max(0.05, (times.last ?? tBase) - tBase)

        return VideoFitResult(
            clipName: clipName,
            fps: fps,
            frameCount: decoded.centroids.count,
            durationSeconds: totalDur,
            axisUsed: useHorizontal ? "Horizontal (X)" : "Vertical (Y)",
            rawSamples: trackedPoints,
            fittedParams: SpringParameters(duration: fit.duration, bounce: fit.bounce, mass: 1.0, initialVelocity: 0.0),
            startTime: fit.startTime,
            rmse: fit.rmse,
            r2: fit.r2,
            previewFramePNG: decoded.previewData,
            trackedCrosshairNormalized: decoded.crosshair,
            peakFrameIndex: decoded.peakIndex,
            processingMillis: elapsedMS
        )
    }

    private static func fitSpring(
        samples: [(t: Double, y: Double)]
    ) -> (duration: Double, bounce: Double, startTime: Double, rmse: Double, r2: Double) {
        let maxT = max(0.4, samples.last?.t ?? 1.0)
        func loss(_ duration: Double, _ bounce: Double, _ startTime: Double) -> Double {
            if duration < 0.08 || duration > 2.50 || bounce < -0.55 || bounce > 0.85 || startTime < -0.05 || startTime > maxT * 0.55 {
                return 1e9
            }
            let p = SpringParameters(duration: duration, bounce: bounce)
            var sse = 0.0
            for s in samples {
                let pred = SpringSolver.state(at: s.t - startTime, from: 0.0, velocity: 0.0, target: 1.0, params: p).position
                let err = pred - s.y
                sse += err * err
            }
            return sse / Double(samples.count)
        }

        // Coarse global search
        var best = (d: 0.45, b: 0.1, t0: 0.0, mse: Double.greatestFiniteMagnitude)
        let t0Limit = min(0.32, maxT * 0.30)
        for d in stride(from: 0.14, through: 1.25, by: 0.06) {
            for b in stride(from: -0.30, through: 0.72, by: 0.12) {
                for t0 in stride(from: 0.0, through: t0Limit, by: 0.025) {
                    let mse = loss(d, b, t0)
                    if mse < best.mse {
                        best = (d, b, t0, mse)
                    }
                }
            }
        }

        // Nelder-Mead simplex refinement in [duration, bounce, startTime]
        var simplex: [[Double]] = [
            [best.d, best.b, best.t0],
            [best.d + 0.05, best.b, best.t0],
            [best.d, best.b + 0.08, best.t0],
            [best.d, best.b, best.t0 + 0.02]
        ]
        func f(_ v: [Double]) -> Double { loss(v[0], v[1], v[2]) }

        for _ in 0..<260 {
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
        let opt = simplex[0]
        let mse = f(opt)
        let meanY = samples.map(\.y).reduce(0, +) / Double(samples.count)
        let sst = samples.map { pow($0.y - meanY, 2) }.reduce(0, +) / Double(samples.count)
        let r2 = sst > 1e-12 ? max(0.0, 1.0 - (mse / sst)) : 0.0
        return (opt[0], opt[1], opt[2], sqrt(mse), r2)
    }

    private static func encodePreviewPNG(ptr: UnsafePointer<UInt8>, width: Int, height: Int, bytesPerRow: Int) -> Data? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: width * 4,
            bitsPerPixel: 32
        ), let dst = rep.bitmapData else { return nil }

        for y in 0..<height {
            let srcRow = ptr + y * bytesPerRow
            let dstRow = dst + y * width * 4
            for x in 0..<width {
                dstRow[x * 4 + 0] = srcRow[x * 4 + 2]
                dstRow[x * 4 + 1] = srcRow[x * 4 + 1]
                dstRow[x * 4 + 2] = srcRow[x * 4 + 0]
                dstRow[x * 4 + 3] = 255
            }
        }
        return rep.representation(using: .png, properties: [:])
    }

    /// Synthesizes a genuine 60fps H.264 .mov sample clip for instant 1-click Reverse-Engineer demos & tests.
    static func synthesizeSampleClip(
        params: SpringParameters,
        isVertical: Bool,
        startTime: Double = 0.10,
        frameCount: Int = 90,
        isStatic: Bool = false,
        to outputURL: URL
    ) async throws {
        try await Task.detached(priority: .userInitiated) {
            try? FileManager.default.removeItem(at: outputURL)
            let width = 640
            let height = 360
            let fps: Int32 = 60

            let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mov)
            let videoSettings: [String: Any] = [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: width,
                AVVideoHeightKey: height,
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: 3_200_000,
                    AVVideoMaxKeyFrameIntervalKey: 30
                ]
            ]
            let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
            input.expectsMediaDataInRealTime = false

            let adaptor = AVAssetWriterInputPixelBufferAdaptor(
                assetWriterInput: input,
                sourcePixelBufferAttributes: [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                    kCVPixelBufferWidthKey as String: width,
                    kCVPixelBufferHeightKey as String: height
                ]
            )
            guard writer.canAdd(input) else {
                throw VideoAnalysisError.synthesisFailed("Cannot add video input")
            }
            writer.add(input)
            guard writer.startWriting() else {
                throw VideoAnalysisError.synthesisFailed(writer.error?.localizedDescription ?? "startWriting failed")
            }
            writer.startSession(atSourceTime: .zero)

            let colorSpace = CGColorSpaceCreateDeviceRGB()
            let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue

            for frame in 0..<frameCount {
                while !input.isReadyForMoreMediaData {
                    try await Task.sleep(nanoseconds: 2_000_000)
                }
                guard let pool = adaptor.pixelBufferPool else {
                    throw VideoAnalysisError.synthesisFailed("No pixel buffer pool")
                }
                var pbOut: CVPixelBuffer?
                guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pbOut) == kCVReturnSuccess, let pb = pbOut else {
                    throw VideoAnalysisError.synthesisFailed("CVPixelBuffer allocation failed")
                }
                CVPixelBufferLockBaseAddress(pb, [])
                if let base = CVPixelBufferGetBaseAddress(pb),
                   let ctx = CGContext(
                       data: base,
                       width: width,
                       height: height,
                       bitsPerComponent: 8,
                       bytesPerRow: CVPixelBufferGetBytesPerRow(pb),
                       space: colorSpace,
                       bitmapInfo: bitmapInfo
                   ) {
                    // Warm obsidian drafting background
                    ctx.setFillColor(red: 0.095, green: 0.10, blue: 0.115, alpha: 1.0)
                    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))

                    let t = Double(frame) / Double(fps)
                    let p = isStatic ? 0.0 : SpringSolver.state(at: t - startTime, from: 0.0, velocity: 0.0, target: 1.0, params: params).position

                    let cardRect: CGRect
                    if isVertical {
                        let y = 36.0 + p * 185.0
                        cardRect = CGRect(x: 210.0, y: y, width: 220.0, height: 96.0)
                    } else {
                        let x = 76.0 + p * 360.0
                        cardRect = CGRect(x: x, y: 136.0, width: 128.0, height: 88.0)
                    }

                    let path = CGPath(roundedRect: cardRect, cornerWidth: 16, cornerHeight: 16, transform: nil)
                    ctx.addPath(path)
                    ctx.setFillColor(red: 0.94, green: 0.44, blue: 0.25, alpha: 1.0)
                    ctx.fillPath()
                }
                CVPixelBufferUnlockBaseAddress(pb, [])
                let pts = CMTime(value: CMTimeValue(frame), timescale: fps)
                guard adaptor.append(pb, withPresentationTime: pts) else {
                    throw VideoAnalysisError.synthesisFailed(writer.error?.localizedDescription ?? "append failed")
                }
            }

            input.markAsFinished()
            await writer.finishWriting()
            if writer.status != .completed {
                throw VideoAnalysisError.synthesisFailed(writer.error?.localizedDescription ?? "finishWriting failed")
            }
        }.value
    }
}
