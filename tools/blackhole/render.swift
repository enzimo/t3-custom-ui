// Renders the black hole loop as raw rgb48le frames on stdout. See render.sh.
import Foundation
import Metal
import MetalPerformanceShaders

struct Params {
  var width: UInt32, height: UInt32, spp: UInt32, sample: UInt32
  var time: Float, loop: Float, shutter: Float, pad: Float
}

func fail(_ message: String) -> Never {
  FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
  exit(1)
}

let args = CommandLine.arguments
guard args.count == 9, let width = Int(args[2]), let height = Int(args[3]), let spp = Int(args[4]),
  let fps = Float(args[5]), let loop = Float(args[6]), let first = Int(args[7]), let count = Int(args[8])
else { fail("usage: render <shader.metal> <width> <height> <spp> <fps> <loopSeconds> <firstFrame> <frameCount>") }

guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else { fail("No Metal device") }
let library: MTLLibrary
do {
  library = try device.makeLibrary(source: String(contentsOfFile: args[1], encoding: .utf8), options: nil)
} catch { fail("\(error)") }
func pipeline(_ name: String) -> MTLComputePipelineState {
  guard let fn = library.makeFunction(name: name), let p = try? device.makeComputePipelineState(function: fn)
  else { fail("No kernel \(name)") }
  return p
}
let trace = pipeline("trace"), finish = pipeline("finish")

func texture() -> MTLTexture {
  let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba32Float, width: width, height: height, mipmapped: false)
  d.usage = [.shaderRead, .shaderWrite]
  d.storageMode = .private
  return device.makeTexture(descriptor: d)!
}
let hdr = texture(), glow = (0..<4).map { _ in texture() }
let scale = Float(height) / 1440
let blurs = [Float(5), 16, 52, 150].map { sigma -> MPSImageGaussianBlur in
  let b = MPSImageGaussianBlur(device: device, sigma: sigma * scale)
  b.edgeMode = .clamp
  return b
}
let bytes = width * height * 6
let out = device.makeBuffer(length: bytes, options: .storageModeShared)!
let grid = MTLSize(width: width, height: height, depth: 1), group = MTLSize(width: 16, height: 16, depth: 1)

for frame in first..<(first + count) {
  autoreleasepool {
    var p = Params(
      width: UInt32(width), height: UInt32(height), spp: UInt32(spp), sample: 0,
      time: Float(frame) / fps, loop: loop, shutter: 0.5 / fps, pad: 0)
    var last: MTLCommandBuffer?
    // One short command buffer per sample keeps the desktop responsive.
    for s in 0..<spp {
      p.sample = UInt32(s)
      let cb = queue.makeCommandBuffer()!, e = cb.makeComputeCommandEncoder()!
      e.setComputePipelineState(trace)
      e.setTexture(hdr, index: 0)
      e.setBytes(&p, length: MemoryLayout<Params>.stride, index: 0)
      e.dispatchThreads(grid, threadsPerThreadgroup: group)
      e.endEncoding()
      cb.commit()
      last = cb
    }
    let cb = queue.makeCommandBuffer()!
    for (b, t) in zip(blurs, glow) { b.encode(commandBuffer: cb, sourceTexture: hdr, destinationTexture: t) }
    let e = cb.makeComputeCommandEncoder()!
    e.setComputePipelineState(finish)
    e.setTexture(hdr, index: 0)
    for (i, t) in glow.enumerated() { e.setTexture(t, index: i + 1) }
    e.setBytes(&p, length: MemoryLayout<Params>.stride, index: 0)
    e.setBuffer(out, offset: 0, index: 1)
    e.dispatchThreads(grid, threadsPerThreadgroup: group)
    e.endEncoding()
    cb.commit()
    cb.waitUntilCompleted()
    for b in [last, cb] { if let error = b?.error { fail("Frame \(frame): \(error)") } }
    FileHandle.standardOutput.write(Data(bytesNoCopy: out.contents(), count: bytes, deallocator: .none))
    if (frame - first) % 30 == 0 { FileHandle.standardError.write("frame \(frame - first + 1)/\(count)\n".data(using: .utf8)!) }
  }
}
