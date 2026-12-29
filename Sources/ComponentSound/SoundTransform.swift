import Foundation

/// The Fourier transform of `count` complex numbers (a power of two), and back. Real and imaginary parts are apart.
struct SoundTransform: Sendable {
  let count: Int
  private let cosines: [Float]
  private let sines: [Float]

  init(count: Int) {
    precondition(count > 1 && count & (count - 1) == 0)
    self.count = count
    let angles = (0..<count / 2).map { 2 * Double.pi * Double($0) / Double(count) }
    cosines = angles.map { Float(cos($0)) }
    sines = angles.map { Float(sin($0)) }
  }

  /// Into frequencies.
  func forward(_ real: inout [Float], _ imaginary: inout [Float]) {
    run(&real, &imaginary, sign: -1)
  }

  /// Back into time, `count` times as large as it was before `forward`.
  func backward(_ real: inout [Float], _ imaginary: inout [Float]) {
    run(&real, &imaginary, sign: 1)
  }

  /// Stockham's: every pass writes into the other pair of arrays in the order the next one reads, so nothing is swapped.
  private func run(_ real: inout [Float], _ imaginary: inout [Float], sign: Float) {
    var otherReal = [Float](repeating: 0, count: count), otherImaginary = otherReal
    var half = count / 2, stride = 1
    while half >= 1 {
      pass(real, imaginary, into: &otherReal, &otherImaginary, half: half, stride: stride, sign: sign)
      swap(&real, &otherReal)
      swap(&imaginary, &otherImaginary)
      half /= 2
      stride *= 2
    }
  }

  private func pass(
    _ real: [Float], _ imaginary: [Float], into otherReal: inout [Float], _ otherImaginary: inout [Float],
    half: Int, stride: Int, sign: Float
  ) {
    let middle = count / 2
    real.withUnsafeBufferPointer { real in
      imaginary.withUnsafeBufferPointer { imaginary in
        otherReal.withUnsafeMutableBufferPointer { outReal in
          otherImaginary.withUnsafeMutableBufferPointer { outImaginary in
            guard let real = real.baseAddress, let imaginary = imaginary.baseAddress,
              let outReal = outReal.baseAddress, let outImaginary = outImaginary.baseAddress
            else { return }
            for block in 0..<half {
              let cosine = cosines[block * stride], sine = sign * sines[block * stride]
              let from = block * stride, to = 2 * block * stride
              for item in 0..<stride {
                let aReal = real[from + item], aImaginary = imaginary[from + item]
                let bReal = real[from + middle + item], bImaginary = imaginary[from + middle + item]
                let dReal = aReal - bReal, dImaginary = aImaginary - bImaginary
                outReal[to + item] = aReal + bReal
                outImaginary[to + item] = aImaginary + bImaginary
                outReal[to + stride + item] = dReal * cosine - dImaginary * sine
                outImaginary[to + stride + item] = dReal * sine + dImaginary * cosine
              }
            }
          }
        }
      }
    }
  }
}
