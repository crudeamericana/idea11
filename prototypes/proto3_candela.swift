import Foundation
import AppKit
import QuartzCore
import Metal
import CoreGraphics

// OKLab -> Linear sRGB (Bjorn Ottosson matrix)
func oklabToLinearSRGB(L: Double, a: Double, b: Double) -> (Double, Double, Double) {
    let l_ = L + 0.3963377774 * a + 0.2158037573 * b
    let m_ = L - 0.1055613458 * a - 0.0638541728 * b
    let s_ = L - 0.0894841775 * a - 1.2914855480 * b
    let l = l_ * l_ * l_
    let m = m_ * m_ * m_
    let s = s_ * s_ * s_
    return (
        +4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    )
}

// Linear sRGB -> Linear Display P3 (D65)
func linearSRGBToDisplayP3(_ rgb: (Double, Double, Double)) -> (Double, Double, Double) {
    let (r, g, b) = rgb
    return (
        0.8224621 * r + 0.1775380 * g + 0.0000000 * b,
        0.0331941 * r + 0.9668058 * g + 0.0000000 * b,
        0.0170827 * r + 0.0723974 * g + 0.9105199 * b
    )
}

func inGamut(_ rgb: (Double, Double, Double)) -> Bool {
    rgb.0 >= 0.0 && rgb.0 <= 1.0 && rgb.1 >= 0.0 && rgb.1 <= 1.0 && rgb.2 >= 0.0 && rgb.2 <= 1.0
}

func maxChroma(L: Double, hueDeg: Double, isP3: Bool) -> Double {
    let h = hueDeg * Double.pi / 180.0
    var lo = 0.0
    var hi = 0.45
    for _ in 0..<24 {
        let mid = 0.5 * (lo + hi)
        let srgb = oklabToLinearSRGB(L: L, a: mid * cos(h), b: mid * sin(h))
        let target = isP3 ? linearSRGBToDisplayP3(srgb) : srgb
        if inGamut(target) { lo = mid } else { hi = mid }
    }
    return lo
}

print("=== PROTOTYPE 3: CANDELA (DISPLAY P3 & EDR OPTICAL COLOR LAB) ===")
let app = NSApplication.shared
app.setActivationPolicy(.accessory)

var anyEDR = false
for (i, s) in NSScreen.screens.enumerated() {
    let pot = s.maximumPotentialExtendedDynamicRangeColorComponentValue
    let cur = s.maximumExtendedDynamicRangeColorComponentValue
    if pot > 1.01 { anyEDR = true }
    print(String(format: "SCREEN_%d edrPotential=%.2f edrCurrent=%.2f colorSpace=%@",
                 i, pot, cur, s.colorSpace?.localizedName ?? "unknown"))
}
print("RUNNER_SUPPORTS_EDR=\(anyEDR)")

let metalLayer = CAMetalLayer()
metalLayer.device = MTLCreateSystemDefaultDevice()
metalLayer.pixelFormat = .rgba16Float
metalLayer.wantsExtendedDynamicRangeContent = true
metalLayer.colorspace = CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3)
print("METAL_LAYER_EDR_CONFIG=\(metalLayer.wantsExtendedDynamicRangeContent ? "OK" : "FAIL") pixelFormat=\(metalLayer.pixelFormat.rawValue)")

print("OKLCH_HEADROOM_AT_L_0.70:")
for deg in stride(from: 0, through: 330, by: 30) {
    let cSRGB = maxChroma(L: 0.70, hueDeg: Double(deg), isP3: false)
    let cP3 = maxChroma(L: 0.70, hueDeg: Double(deg), isP3: true)
    let pct = cSRGB > 1e-6 ? ((cP3 / cSRGB) - 1.0) * 100.0 : 0.0
    print(String(format: "  hue=%3d°  sRGB_Cmax=%.4f  P3_Cmax=%.4f  headroom=%+5.1f%%", deg, cSRGB, cP3, pct))
}
print("STATUS=OK")
