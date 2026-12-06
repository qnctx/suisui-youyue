import 'dart:math' as math;

import 'package:flutter/services.dart';

const maxToneMs = 29000;
const minToneMs = 200;
const systemTone = Tone('system', '系统默认');
const builtInTones = [
  Tone('berry_bell', '草莓叮咚', lengthMs: 1550),
  Tone('moon_glow', '月亮晚安', lengthMs: 2180),
];

class Tone {
  const Tone(this.id, this.name, {this.lengthMs});

  final String id;
  final String name;
  final int? lengthMs;
}

class AudioSource {
  const AudioSource(this.token, this.name, this.lengthMs);

  factory AudioSource.fromMap(Map<Object?, Object?> map) => AudioSource(
    map['token'] as String,
    map['name'] as String,
    map['lengthMs'] as int,
  );

  final String token;
  final String name;
  final int lengthMs;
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

  Future<AudioSource?> pick() async {
    final source = await _channel.invokeMapMethod<Object?, Object?>('pick');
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
    await _ensureBuiltin(tone.id);
    await _channel.invokeMethod<void>('playTone', {'id': tone.id});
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
    return _channel.invokeMethod<String>('notificationSound', {'id': id});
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
