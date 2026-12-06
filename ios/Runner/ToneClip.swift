import AVFoundation

enum ToneClip {
  enum ClipError: Error {
    case invalidRange, invalidAudio
  }

  static let minimumMs = 200
  static let maximumMs = 29000

  static func render(source: URL, destination: URL, startMs start: Int, endMs end: Int) throws {
    guard start >= 0, (minimumMs...maximumMs).contains(end - start)
    else { throw ClipError.invalidRange }

    let input = try AVAudioFile(forReading: source)
    let rate = input.processingFormat.sampleRate
    let channels = Int(input.processingFormat.channelCount)
    guard (8000...192000).contains(rate), (1...32).contains(channels)
    else { throw ClipError.invalidAudio }
    let from = AVAudioFramePosition(ceil(Double(start) * rate / 1000))
    let to = min(input.length, AVAudioFramePosition(ceil(Double(end) * rate / 1000)))
    guard to > from else { throw ClipError.invalidAudio }

    let output = try AVAudioFile(
      forWriting: destination,
      settings: [
        AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: rate,
        AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 16,
        AVLinearPCMIsFloatKey: false,
        AVLinearPCMIsBigEndianKey: false,
      ],
      commonFormat: .pcmFormatFloat32, interleaved: false)
    let batch: AVAudioFrameCount = 4096
    guard let samples = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: batch),
          let mixed = AVAudioPCMBuffer(pcmFormat: output.processingFormat, frameCapacity: batch),
          let inputs = samples.floatChannelData, let mono = mixed.floatChannelData?[0]
    else { throw ClipError.invalidAudio }

    input.framePosition = from
    var remaining = to - from
    var written: AVAudioFramePosition = 0
    while remaining > 0 {
      try input.read(into: samples, frameCount: AVAudioFrameCount(min(remaining, Int64(batch))))
      let count = Int(samples.frameLength)
      if count == 0 { break }
      for frame in 0..<count {
        var sum: Float = 0
        for channel in 0..<channels { sum += inputs[channel][frame] }
        mono[frame] = sum / Float(channels)
      }
      mixed.frameLength = samples.frameLength
      try output.write(from: mixed)
      remaining -= AVAudioFramePosition(count)
      written += AVAudioFramePosition(count)
    }
    guard Double(written) / rate * 1000 >= Double(minimumMs - 2)
    else { throw ClipError.invalidAudio }
  }
}
