import Foundation

/// A small, dark room: noise that dies in a second, the high end first, and differs between left and right. A sound is
/// folded with it in blocks, in the frequency domain, where folding is a multiplication.
struct SoundRoom: Sendable {
  private static let block = 8_192

  /// How many samples it goes on after the last one that went in.
  let count: Int
  private let transform = SoundTransform(count: SoundRoom.block * 2)
  /// The room's blocks as frequencies: both channels' mean, and half of what parts them.
  private var middle: [Spectrum] = []
  private var sides: [Spectrum] = []

  init(rate: Double, random: inout SoundRandom) {
    count = Int(rate * 1.1)
    var channels: [[Float]] = []
    for channel in 0..<2 {
      var dark = 0.0
      channels.append((0..<count).map { index in
        let time = Double(index) / Double(count), light = 0.75 * (1 - time) * (1 - time) + 0.06
        dark += light * ((random.next() * 2 - 1) - dark)
        return index < 180 + channel * 110 ? 0 : Float(dark * exp(-6.2 * time) * (1 - time))
      })
    }
    // As loud as Web Audio makes every room it is given
    let power = channels.joined().reduce(0) { $0 + Double($1) * Double($1) } / Double(2 * count)
    let scale = 0.00125 / max(0.000125, power.squareRoot()) * 44_100 / rate
    for start in stride(from: 0, to: count, by: Self.block) {
      let spectra = channels.map { channel -> Spectrum in
        var spectrum = Spectrum(count: Self.block * 2)
        for index in start..<min(count, start + Self.block) {
          spectrum.real[index - start] = channel[index] * Float(scale) / Float(Self.block * 2)
        }
        transform.forward(&spectrum.real, &spectrum.imaginary)
        return spectrum
      }
      middle.append(Spectrum(spectra[0], spectra[1], sign: 1))
      sides.append(Spectrum(spectra[0], spectra[1], sign: -1))
    }
  }

  /// Adds the room's answer to `left` and `right`, which are longer by `count`. Both channels go through one transform,
  /// as the real and the imaginary part of the same numbers.
  func answer(_ inputLeft: [Float], _ inputRight: [Float], into left: inout [Float], _ right: inout [Float]) {
    let block = Self.block, size = block * 2, inputs = (inputLeft.count + block - 1) / block
    var heard: [(sound: Spectrum, mirror: Spectrum)] = []
    for output in 0..<inputs + middle.count {
      if output < inputs {
        var sound = Spectrum(count: size)
        for index in output * block..<min(inputLeft.count, (output + 1) * block) {
          sound.real[index - output * block] = inputLeft[index]
          sound.imaginary[index - output * block] = inputRight[index]
        }
        transform.forward(&sound.real, &sound.imaginary)
        heard.append((sound, sound.mirrored()))
      }
      var sum = Spectrum(count: size)
      for input in max(0, output - middle.count + 1)..<min(inputs, output + 1) {
        sum.addProduct(heard[input].sound, middle[output - input])
        sum.addProduct(heard[input].mirror, sides[output - input])
      }
      transform.backward(&sum.real, &sum.imaginary)
      let start = output * block
      for index in 0..<max(0, min(size, left.count - start)) {
        left[start + index] += sum.real[index]
        right[start + index] += sum.imaginary[index]
      }
    }
  }
}

/// Frequencies, as complex numbers.
private struct Spectrum: Sendable {
  var real: [Float]
  var imaginary: [Float]

  init(count: Int) {
    real = [Float](repeating: 0, count: count)
    imaginary = real
  }

  /// The mean of two, or half of what parts them.
  init(_ a: Spectrum, _ b: Spectrum, sign: Float) {
    real = zip(a.real, b.real).map { ($0 + sign * $1) / 2 }
    imaginary = zip(a.imaginary, b.imaginary).map { ($0 + sign * $1) / 2 }
  }

  /// The same numbers from the other end, turned over: what tells two channels in one transform apart again.
  func mirrored() -> Spectrum {
    var mirror = Spectrum(count: real.count)
    for index in real.indices {
      mirror.real[index] = real[(real.count - index) & (real.count - 1)]
      mirror.imaginary[index] = -imaginary[(real.count - index) & (real.count - 1)]
    }
    return mirror
  }

  mutating func addProduct(_ a: Spectrum, _ b: Spectrum) {
    let count = real.count
    a.real.withUnsafeBufferPointer { aReal in
      a.imaginary.withUnsafeBufferPointer { aImaginary in
        b.real.withUnsafeBufferPointer { bReal in
          b.imaginary.withUnsafeBufferPointer { bImaginary in
            real.withUnsafeMutableBufferPointer { real in
              imaginary.withUnsafeMutableBufferPointer { imaginary in
                for index in 0..<count {
                  real[index] += aReal[index] * bReal[index] - aImaginary[index] * bImaginary[index]
                  imaginary[index] += aReal[index] * bImaginary[index] + aImaginary[index] * bReal[index]
                }
              }
            }
          }
        }
      }
    }
  }
}
