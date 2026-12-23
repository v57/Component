import Foundation
import Testing

@testable import ComponentKit

/// The same noise every time
private struct Noise: RandomNumberGenerator {
  var state: UInt64 = 57
  mutating func next() -> UInt64 {
    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return state ^ (state >> 31)
  }
}

/// A picture of a code as a camera sees it: turned, tilted, blurred, unevenly lit and noisy.
private struct Photo {
  var width = 640
  var height = 480
  var module = 5.0
  var angle = 0.0
  /// How much smaller the far side is, 0 for a flat code
  var tilt = 0.0
  var blur = 0
  var noise = 0
  var shade = 0.0
  var inverted = false
  var mirrored = false

  func luma(_ matrix: QRMatrix) -> [UInt8] {
    var generator = Noise()
    var picture = [Double](repeating: 0, count: width * height)
    let (sine, cosine) = (sin(angle), cos(angle))
    let half = Double(matrix.size) / 2
    for y in 0..<height {
      for x in 0..<width {
        let (dx, dy) = (Double(x) + 0.5 - Double(width) / 2, Double(y) + 0.5 - Double(height) / 2)
        // From the picture back to the code: undo the tilt, then the turn
        let depth = 1 + tilt * dy / Double(height)
        let (px, py) = (dx / depth / module, dy / depth / module)
        var u = px * cosine + py * sine + half
        let v = -px * sine + py * cosine + half
        if mirrored { u = 2 * half - u }
        let inside = u >= 0 && v >= 0 && u < half * 2 && v < half * 2
        let isDark = inside && matrix[Int(u), Int(v)]
        picture[y * width + x] = isDark != inverted ? 30 : 220
      }
    }
    for _ in 0..<blur {
      var next = picture
      for y in 1..<(height - 1) {
        for x in 1..<(width - 1) {
          var sum = 0.0
          for j in -1...1 { for i in -1...1 { sum += picture[(y + j) * width + x + i] } }
          next[y * width + x] = sum / 9
        }
      }
      picture = next
    }
    return picture.enumerated().map { i, value in
      let light = 1 - shade * Double(i % width) / Double(width)
      let jitter = noise > 0 ? Double(Int.random(in: -noise...noise, using: &generator)) : 0
      return UInt8(min(255, max(0, value * light + jitter)))
    }
  }

  func read(_ matrix: QRMatrix) -> [String] { QRDecoder.codes(luma: luma(matrix), width: width, height: height) }
}

private let link = "https://v57.dev/join#f4Yk2pQnS8dW1xZbTgH7vL"

@Test func decoderReadsEveryVersionAndLevel() throws {
  for length in [1, 14, 40, 106, 200, 400, 700, 1200] {
    for correction in KitQRCode.Correction.allCases {
      let text = String((0..<length).map { Character(UnicodeScalar(UInt8(33 + ($0 * 7) % 90))) })
      let matrix = try #require(QRMatrix.encode(Array(text.utf8), correction: correction))
      #expect(QRMatrix.text(of: matrix.modules, version: matrix.version) == text)
      let side = (matrix.size + 8) * 4
      #expect(Photo(width: side, height: side, module: 4).read(matrix) == [text], "version \(matrix.version)")
    }
  }
}

@Test func decoderReadsTurnedAndTiltedCodes() throws {
  for text in [link, "WIFI:T:WPA;S:Дом;P:пароль;;", String(repeating: link, count: 4)] {
    let matrix = try #require(QRMatrix.encode(Array(text.utf8)))
    for degrees in stride(from: 0, to: 360, by: 15) {
      let photo = Photo(module: 280 / Double(matrix.size), angle: Double(degrees) * .pi / 180, tilt: 0.25)
      #expect(photo.read(matrix) == [text], "\(degrees)°, version \(matrix.version)")
    }
  }
}

@Test func decoderReadsPoorPictures() throws {
  let matrix = try #require(QRMatrix.encode(Array(link.utf8)))
  #expect(Photo(module: 8, angle: 0.3, blur: 3, noise: 25, shade: 0.7).read(matrix) == [link])
  #expect(Photo(module: 5, angle: 1, tilt: 0.2, blur: 1, noise: 20).read(matrix) == [link])
  #expect(Photo(module: 7, inverted: true).read(matrix) == [link])
  #expect(Photo(module: 7, angle: 0.2, mirrored: true).read(matrix) == [link])
  #expect(Photo(width: 120, height: 120, module: 3).read(matrix) == [link])
}

@Test func decoderCorrectsDamage() throws {
  let matrix = try #require(QRMatrix.encode(Array(link.utf8), correction: .high))
  var modules = matrix.modules
  // A logo over the middle
  let middle = matrix.size / 2
  for y in (middle - 4)...(middle + 4) { for x in (middle - 4)...(middle + 4) { modules[y * matrix.size + x] = true } }
  #expect(QRMatrix.text(of: modules, version: matrix.version) == link)

  let data = (0..<30).map { UInt8($0 * 5) }
  let block = data + QRMatrix.reedSolomonRemainder(data, QRMatrix.reedSolomonDivisor(16))
  var broken = block
  for i in [0, 7, 13, 21, 29, 33, 40, 45] { broken[i] ^= UInt8(i + 1) }
  #expect(QRMatrix.reedSolomonCorrected(broken, ecc: 16) == block)
  broken[3] ^= 9
  #expect(QRMatrix.reedSolomonCorrected(broken, ecc: 16) != block)
}

@Test func decoderReadsNumbersAndCapitals() {
  // ISO/IEC 18004's example: 01234567
  #expect(QRMatrix.text(of: [0b0001_0000, 0b0010_0000, 0b0000_1100, 0b0101_0110, 0b0110_0001, 0b1000_0000], version: 1) == "01234567")
  // and AC-42
  #expect(QRMatrix.text(of: [0b0010_0000, 0b0010_1001, 0b1100_1110, 0b1110_0111, 0b0010_0001, 0b0000_0000], version: 1) == "AC-42")
}

@Test func decoderFindsNothingInNoise() {
  var generator = Noise()
  let noise = (0..<(320 * 240)).map { _ in UInt8.random(in: 0...255, using: &generator) }
  #expect(QRDecoder.codes(luma: noise, width: 320, height: 240).isEmpty)
  #expect(QRDecoder.codes(luma: [], width: 320, height: 240).isEmpty)
}
