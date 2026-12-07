import AVFoundation
import Flutter
import UIKit
import UniformTypeIdentifiers

private let minToneMs = 200
private let maxToneMs = 29000

private enum ToneError: Error {
  case invalidAudio, invalidChoice, microphone, unavailable
}

final class ToneBridge: NSObject, UIDocumentPickerDelegate, AVAudioPlayerDelegate {
  private let channel: FlutterMethodChannel
  private let worker = DispatchQueue(label: "suisui.tones")
  private let files = FileManager.default
  private let temporary: URL
  private let library: URL
  private var picker: FlutterResult?
  private var recorder: AVAudioRecorder?
  private var recording: URL?
  private var player: AVAudioPlayer?
  private var previewFile: URL?
  private var playbackGeneration = 0

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "suisui/tones", binaryMessenger: messenger)
    temporary = FileManager.default.temporaryDirectory
      .appendingPathComponent("tone_drafts", isDirectory: true)
    library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Sounds", isDirectory: true)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterError(code: "audio", message: "声音功能暂时不可用。", details: nil))
        return
      }
      self.handle(call, result: result)
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(pauseAudio),
      name: UIApplication.didEnterBackgroundNotification, object: nil)
    worker.async { [weak self] in self?.clearExpiredDrafts() }
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    do {
      switch call.method {
      case "pick":
        try pick(result)
      case "record":
        requestRecording(result)
      case "finishRecording":
        try finishRecording(result)
      case "cancelRecording":
        clearRecording()
        result(nil)
      case "discard":
        work(result) { try self.removeFile(at: self.source(args)); return nil }
      case "playTone":
        let file: URL
        if args["reminder"] as? Bool == true {
          guard let prepared = try reminderTone(args) else { throw ToneError.invalidChoice }
          file = prepared
        } else { file = try tone(args) }
        try play(file, draft: false)
        result(nil)
      case "playClip":
        preview(args, result: result)
      case "stopPlayback":
        stopPlayback()
        result(nil)
      case "installBuiltin":
        work(result) {
          let file = try self.tone(args, builtinOnly: true)
          guard let data = args["data"] as? FlutterStandardTypedData
          else { throw ToneError.invalidChoice }
          try self.ensureDirectory(self.library)
          if !self.files.fileExists(atPath: file.path) {
            try data.data.write(to: file, options: .atomic)
          }
          return nil
        }
      case "saveClip":
        work(result) {
          let file = try self.tone(args)
          try self.ensureDirectory(self.library)
          let draft = self.library.appendingPathComponent("pending_\(UUID().uuidString).wav")
          defer { try? self.removeFile(at: draft) }
          try self.renderClip(args, destination: draft)
          try self.files.moveItem(at: draft, to: file)
          return nil
        }
      case "toneData":
        work(result) {
          if args["id"] as? String == "system" { return nil }
          return FlutterStandardTypedData(bytes: try Data(contentsOf: self.tone(args)))
        }
      case "installReminder":
        work(result) {
          guard let file = try self.reminderTone(args),
                let data = args["data"] as? FlutterStandardTypedData
          else { throw ToneError.invalidChoice }
          try self.ensureDirectory(self.library)
          try data.data.write(to: file, options: .atomic)
          return nil
        }
      case "removeTone":
        work(result) {
          try self.removeFile(at: self.tone(args))
          if let file = try self.reminderTone(args) { try self.removeFile(at: file) }
          return nil
        }
      case "notificationSound":
        work(result) {
          guard let file = try self.reminderTone(args) else { return nil }
          return self.files.fileExists(atPath: file.path) ? file.lastPathComponent : nil
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(failure(error))
    }
  }

  private func pick(_ result: @escaping FlutterResult) throws {
    guard picker == nil, let controller = frontController() else { throw ToneError.unavailable }
    stopPlayback()
    let document = UIDocumentPickerViewController(forOpeningContentTypes: [.audio], asCopy: true)
    document.delegate = self
    picker = result
    controller.present(document, animated: true)
  }

  private func frontController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    var current = scenes.first { $0.activationState == .foregroundActive }?
      .windows.first(where: { $0.isKeyWindow })?.rootViewController
    while let presented = current?.presentedViewController { current = presented }
    return current
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let reply = picker
    picker = nil
    reply?(nil)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    guard let reply = picker else { return }
    picker = nil
    guard let source = urls.first else { reply(nil); return }
    work(reply) {
      let accessed = source.startAccessingSecurityScopedResource()
      defer { if accessed { source.stopAccessingSecurityScopedResource() } }
      let size = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
      guard size <= 128 * 1024 * 1024 else { throw ToneError.invalidAudio }
      let suffix = source.pathExtension.lowercased()
      let ext = self.matches(suffix, "[a-z0-9]{1,8}") ? suffix : "audio"
      let draft = try self.newFile("source", extension: ext)
      do {
        try self.files.copyItem(at: source, to: draft)
        return try self.metadata(draft, name: source.deletingPathExtension().lastPathComponent)
      } catch {
        try? self.removeFile(at: draft)
        throw error
      }
    }
  }

  private func requestRecording(_ result: @escaping FlutterResult) {
    let begin: (Bool) -> Void = { [weak self] allowed in
      DispatchQueue.main.async {
        guard let self else { return }
        do {
          guard allowed else { throw ToneError.microphone }
          try self.startRecording()
          result(nil)
        } catch {
          result(self.failure(error))
        }
      }
    }
    if #available(iOS 17.0, *) {
      AVAudioApplication.requestRecordPermission(completionHandler: begin)
    } else {
      AVAudioSession.sharedInstance().requestRecordPermission(begin)
    }
  }

  private func startRecording() throws {
    guard recording == nil else { throw ToneError.unavailable }
    stopPlayback()
    let location = try newFile("source", extension: "m4a")
    let session = AVAudioSession.sharedInstance()
    do {
      try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
      try session.setActive(true)
      let capture = try AVAudioRecorder(url: location, settings: [
        AVFormatIDKey: kAudioFormatMPEG4AAC,
        AVSampleRateKey: 44100,
        AVNumberOfChannelsKey: 1,
        AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
      ])
      guard capture.record(forDuration: Double(maxToneMs) / 1000) else {
        throw ToneError.unavailable
      }
      recorder = capture
      recording = location
    } catch {
      try? removeFile(at: location)
      deactivateSession()
      throw error
    }
  }

  private func finishRecording(_ result: @escaping FlutterResult) throws {
    guard let file = recording else { throw ToneError.invalidAudio }
    recorder?.stop()
    recorder = nil
    recording = nil
    deactivateSession()
    work(result) {
      do { return try self.metadata(file, name: "我的录音") }
      catch {
        try? self.removeFile(at: file)
        throw error
      }
    }
  }

  private func clearRecording() {
    guard let file = recording else { return }
    recorder?.stop()
    recorder = nil
    recording = nil
    try? removeFile(at: file)
    deactivateSession()
  }

  private func preview(_ args: [String: Any], result: @escaping FlutterResult) {
    stopPlayback()
    let generation = playbackGeneration
    worker.async {
      var draft: URL?
      do {
        let file = try self.newFile("preview", extension: "wav")
        draft = file
        try self.renderClip(args, destination: file)
        DispatchQueue.main.async {
          if self.playbackGeneration != generation {
            try? self.removeFile(at: file)
            result(nil)
            return
          }
          do {
            try self.play(file, draft: true)
            result(nil)
          } catch {
            try? self.removeFile(at: file)
            result(self.failure(error))
          }
        }
      } catch {
        if let draft { try? self.removeFile(at: draft) }
        DispatchQueue.main.async { result(self.failure(error)) }
      }
    }
  }

  private func play(_ url: URL, draft: Bool) throws {
    stopPlayback()
    let next = try AVAudioPlayer(contentsOf: url)
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.playback, options: [.mixWithOthers])
    try session.setActive(true)
    next.delegate = self
    player = next
    previewFile = draft ? url : nil
    guard next.play() else {
      stopPlayback()
      throw ToneError.invalidAudio
    }
  }

  func audioPlayerDidFinishPlaying(_ sender: AVAudioPlayer, successfully flag: Bool) {
    if player === sender { stopPlayback() }
  }

  private func stopPlayback() {
    playbackGeneration += 1
    let hadPlayer = player != nil
    player?.stop()
    player = nil
    if let file = previewFile { try? removeFile(at: file) }
    previewFile = nil
    if hadPlayer { deactivateSession() }
  }

  @objc private func pauseAudio() {
    stopPlayback()
    clearRecording()
  }

  private func deactivateSession() {
    try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
  }

  private func metadata(_ url: URL, name: String) throws -> [String: Any] {
    let file = try AVAudioFile(forReading: url)
    let duration = Double(file.length) / file.processingFormat.sampleRate * 1000
    guard duration.isFinite, duration >= Double(minToneMs), duration <= Double(Int32.max)
    else { throw ToneError.invalidAudio }
    return ["token": url.lastPathComponent, "name": name, "lengthMs": Int(duration)]
  }

  private func renderClip(_ args: [String: Any], destination: URL) throws {
    guard let start = args["startMs"] as? Int, let end = args["endMs"] as? Int
    else { throw ToneError.invalidChoice }
    try ToneClip.render(source: source(args), destination: destination, startMs: start, endMs: end)
  }

  private func newFile(_ prefix: String, extension suffix: String) throws -> URL {
    try ensureDirectory(temporary)
    let key = UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
    return temporary.appendingPathComponent("\(prefix)_\(key).\(suffix)")
  }

  private func source(_ args: [String: Any]) throws -> URL {
    guard let token = args["token"] as? String, matches(token, "source_[a-f0-9]{32}\\.[a-z0-9]{1,8}")
    else { throw ToneError.invalidChoice }
    return temporary.appendingPathComponent(token)
  }

  private func tone(_ args: [String: Any], builtinOnly: Bool = false) throws -> URL {
    guard let id = args["id"] as? String else { throw ToneError.invalidChoice }
    let builtin = id == "berry_bell" || id == "moon_glow" || matches(id, "preset_[a-z][a-z0-9_]{0,39}")
    guard builtin || (!builtinOnly && matches(id, "custom_[a-f0-9]{32}"))
    else { throw ToneError.invalidChoice }
    return library.appendingPathComponent(id).appendingPathExtension("wav")
  }

  private func reminderTone(_ args: [String: Any]) throws -> URL? {
    if args["id"] as? String == "system" { return nil }
    let original = try tone(args)
    return library.appendingPathComponent("long29_v1_" + original.lastPathComponent)
  }

  private func matches(_ string: String, _ pattern: String) -> Bool {
    string.range(of: "^\(pattern)$", options: .regularExpression) != nil
  }

  private func ensureDirectory(_ url: URL) throws {
    try files.createDirectory(at: url, withIntermediateDirectories: true)
  }

  private func removeFile(at url: URL) throws {
    if files.fileExists(atPath: url.path) { try files.removeItem(at: url) }
  }

  private func clearExpiredDrafts() {
    let contents = try? files.contentsOfDirectory(
      at: temporary, includingPropertiesForKeys: [.contentModificationDateKey])
    let cutoff = Date().addingTimeInterval(-86400)
    for file in contents ?? [] {
      let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey])
        .contentModificationDate
      if let modified, modified < cutoff { try? removeFile(at: file) }
    }
  }

  private func work(_ result: @escaping FlutterResult, _ operation: @escaping () throws -> Any?) {
    worker.async {
      do {
        let value = try operation()
        DispatchQueue.main.async { result(value) }
      } catch {
        DispatchQueue.main.async { result(self.failure(error)) }
      }
    }
  }

  private func failure(_ error: Error) -> FlutterError {
    if case ToneError.microphone = error {
      return FlutterError(code: "microphone", message: "请在系统设置中允许使用麦克风。", details: nil)
    }
    return FlutterError(
      code: "audio", message: "无法处理这段声音，请检查文件格式或重试。",
      details: String(describing: error))
  }
}
