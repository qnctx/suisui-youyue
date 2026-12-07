import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:suisui_youyue/audio/reminder_wave.dart';
import 'package:suisui_youyue/audio/tones.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('全部12个短铃声生成29秒PCM，结尾仍有声音且不修改原片段', () {
    for (final tone in builtInTones) {
      final file = File('assets/tones/${tone.id}.wav');
      final source = file.readAsBytesSync();
      final original = Uint8List.fromList(source);
      final prepared = prepareReminderWave(source);
      final data = ByteData.sublistView(prepared);
      final rate = data.getUint32(24, Endian.little);
      final bytes = data.getUint32(40, Endian.little);
      expect(bytes / (rate * 2), 29, reason: tone.id);
      expect(prepared.length, bytes + 44);
      expect(data.getUint16(22, Endian.little), 1);
      expect(data.getUint16(34, Endian.little), 16);
      expect(
        prepared
            .sublist(prepared.length - rate * 2 * 3)
            .any((byte) => byte != 0),
        isTrue,
        reason: tone.id,
      );
      expect(data.getInt16(prepared.length - 2, Endian.little), 0);
      expect(source, original);
    }
  });

  test('损坏的文件和未解码的立体声音频明确拒绝', () {
    expect(() => prepareReminderWave(Uint8List(20)), throwsFormatException);
    final wave = File('assets/tones/berry_bell.wav').readAsBytesSync();
    ByteData.sublistView(wave).setUint16(22, 2, Endian.little);
    expect(() => prepareReminderWave(wave), throwsFormatException);
    final truncated = File('assets/tones/berry_bell.wav').readAsBytesSync();
    expect(
      () => prepareReminderWave(Uint8List.sublistView(truncated, 0, 50)),
      throwsFormatException,
    );
  });

  test('试听和通知使用同一长文件，已生成的文件不重复处理', () async {
    const channel = MethodChannel('suisui/tones');
    Uint8List? installed;
    var decoded = 0;
    Map<Object?, Object?>? playback;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments as Map<Object?, Object?>?;
          switch (call.method) {
            case 'installBuiltin':
              return null;
            case 'notificationSound':
              return installed == null ? null : 'long29_v1_berry_bell.wav';
            case 'toneData':
              decoded++;
              return File('assets/tones/berry_bell.wav').readAsBytesSync();
            case 'installReminder':
              installed = args!['data'] as Uint8List;
              return null;
            case 'playTone':
              playback = args;
              return null;
            default:
              return null;
          }
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final audio = ToneAudio();
    await audio.playTone(builtInTones.first);
    expect(playback, {'id': 'berry_bell', 'reminder': true});
    expect(
      await audio.notificationSound('berry_bell'),
      'long29_v1_berry_bell.wav',
    );
    expect(decoded, 1);
    expect(installed, isNotNull);
  });
}
