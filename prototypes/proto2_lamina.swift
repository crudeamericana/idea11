import Foundation
import Metal
import Darwin

// Minimal GGUF v3 writer & zero-copy mmap parser for Prototype 2 (Lamina)
enum GGUFValueType: UInt32 {
    case uint32 = 4
    case string = 8
}

// Portable IEEE-754 binary16 <-> Float32 conversion (works on both x86_64 and arm64 macOS)
func halfToFloat(_ h: UInt16) -> Float {
    let s = UInt32(h >> 15) & 0x1
    var e = Int32((h >> 10) & 0x1F)
    var m = UInt32(h & 0x3FF)
    if e == 0 {
        if m == 0 { return Float(bitPattern: s << 31) }
        while (m & 0x400) == 0 { m <<= 1; e -= 1 }
        e += 1; m &= ~0x400
    } else if e == 31 {
        return Float(bitPattern: (s << 31) | 0x7F80_0000 | (m << 13))
    }
    let exp = UInt32(e + (127 - 15))
    return Float(bitPattern: (s << 31) | (exp << 23) | (m << 13))
}

func floatToHalf(_ f: Float) -> UInt16 {
    let x = f.bitPattern
    let s = UInt16((x >> 16) & 0x8000)
    let exp = Int32((x >> 23) & 0xFF) - 127 + 15
    var mant = x & 0x007F_FFFF
    if exp <= 0 {
        if exp < -10 { return s }
        mant = (mant | 0x0080_0000) >> (1 - exp)
        return s | UInt16((mant + 0x1000) >> 13)
    } else if exp >= 31 {
        return s | 0x7C00
    }
    return s | UInt16(exp << 10) | UInt16((mant + 0x1000) >> 13)
}

extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { append(contentsOf: $0) }
    }
    mutating func appendGGUFString(_ s: String) {
        let utf8 = Data(s.utf8)
        appendLE(UInt64(utf8.count))
        append(utf8)
    }
}

func makeSyntheticGGUF(at path: String) throws -> Int {
    var header = Data()
    header.append(contentsOf: "GGUF".utf8)
    header.appendLE(UInt32(3)) // version
    let tensorCount: UInt64 = 12
    let kvCount: UInt64 = 8
    header.appendLE(tensorCount)
    header.appendLE(kvCount)

    func writeKVString(_ k: String, _ v: String) {
        header.appendGGUFString(k)
        header.appendLE(GGUFValueType.string.rawValue)
        header.appendGGUFString(v)
    }
    func writeKVU32(_ k: String, _ v: UInt32) {
        header.appendGGUFString(k)
        header.appendLE(GGUFValueType.uint32.rawValue)
        header.appendLE(v)
    }

    writeKVString("general.architecture", "llama")
    writeKVU32("llama.block_count", 32)
    writeKVU32("llama.attention.head_count", 32)
    writeKVU32("llama.attention.head_count_kv", 8)
    writeKVU32("llama.embedding_length", 4096)
    writeKVU32("llama.feed_forward_length", 14336)
    writeKVU32("llama.context_length", 131072)
    writeKVU32("general.file_type", 15)

    // Tensor definitions: Q4_0 (type 2), Q8_0 (type 8), F16 (type 1)
    let specs: [(String, [UInt64], UInt32, Int)] = [
        ("token_embd.weight", [4096, 128], 1, 4096 * 128 * 2),
        ("blk.0.attn_q.weight", [4096, 128], 2, (4096 * 128 / 32) * 18),
        ("blk.0.attn_k.weight", [1024, 128], 8, (1024 * 128 / 32) * 34),
        ("blk.0.attn_v.weight", [1024, 128], 8, (1024 * 128 / 32) * 34),
        ("blk.0.attn_output.weight", [4096, 128], 2, (4096 * 128 / 32) * 18),
        ("blk.0.ffn_gate.weight", [4096, 128], 2, (4096 * 128 / 32) * 18),
        ("blk.0.ffn_up.weight", [4096, 128], 2, (4096 * 128 / 32) * 18),
        ("blk.0.ffn_down.weight", [4096, 128], 2, (4096 * 128 / 32) * 18),
        ("blk.1.attn_q.weight", [4096, 128], 2, (4096 * 128 / 32) * 18),
        ("blk.1.ffn_down.weight", [4096, 128], 8, (4096 * 128 / 32) * 34),
        ("output_norm.weight", [4096], 1, 4096 * 2),
        ("output.weight", [4096, 128], 8, (4096 * 128 / 32) * 34)
    ]

    var runningOffset: UInt64 = 0
    var payloadChunks: [Data] = []
    var seed: UInt64 = 0x5EED_CAFE_1234_5678
    func nextUnit() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double(seed >> 11) / Double(1 << 53)
    }
    func nextGauss() -> Double {
        let u1 = max(1e-7, nextUnit())
        let u2 = nextUnit()
        return sqrt(-2.0 * log(u1)) * cos(2.0 * Double.pi * u2)
    }

    for (name, dims, gtype, byteSize) in specs {
        header.appendGGUFString(name)
        header.appendLE(UInt32(dims.count))
        for d in dims { header.appendLE(d) }
        header.appendLE(gtype)
        header.appendLE(runningOffset)

        var chunk = Data()
        chunk.reserveCapacity(byteSize)
        if gtype == 1 { // F16
            let count = byteSize / 2
            for i in 0..<count {
                var v = nextGauss() * 0.025
                if i % 211 == 0 { v *= 6.5 } // outliers
                chunk.appendLE(floatToHalf(Float(v)))
            }
        } else if gtype == 8 { // Q8_0: 2B scale + 32 x Int8
            let blocks = byteSize / 34
            for b in 0..<blocks {
                let scale = floatToHalf(Float(0.015 + (b % 7 == 0 ? 0.04 : 0.0)))
                chunk.appendLE(scale)
                for j in 0..<32 {
                    var q = Int(round(nextGauss() * 32.0))
                    if b % 19 == 0 && j == 3 { q = 126 }
                    q = max(-127, min(127, q))
                    chunk.append(UInt8(bitPattern: Int8(q)))
                }
            }
        } else { // Q4_0: 2B scale + 16B packed 4-bit nibbles
            let blocks = byteSize / 18
            for b in 0..<blocks {
                let scale = floatToHalf(Float(0.02 + (b % 13 == 0 ? 0.05 : 0.0)))
                chunk.appendLE(scale)
                for _ in 0..<16 {
                    let lo = UInt8(max(0, min(15, Int(round(nextGauss() * 2.5 + 8.0)))))
                    let hi = UInt8(max(0, min(15, Int(round(nextGauss() * 2.5 + 8.0)))))
                    chunk.append((hi << 4) | lo)
                }
            }
        }
        payloadChunks.append(chunk)
        let aligned = (UInt64(byteSize) + 31) & ~UInt64(31)
        let pad = Int(aligned - UInt64(byteSize))
        if pad > 0 { payloadChunks.append(Data(count: pad)) }
        runningOffset += aligned
    }

    // Pad header to 32-byte alignment
    let rem = header.count % 32
    if rem != 0 { header.append(Data(count: 32 - rem)) }

    var fileData = header
    for c in payloadChunks { fileData.append(c) }
    try fileData.write(to: URL(fileURLWithPath: path))
    return fileData.count
}

struct Cursor {
    let base: UnsafeRawPointer
    let count: Int
    var offset: Int = 0

    mutating func read<T>(_ type: T.Type) -> T {
        let val = base.loadUnaligned(fromByteOffset: offset, as: T.self)
        offset += MemoryLayout<T>.size
        return val
    }
    mutating func readString() -> String {
        let len = Int(UInt64(littleEndian: read(UInt64.self)))
        let ptr = base.advanced(by: offset).assumingMemoryBound(to: UInt8.self)
        let str = String(decoding: UnsafeBufferPointer(start: ptr, count: len), as: UTF8.self)
        offset += len
        return str
    }
}

print("=== PROTOTYPE 2: LAMINA (ZERO-COPY GGUF MMAP & MEMORY TOMOGRAPHY) ===")
let t0 = CFAbsoluteTimeGetCurrent()
let path = "/tmp/lamina_test.gguf"
do {
    let bytesWritten = try makeSyntheticGGUF(at: path)
    let tWrite = CFAbsoluteTimeGetCurrent()

    let fd = open(path, O_RDONLY)
    guard fd >= 0 else { throw NSError(domain: "Proto2", code: 1) }
    defer { close(fd) }
    var st = stat()
    guard fstat(fd, &st) == 0 else { throw NSError(domain: "Proto2", code: 2) }
    let fileSize = Int(st.st_size)
    guard let mapped = mmap(nil, fileSize, PROT_READ, MAP_PRIVATE, fd, 0), mapped != MAP_FAILED else {
        throw NSError(domain: "Proto2", code: 3)
    }
    defer { munmap(mapped, fileSize) }

    var cur = Cursor(base: UnsafeRawPointer(mapped), count: fileSize)
    let magic = String(bytes: [cur.read(UInt8.self), cur.read(UInt8.self), cur.read(UInt8.self), cur.read(UInt8.self)], encoding: .ascii) ?? ""
    let version = UInt32(littleEndian: cur.read(UInt32.self))
    let tensorCount = Int(UInt64(littleEndian: cur.read(UInt64.self)))
    let kvCount = Int(UInt64(littleEndian: cur.read(UInt64.self)))

    var meta: [String: String] = [:]
    var metaU32: [String: UInt32] = [:]
    for _ in 0..<kvCount {
        let k = cur.readString()
        let t = UInt32(littleEndian: cur.read(UInt32.self))
        if t == GGUFValueType.string.rawValue {
            meta[k] = cur.readString()
        } else if t == GGUFValueType.uint32.rawValue {
            let v = UInt32(littleEndian: cur.read(UInt32.self))
            metaU32[k] = v
            meta[k] = String(v)
        }
    }

    struct TensorInfo { let name: String; let dims: [UInt64]; let type: UInt32; let offset: UInt64 }
    var tensors: [TensorInfo] = []
    for _ in 0..<tensorCount {
        let name = cur.readString()
        let nd = Int(UInt32(littleEndian: cur.read(UInt32.self)))
        var dims: [UInt64] = []
        for _ in 0..<nd { dims.append(UInt64(littleEndian: cur.read(UInt64.self))) }
        let gtype = UInt32(littleEndian: cur.read(UInt32.self))
        let off = UInt64(littleEndian: cur.read(UInt64.self))
        tensors.append(TensorInfo(name: name, dims: dims, type: gtype, offset: off))
    }

    let rem = cur.offset % 32
    let dataStart = cur.offset + (rem == 0 ? 0 : (32 - rem))

    var outlierReport: [String] = []
    for t in tensors.prefix(4) {
        let elemCount = t.dims.reduce(1, *)
        let basePtr = UnsafeRawPointer(mapped).advanced(by: dataStart + Int(t.offset))
        var vals: [Double] = []
        vals.reserveCapacity(min(Int(elemCount), 16384))
        if t.type == 1 { // F16
            for i in 0..<min(Int(elemCount), 16384) {
                let bits = UInt16(littleEndian: basePtr.loadUnaligned(fromByteOffset: i * 2, as: UInt16.self))
                vals.append(Double(halfToFloat(bits)))
            }
        } else if t.type == 8 { // Q8_0
            let maxBlocks = min(Int(elemCount) / 32, 512)
            for b in 0..<maxBlocks {
                let off = b * 34
                let scale = Double(halfToFloat(UInt16(littleEndian: basePtr.loadUnaligned(fromByteOffset: off, as: UInt16.self))))
                for j in 0..<32 {
                    let q = Int8(bitPattern: basePtr.load(fromByteOffset: off + 2 + j, as: UInt8.self))
                    vals.append(scale * Double(q))
                }
            }
        } else if t.type == 2 { // Q4_0
            let maxBlocks = min(Int(elemCount) / 32, 512)
            for b in 0..<maxBlocks {
                let off = b * 18
                let scale = Double(halfToFloat(UInt16(littleEndian: basePtr.loadUnaligned(fromByteOffset: off, as: UInt16.self))))
                for j in 0..<16 {
                    let packed = basePtr.load(fromByteOffset: off + 2 + j, as: UInt8.self)
                    vals.append(scale * Double(Int(packed & 0x0F) - 8))
                    vals.append(scale * Double(Int(packed >> 4) - 8))
                }
            }
        }
        let n = Double(vals.count)
        let mean = vals.reduce(0, +) / n
        let variance = vals.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / n
        let std = sqrt(max(1e-12, variance))
        let kurt = vals.reduce(0) { $0 + pow(($1 - mean) / std, 4) } / n - 3.0
        let outliers = Double(vals.filter { abs($0 - mean) > 3.0 * std }.count) / n * 100.0
        outlierReport.append(String(format: "  %-26s n=%d mean=%.5f std=%.4f excessKurt=%.2f outlier%%=%.2f%%",
                                    (t.name as NSString).utf8String!, vals.count, mean, std, kurt, outliers))
    }

    // GQA KV-cache budget (FP16 K+V per token = 2 * layers * kv_heads * head_dim * 2 bytes)
    let layers = Double(metaU32["llama.block_count"] ?? 32)
    let heads = Double(metaU32["llama.attention.head_count"] ?? 32)
    let kvHeads = Double(metaU32["llama.attention.head_count_kv"] ?? 8)
    let dim = Double(metaU32["llama.embedding_length"] ?? 4096)
    let headDim = dim / heads
    let kvBytesPerToken = 2.0 * layers * kvHeads * headDim * 2.0 // FP16
    let physGB = Double(ProcessInfo.processInfo.physicalMemory) / pow(1024.0, 3)
    let metalWorkingGB = Double(MTLCreateSystemDefaultDevice()?.recommendedMaxWorkingSetSize ?? 0) / pow(1024.0, 3)

    let tDone = CFAbsoluteTimeGetCurrent()
    print("GGUF_MAGIC=\(magic) VERSION=\(version) BYTES=\(bytesWritten) TENSORS=\(tensors.count) KV_PAIRS=\(meta.count)")
    print("ARCH=\(meta["general.architecture"] ?? "?") LAYERS=\(Int(layers)) HEADS=\(Int(heads)) KV_HEADS=\(Int(kvHeads))")
    print("TENSOR_STATS:")
    for line in outlierReport { print(line) }
    for ctx in [4096.0, 32768.0, 131072.0] {
        let kvGB = (kvBytesPerToken * ctx) / pow(1024.0, 3)
        print(String(format: "KV_CACHE_FP16 ctx=%6.0f -> %.2f GB (metalWorking=%.2f GB, physRAM=%.2f GB)", ctx, kvGB, metalWorkingGB, physGB))
    }
    print(String(format: "TIMINGS_MS write=%.1f parse_and_scan=%.1f", (tWrite - t0) * 1000, (tDone - tWrite) * 1000))
    print("STATUS=OK")
} catch {
    print("STATUS=FAIL error=\(error)")
    exit(1)
}
