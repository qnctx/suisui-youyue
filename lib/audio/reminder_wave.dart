import 'dart:math' as math;
import 'dart:typed_data';

// Keep custom iOS notification sounds strictly below Apple's 30-second limit.
const reminderSoundMs = 29000;
const reminderSoundVersion = 'long29_v1';

Uint8List prepareReminderWave(Uint8List source) {
  final input = ByteData.sublistView(source);
  bool marker(int offset, String value) =>
      offset + value.length <= source.length &&
      String.fromCharCodes(source.sublist(offset, offset + value.length)) ==
          value;
  if (source.length < 44 || !marker(0, 'RIFF') || !marker(8, 'WAVE')) {
    throw const FormatException('铃声不是有效的 WAV 文件');
  }
  int? rate;
  int? start;
  int? size;
  for (var cursor = 12; cursor + 8 <= source.length;) {
    final length = input.getUint32(cursor + 4, Endian.little);
    final data = cursor + 8;
    if (length > source.length - data) {
      throw const FormatException('WAV 文件不完整');
    }
    if (marker(cursor, 'fmt ')) {
      if (length < 16 ||
          input.getUint16(data, Endian.little) != 1 ||
          input.getUint16(data + 2, Endian.little) != 1 ||
          input.getUint16(data + 14, Endian.little) != 16) {
        throw const FormatException('铃声必须为单声道 PCM16');
      }
      rate = input.getUint32(data + 4, Endian.little);
    } else if (marker(cursor, 'data')) {
      start = data;
      size = length;
    }
    cursor = data + length + (length.isOdd ? 1 : 0);
  }
  if (rate == null ||
      rate < 8000 ||
      rate > 192000 ||
      start == null ||
      size == null ||
      size.isOdd ||
      size < rate * 2 / 5 ||
      size > rate * 2 * 29) {
    throw const FormatException('铃声长度或采样率无效');
  }
  final frames = size ~/ 2;
  final targetFrames = rate * reminderSoundMs ~/ 1000;
  final pauseFrames = frames < targetFrames ? rate ~/ 4 : 0;
  final cycle = Uint8List(size + pauseFrames * 2)
    ..setRange(0, size, source, start);
  final cycleData = ByteData.sublistView(cycle);
  final fade = math.min(rate ~/ 200, frames ~/ 2);
  for (var i = 0; i < fade; i++) {
    for (final frame in [i, frames - 1 - i]) {
      final sample = cycleData.getInt16(frame * 2, Endian.little);
      cycleData.setInt16(frame * 2, (sample * i / fade).round(), Endian.little);
    }
  }
  final bytes = targetFrames * 2;
  final output = Uint8List(44 + bytes);
  final header = ByteData.sublistView(output);
  void text(int offset, String value) =>
      output.setRange(offset, offset + value.length, value.codeUnits);
  text(0, 'RIFF');
  header.setUint32(4, bytes + 36, Endian.little);
  text(8, 'WAVEfmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, 1, Endian.little);
  header.setUint32(24, rate, Endian.little);
  header.setUint32(28, rate * 2, Endian.little);
  header.setUint16(32, 2, Endian.little);
  header.setUint16(34, 16, Endian.little);
  text(36, 'data');
  header.setUint32(40, bytes, Endian.little);
  for (var offset = 44; offset < output.length; offset += cycle.length) {
    final count = math.min(cycle.length, output.length - offset);
    output.setRange(offset, offset + count, cycle);
  }
  // Fade the final partial repetition rather than cut it off mid-wave.
  for (var i = 0; i < fade; i++) {
    final offset = output.length - 2 - i * 2;
    final sample = header.getInt16(offset, Endian.little);
    header.setInt16(offset, (sample * i / fade).round(), Endian.little);
  }
  return output;
}
