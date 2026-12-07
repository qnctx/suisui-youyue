import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'reminder_wave.dart';

const maxToneMs = 29000;
const minToneMs = 200;
const systemTone = Tone('system', '系统默认');
const builtInTones = [
  Tone('berry_bell', '草莓叮咚', lengthMs: 1550),
  Tone('preset_sugar_drop', '小糖豆', lengthMs: 1060),
  Tone('preset_peach_pop', '蜜桃啵啵', lengthMs: 1270),
  Tone('preset_rabbit_knock', '小兔敲门', lengthMs: 1210),
  Tone('preset_star_wink', '星星眨眼', lengthMs: 1640),
  Tone('preset_kitten_steps', '猫咪小步', lengthMs: 1520),
  Tone('preset_cloud_chime', '云朵风铃', lengthMs: 1940),
  Tone('preset_raindrop', '雨滴跳跳', lengthMs: 1420),
  Tone('preset_honey_message', '蜂蜜来信', lengthMs: 1770),
  Tone('preset_cake_song', '奶油蛋糕', lengthMs: 2170),
  Tone('preset_little_party', '小小派对', lengthMs: 2050),
  Tone('moon_glow', '月亮晚安', lengthMs: 2180),
];

class Tone {
  const Tone(this.id, this.name, {this.lengthMs});

  final String id;
  final String name;
  final int? lengthMs;
}

class AudioSource {
  const AudioSource(this.token, this.name, this.lengthMs, {this.systemKey});

  factory AudioSource.fromMap(Map<Object?, Object?> map) => AudioSource(
    map['token'] as String,
    map['name'] as String,
    map['lengthMs'] as int,
    systemKey: map['systemKey'] as String?,
  );

  final String token;
  final String name;
  final int lengthMs;
  final String? systemKey;
}

class ClipRange {
  const ClipRange(this.startMs, this.endMs);

  factory ClipRange.initial(AudioSource source) =>
      ClipRange(0, math.min(source.lengthMs, maxToneMs));

  final int startMs;
  final int endMs;

  int get lengthMs => endMs - startMs;

  ClipRange withStart(int start, int sourceLength) {
    final next = start.clamp(0, sourceLength - minToneMs);
    return ClipRange(
      next,
      endMs.clamp(next + minToneMs, math.min(sourceLength, next + maxToneMs)),
    );
  }

  ClipRange withEnd(int end, int sourceLength) {
    final next = end.clamp(minToneMs, sourceLength);
    return ClipRange(
      startMs.clamp(math.max(0, next - maxToneMs), next - minToneMs),
      next,
    );
  }
}

class ToneAudio {
  final _channel = const MethodChannel('suisui/tones');
  final _installed = <String>{};

  Future<AudioSource?> pick() => _pick('pick');

  Future<AudioSource?> pickSystemTone() => _pick('pickSystemTone');

  Future<AudioSource?> _pick(String method) async {
    final source = await _channel.invokeMapMethod<Object?, Object?>(method);
    return source == null ? null : AudioSource.fromMap(source);
  }

  Future<void> startRecording() => _channel.invokeMethod<void>('record');

  Future<AudioSource> stopRecording() async => AudioSource.fromMap(
    (await _channel.invokeMapMethod<Object?, Object?>('finishRecording'))!,
  );

  Future<void> cancelRecording() =>
      _channel.invokeMethod<void>('cancelRecording');

  Future<void> discard(AudioSource source) =>
      _channel.invokeMethod<void>('discard', {'token': source.token});

  Future<void> playTone(Tone tone) async {
    final sound = await notificationSound(tone.id);
    if (sound == null) {
      throw PlatformException(
        code: 'audio',
        message: '系统默认铃声当前不可试听，请选择应用内置铃声。',
      );
    }
    await _channel.invokeMethod<void>('playTone', {
      'id': tone.id,
      'reminder': true,
    });
  }

  Future<void> playClip(AudioSource source, ClipRange range) =>
      _channel.invokeMethod<void>('playClip', _clipArgs(source, range));

  Future<void> stopPlayback() => _channel.invokeMethod<void>('stopPlayback');

  Future<void> save(AudioSource source, ClipRange range, String id) => _channel
      .invokeMethod<void>('saveClip', {..._clipArgs(source, range), 'id': id});

  Future<void> remove(String id) =>
      _channel.invokeMethod<void>('removeTone', {'id': id});

  Future<String?> notificationSound(String id) async {
    await _ensureBuiltin(id);
    final args = {'id': id};
    final cached = await _channel.invokeMethod<String>(
      'notificationSound',
      args,
    );
    if (cached != null) return cached;
    final data = await _channel.invokeMethod<Uint8List>('toneData', args);
    if (data == null) return null;
    final prepared = prepareReminderWave(data);
    await _channel.invokeMethod<void>('installReminder', {
      'id': id,
      'data': prepared,
    });
    return _channel.invokeMethod<String>('notificationSound', args);
  }

  Future<void> _ensureBuiltin(String id) async {
    if (_installed.contains(id) || !builtInTones.any((tone) => tone.id == id)) {
      return;
    }
    final data = await rootBundle.load('assets/tones/$id.wav');
    await _channel.invokeMethod<void>('installBuiltin', {
      'id': id,
      'data': data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    });
    _installed.add(id);
  }

  Map<String, Object> _clipArgs(AudioSource source, ClipRange range) => {
    'token': source.token,
    'startMs': range.startMs,
    'endMs': range.endMs,
  };
}
