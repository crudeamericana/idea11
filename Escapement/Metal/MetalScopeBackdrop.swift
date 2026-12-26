import SwiftUI
import MetalKit
import simd

struct ScopeUniforms {
    var baseColor: SIMD4<Float>
    var accentColor: SIMD4<Float>
    var energy: Float
    var zeta: Float
    var isDark: Float
    var padding: Float = 0
}

struct MetalScopeBackdrop: NSViewRepresentable {
    static var isHardwareMetalAvailable: Bool {
        guard let dev = MTLCreateSystemDefaultDevice() else { return false }
        return !dev.name.localizedCaseInsensitiveContains("paravirtual")
    }

    let isDark: Bool
    let energy: Double
    let zeta: Double

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.isPaused = true
        view.enableSetNeedsDisplay = true
        view.framebufferOnly = true
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = isDark
            ? MTLClearColorMake(0.055, 0.059, 0.071, 1.0)
            : MTLClearColorMake(0.980, 0.973, 0.953, 1.0)
        view.delegate = context.coordinator
        context.coordinator.configure(device: view.device)
        return view
    }

    func updateNSView(_ nsView: MTKView, context: Context) {
        let base: SIMD4<Float> = isDark
            ? SIMD4<Float>(0.055, 0.059, 0.071, 1.0)
            : SIMD4<Float>(0.980, 0.973, 0.953, 1.0)
        let accent: SIMD4<Float> = isDark
            ? SIMD4<Float>(1.000, 0.420, 0.259, 1.0)
            : SIMD4<Float>(0.831, 0.290, 0.153, 1.0)
        context.coordinator.uniforms = ScopeUniforms(
            baseColor: base,
            accentColor: accent,
            energy: Float(max(0, min(1, energy))),
            zeta: Float(max(0.05, min(2.0, zeta))),
            isDark: isDark ? 1.0 : 0.0
        )
        nsView.setNeedsDisplay(nsView.bounds)
    }

    @MainActor
    final class Coordinator: NSObject, MTKViewDelegate {
        private var commandQueue: MTLCommandQueue?
        private var pipelineState: MTLRenderPipelineState?
        var uniforms = ScopeUniforms(
            baseColor: SIMD4<Float>(0.98, 0.973, 0.953, 1.0),
            accentColor: SIMD4<Float>(0.831, 0.290, 0.153, 1.0),
            energy: 0.0,
            zeta: 0.72,
            isDark: 0.0
        )

        func configure(device: MTLDevice?) {
            guard let device else { return }
            self.commandQueue = device.makeCommandQueue()
            guard let library = device.makeDefaultLibrary(),
                  let vertexFn = library.makeFunction(name: "scope_vertex"),
                  let fragmentFn = library.makeFunction(name: "scope_backdrop_fragment") else {
                return
            }
            let desc = MTLRenderPipelineDescriptor()
            desc.vertexFunction = vertexFn
            desc.fragmentFunction = fragmentFn
            desc.colorAttachments[0].pixelFormat = .bgra8Unorm
            self.pipelineState = try? device.makeRenderPipelineState(descriptor: desc)
        }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            guard let pipelineState,
                  let commandQueue,
                  let rpd = view.currentRenderPassDescriptor,
                  let drawable = view.currentDrawable,
                  let cmdBuffer = commandQueue.makeCommandBuffer(),
                  let encoder = cmdBuffer.makeRenderCommandEncoder(descriptor: rpd) else {
                return
            }
            var u = uniforms
            encoder.setRenderPipelineState(pipelineState)
            encoder.setFragmentBytes(&u, length: MemoryLayout<ScopeUniforms>.stride, index: 0)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            encoder.endEncoding()
            cmdBuffer.present(drawable)
            cmdBuffer.commit()
        }
    }
}
