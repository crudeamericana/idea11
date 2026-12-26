import AppKit
import SwiftUI
import Metal
import CoreGraphics

struct PreflightCardView: View {
    let gpuName: String
    let osVersion: String
    let ramGB: Double
    let screenCount: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.88, green: 0.45, blue: 0.18), Color(red: 0.72, green: 0.25, blue: 0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 36, height: 36)
                    .overlay(
                        Image(systemName: "waveform.path.ecg")
                            .foregroundColor(.white)
                            .font(.system(size: 16, weight: .semibold))
                    )
                VStack(alignment: .leading, spacing: 2) {
                    Text("macOS Preflight Verification")
                        .font(.system(size: 18, weight: .semibold))
                    Text("SwiftUI + AppKit + Metal Offscreen & Window Render")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            Divider()

            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                GridRow {
                    Text("GPU").foregroundColor(.secondary)
                    Text(gpuName).fontWeight(.medium)
                }
                GridRow {
                    Text("macOS").foregroundColor(.secondary)
                    Text(osVersion).fontWeight(.medium)
                }
                GridRow {
                    Text("Memory").foregroundColor(.secondary)
                    Text(String(format: "%.1f GB unified/physical", ramGB)).fontWeight(.medium)
                }
                GridRow {
                    Text("Displays").foregroundColor(.secondary)
                    Text("\(screenCount)").fontWeight(.medium)
                }
            }
            .font(.system(size: 13))

            Spacer()

            HStack {
                Text("OK — native window snapshot pipeline active")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(Color(red: 0.18, green: 0.56, blue: 0.34))
                Spacer()
                Text("640×400")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
            }
        }
        .padding(24)
        .frame(width: 640, height: 400)
        .background(Color(red: 0.96, green: 0.95, blue: 0.93))
        .foregroundColor(Color(red: 0.12, green: 0.12, blue: 0.13))
    }
}

func savePNG(_ rep: NSBitmapImageRep, to path: String) throws {
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "Preflight", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode PNG"])
    }
    try data.write(to: URL(fileURLWithPath: path))
}

func runMetalOffscreenTest(device: MTLDevice, outputPath: String) -> Bool {
    let shaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct VertexOut {
        float4 position [[position]];
        float2 uv;
    };

    vertex VertexOut vertex_main(uint vid [[vertex_id]]) {
        const float2 pos[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
        VertexOut out;
        out.position = float4(pos[vid], 0.0, 1.0);
        out.uv = 0.5 * (pos[vid] + 1.0);
        return out;
    }

    fragment float4 fragment_main(VertexOut in [[stage_in]]) {
        float x = in.uv.x;
        float y = in.uv.y;
        // Analytical damped spring curve preview
        float zeta = 0.45;
        float wn = 14.0;
        float wd = wn * sqrt(1.0 - zeta * zeta);
        float target = 0.55;
        float t = x;
        float resp = target * (1.0 - exp(-zeta * wn * t) * (cos(wd * t) + (zeta / sqrt(1.0 - zeta * zeta)) * sin(wd * t)));
        float dist = abs(y - (0.15 + resp * 0.85));
        float line = smoothstep(0.018, 0.004, dist);
        float gridX = smoothstep(0.006, 0.0, abs(fract(x * 8.0) - 0.5) - 0.494);
        float gridY = smoothstep(0.008, 0.0, abs(fract(y * 5.0) - 0.5) - 0.492);
        float3 bg = float3(0.08, 0.085, 0.095);
        float3 gridColor = float3(0.16, 0.17, 0.19);
        float3 curveColor = float3(0.95, 0.56, 0.24);
        float3 col = mix(bg, gridColor, max(gridX, gridY) * 0.5);
        col = mix(col, curveColor, line);
        return float4(col, 1.0);
    }
    """

    do {
        let library = try device.makeLibrary(source: shaderSource, options: nil)
        guard let vFn = library.makeFunction(name: "vertex_main"),
              let fFn = library.makeFunction(name: "fragment_main"),
              let queue = device.makeCommandQueue() else {
            print("METAL_TEST=FAIL missing functions or command queue")
            return false
        }

        let pipeDesc = MTLRenderPipelineDescriptor()
        pipeDesc.vertexFunction = vFn
        pipeDesc.fragmentFunction = fFn
        pipeDesc.colorAttachments[0].pixelFormat = .bgra8Unorm
        let pipeline = try device.makeRenderPipelineState(descriptor: pipeDesc)

        let width = 512
        let height = 320
        let texDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm,
            width: width,
            height: height,
            mipmapped: false
        )
        texDesc.usage = [.renderTarget, .shaderRead]
        texDesc.storageMode = .shared
        guard let tex = device.makeTexture(descriptor: texDesc),
              let cmdBuf = queue.makeCommandBuffer() else {
            print("METAL_TEST=FAIL texture or cmdBuf allocation failed")
            return false
        }

        let rpd = MTLRenderPassDescriptor()
        rpd.colorAttachments[0].texture = tex
        rpd.colorAttachments[0].loadAction = .clear
        rpd.colorAttachments[0].storeAction = .store
        rpd.colorAttachments[0].clearColor = MTLClearColorMake(0.08, 0.085, 0.095, 1.0)

        guard let encoder = cmdBuf.makeRenderCommandEncoder(descriptor: rpd) else {
            print("METAL_TEST=FAIL render encoder creation failed")
            return false
        }
        encoder.setRenderPipelineState(pipeline)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        cmdBuf.commit()
        cmdBuf.waitUntilCompleted()

        if let err = cmdBuf.error {
            print("METAL_TEST=FAIL gpu error: \(err.localizedDescription)")
            return false
        }

        var bgra = [UInt8](repeating: 0, count: width * height * 4)
        tex.getBytes(&bgra, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)

        // Convert BGRA -> RGBA for NSBitmapImageRep (flip vertically for top-left image origin)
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
        ), let dst = rep.bitmapData else {
            print("METAL_TEST=FAIL bitmap allocation failed")
            return false
        }

        for y in 0..<height {
            let srcRow = (height - 1 - y) * width * 4
            let dstRow = y * width * 4
            for x in 0..<width {
                let si = srcRow + x * 4
                let di = dstRow + x * 4
                dst[di + 0] = bgra[si + 2]
                dst[di + 1] = bgra[si + 1]
                dst[di + 2] = bgra[si + 0]
                dst[di + 3] = bgra[si + 3]
            }
        }
        try savePNG(rep, to: outputPath)
        print("METAL_TEST=OK wrote \(outputPath) (\(width)x\(height))")
        return true
    } catch {
        print("METAL_TEST=FAIL \(error)")
        return false
    }
}

let outputDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "output"
try? FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

let physBytes = ProcessInfo.processInfo.physicalMemory
let physGB = Double(physBytes) / (1024.0 * 1024.0 * 1024.0)
let osVersion = ProcessInfo.processInfo.operatingSystemVersionString

print("=== MACOS PREFLIGHT HARDWARE & GRAPHICS ===")
print("OS_VERSION=\(osVersion)")
print(String(format: "PHYSICAL_MEMORY_GB=%.2f", physGB))

let device = MTLCreateSystemDefaultDevice()
let gpuName: String
if let dev = device {
    gpuName = dev.name
    let recWorkingSetGB = Double(dev.recommendedMaxWorkingSetSize) / (1024.0 * 1024.0 * 1024.0)
    print("METAL_AVAILABLE=true")
    print("METAL_DEVICE=\(dev.name)")
    print("METAL_UNIFIED_MEMORY=\(dev.hasUnifiedMemory)")
    print(String(format: "METAL_RECOMMENDED_WORKING_SET_GB=%.2f", recWorkingSetGB))
    print("METAL_LOW_POWER=\(dev.isLowPower)")
    print("METAL_HEADLESS=\(dev.isHeadless)")
} else {
    gpuName = "NONE"
    print("METAL_AVAILABLE=false")
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)

let screens = NSScreen.screens
print("SCREEN_COUNT=\(screens.count)")
for (idx, s) in screens.enumerated() {
    print(String(
        format: "SCREEN_%d frame=%.0fx%.0f scale=%.1f maxFPS=%d edrCurrent=%.2f edrPotential=%.2f colorSpace=%@",
        idx,
        s.frame.width,
        s.frame.height,
        s.backingScaleFactor,
        s.maximumFramesPerSecond,
        s.maximumExtendedDynamicRangeColorComponentValue,
        s.maximumPotentialExtendedDynamicRangeColorComponentValue,
        s.colorSpace?.localizedName ?? "unknown"
    ))
}

let cardView = PreflightCardView(
    gpuName: gpuName,
    osVersion: osVersion,
    ramGB: physGB,
    screenCount: screens.count
)
let hosting = NSHostingView(rootView: cardView)
hosting.frame = NSRect(x: 0, y: 0, width: 640, height: 400)

let window = NSWindow(
    contentRect: NSRect(x: 100, y: 100, width: 640, height: 400),
    styleMask: [.titled, .closable, .resizable],
    backing: .buffered,
    defer: false
)
window.title = "Preflight"
window.appearance = NSAppearance(named: .aqua)
window.contentView = hosting
window.orderFrontRegardless()

for _ in 0..<6 {
    RunLoop.main.run(until: Date().addingTimeInterval(0.05))
}
hosting.layoutSubtreeIfNeeded()
hosting.displayIfNeeded()

let winPath = (outputDir as NSString).appendingPathComponent("preflight_window.png")
if let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) {
    hosting.cacheDisplay(in: hosting.bounds, to: rep)
    do {
        try savePNG(rep, to: winPath)
        print("WINDOW_CAPTURE=OK wrote \(winPath) (\(rep.pixelsWide)x\(rep.pixelsHigh))")
    } catch {
        print("WINDOW_CAPTURE=FAIL \(error)")
    }
} else {
    print("WINDOW_CAPTURE=FAIL bitmapImageRepForCachingDisplay returned nil")
}

if let dev = device {
    let metalPath = (outputDir as NSString).appendingPathComponent("preflight_metal.png")
    _ = runMetalOffscreenTest(device: dev, outputPath: metalPath)
}

print("=== PREFLIGHT COMPLETE ===")
exit(0)
