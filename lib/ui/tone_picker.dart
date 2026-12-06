import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/tones.dart';
import '../daybook.dart';
import 'phone.dart';

class TonePickerPage extends StatefulWidget {
  const TonePickerPage({super.key, required this.book, this.selected});

  final Daybook book;
  final String? selected;

  @override
  State<TonePickerPage> createState() => _TonePickerPageState();
}

class _TonePickerPageState extends State<TonePickerPage> {
  Timer? _preview;
  String? _playing;
  String? _error;
  bool _busy = false;

  ToneAudio get _audio => widget.book.audio;

  Future<void> _pick({required bool record}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    AudioSource? source;
    try {
      await _stop();
      if (!mounted) return;
      source = record
          ? await Navigator.of(context).push<AudioSource>(
              phoneRoute((_) => _Recorder(audio: _audio), editor: true),
            )
          : await _audio.pick();
      if (source == null || !mounted) return;
      final draft = source;
      final tone = await Navigator.of(context).push<Tone>(
        phoneRoute(
          (_) => _ClipEditor(book: widget.book, source: draft),
          editor: true,
        ),
      );
      if (tone != null && mounted) Navigator.pop(context, tone);
    } catch (error) {
      if (mounted) setState(() => _error = _soundError(error));
    } finally {
      if (source != null) await _safely(() => _audio.discard(source!));
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _play(Tone tone) async {
    final wasPlaying = _playing == tone.id;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _stop();
      if (wasPlaying || !mounted) return;
      await _audio.playTone(tone);
      if (!mounted) {
        await _safely(_audio.stopPlayback);
        return;
      }
      setState(() => _playing = tone.id);
      _preview = Timer(Duration(milliseconds: tone.lengthMs!), () {
        if (mounted) setState(() => _playing = null);
      });
    } catch (error) {
      if (mounted) setState(() => _error = _soundError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stop() async {
    _preview?.cancel();
    if (_playing != null) {
      if (mounted) setState(() => _playing = null);
      await _audio.stopPlayback();
    }
  }

  Future<void> _remove(Tone tone) async {
    if (widget.book.usesTone(tone.id)) {
      setState(() => _error = '有日子正在使用「${tone.name}」。请先更换那条记录的铃声。');
      return;
    }
    if (!await confirmPhone(
          context,
          title: '删除这首铃声？',
          message: '「${tone.name}」会从本机铃声列表移除。',
          action: '删除',
        ) ||
        !mounted) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _stop();
      await widget.book.deleteTone(tone.id);
    } catch (error) {
      if (mounted) setState(() => _error = _soundError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _preview?.cancel();
    if (_playing != null) unawaited(_safely(_audio.stopPlayback));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_busy,
      child: PhoneFormPage(
        title: '选择铃声',
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListenableBuilder(
              listenable: widget.book,
              builder: (context, _) => ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                children: [
                  for (final tone in widget.book.tones)
                    Card(
                      elevation: 0,
                      color: (widget.selected ?? systemTone.id) == tone.id
                          ? colors.primaryContainer
                          : colors.surfaceContainerLowest,
                      child: ListTile(
                        leading: Icon(
                          (widget.selected ?? systemTone.id) == tone.id
                              ? Icons.check_circle_rounded
                              : Icons.music_note_rounded,
                          color: colors.primary,
                        ),
                        title: Text(tone.name),
                        subtitle: tone.lengthMs == null
                            ? null
                            : Text(_shortDuration(tone.lengthMs!)),
                        trailing: tone.lengthMs == null
                            ? null
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: _playing == tone.id
                                        ? '停止试听'
                                        : '试听 ${tone.name}',
                                    icon: Icon(
                                      _playing == tone.id
                                          ? Icons.stop_circle_outlined
                                          : Icons.play_circle_outline_rounded,
                                    ),
                                    onPressed: _busy ? null : () => _play(tone),
                                  ),
                                  if (tone.id.startsWith('custom_'))
                                    IconButton(
                                      tooltip: '删除铃声',
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                      ),
                                      onPressed: _busy
                                          ? null
                                          : () => _remove(tone),
                                    ),
                                ],
                              ),
                        onTap: _busy
                            ? null
                            : () => Navigator.pop(context, tone),
                      ),
                    ),
                  const SizedBox(height: 10),
                  _SourceButton(
                    label: '从文件导入',
                    icon: Icons.folder_open_rounded,
                    onTap: _busy ? null : () => _pick(record: false),
                  ),
                  _SourceButton(
                    label: '录一段声音',
                    icon: Icons.mic_none_rounded,
                    onTap: _busy ? null : () => _pick(record: true),
                  ),
                  if (_busy) const LinearProgressIndicator(),
                  if (_error != null) _SoundNotice(_error!),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SourceButton extends StatelessWidget {
  const _SourceButton({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
    title: Text(label),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}

class _ClipEditor extends StatefulWidget {
  const _ClipEditor({required this.book, required this.source});

  final Daybook book;
  final AudioSource source;

  @override
  State<_ClipEditor> createState() => _ClipEditorState();
}

class _ClipEditorState extends State<_ClipEditor> {
  late final _name = TextEditingController(text: widget.source.name);
  late ClipRange _range = ClipRange.initial(widget.source);
  Timer? _preview;
  bool _playing = false;
  bool _busy = false;
  String? _error;

  ToneAudio get _audio => widget.book.audio;

  Future<void> _stop() async {
    _preview?.cancel();
    if (_playing) {
      setState(() => _playing = false);
      await _audio.stopPlayback();
    }
  }

  Future<void> _play() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_playing) {
        await _stop();
        return;
      }
      await _audio.playClip(widget.source, _range);
      if (!mounted) {
        await _safely(_audio.stopPlayback);
        return;
      }
      setState(() => _playing = true);
      _preview = Timer(Duration(milliseconds: _range.lengthMs), () {
        if (mounted) setState(() => _playing = false);
      });
    } catch (error) {
      if (mounted) setState(() => _error = _soundError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = '请给铃声取个名字。');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _stop();
      final tone = await widget.book.addTone(widget.source, _range, name);
      if (mounted) Navigator.pop(context, tone);
    } catch (error) {
      if (mounted) setState(() => _error = _soundError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _change(ClipRange range) {
    unawaited(_safely(_stop));
    setState(() => _range = range);
  }

  @override
  void dispose() {
    _preview?.cancel();
    if (_playing) unawaited(_safely(_audio.stopPlayback));
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final length = widget.source.lengthMs;
    return PopScope(
      canPop: !_busy,
      child: PhoneFormPage(
        title: '剪辑铃声',
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(20),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                TextField(
                  controller: _name,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: '铃声名称',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  '已选 ${_shortDuration(_range.lengthMs)} · 最长 29 秒',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                Text('开始　${_shortDuration(_range.startMs)}'),
                Slider(
                  key: const ValueKey('clipStart'),
                  value: _range.startMs.toDouble(),
                  max: length.toDouble(),
                  onChanged: _busy
                      ? null
                      : (value) =>
                            _change(_range.withStart(value.round(), length)),
                ),
                Text('结束　${_shortDuration(_range.endMs)}'),
                Slider(
                  key: const ValueKey('clipEnd'),
                  value: _range.endMs.toDouble(),
                  max: length.toDouble(),
                  onChanged: _busy
                      ? null
                      : (value) =>
                            _change(_range.withEnd(value.round(), length)),
                ),
                if (_error != null) _SoundNotice(_error!),
                if (_busy) const LinearProgressIndicator(),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _play,
                  icon: Icon(
                    _playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(_playing ? '停止试听' : '试听片段'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _busy ? null : _save,
                  child: const Text('保存并选用'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Recorder extends StatefulWidget {
  const _Recorder({required this.audio});

  final ToneAudio audio;

  @override
  State<_Recorder> createState() => _RecorderState();
}

class _RecorderState extends State<_Recorder> with WidgetsBindingObserver {
  final _elapsed = Stopwatch();
  Timer? _ticker;
  bool _recording = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.paused || !_recording) return;
    _ticker?.cancel();
    _elapsed.stop();
    unawaited(_safely(widget.audio.cancelRecording));
    setState(() {
      _recording = false;
      _error = '录音已中断，可以重新录制。';
    });
  }

  Future<void> _toggle() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_recording) {
        _ticker?.cancel();
        _elapsed.stop();
        _recording = false;
        final source = await widget.audio.stopRecording();
        if (mounted) {
          Navigator.pop(context, source);
        } else {
          await _safely(() => widget.audio.discard(source));
        }
      } else {
        await widget.audio.startRecording();
        if (!mounted) {
          await _safely(widget.audio.cancelRecording);
          return;
        }
        _recording = true;
        _elapsed
          ..reset()
          ..start();
        _ticker = Timer.periodic(const Duration(milliseconds: 100), (timer) {
          if (_elapsed.elapsedMilliseconds >= maxToneMs) {
            timer.cancel();
            unawaited(_toggle());
          } else if (mounted) {
            setState(() {});
          }
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = _soundError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    if (_recording) unawaited(_safely(widget.audio.cancelRecording));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: PhoneFormPage(
      title: '录一段声音',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 400),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              Icon(
                _recording ? Icons.mic_rounded : Icons.mic_none_rounded,
                size: 54,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 12),
              Text(
                _shortDuration(
                  math.min(_elapsed.elapsedMilliseconds, maxToneMs),
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              const Text('最长 29 秒', textAlign: TextAlign.center),
              if (_error != null) _SoundNotice(_error!),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _busy ? null : _toggle,
                icon: Icon(_recording ? Icons.stop_rounded : Icons.mic_rounded),
                label: Text(_recording ? '结束录音' : '开始录音'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _SoundNotice extends StatelessWidget {
  const _SoundNotice(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Text(
      message,
      style: TextStyle(color: Theme.of(context).colorScheme.error),
    ),
  );
}

String _shortDuration(int ms) {
  final seconds = (ms ~/ 1000) % 60;
  return '${ms ~/ 60000}:${seconds.toString().padLeft(2, '0')}.${(ms ~/ 100) % 10}';
}

String _soundError(Object error) {
  if (error is PlatformException && error.message != null) {
    return error.message!;
  }
  return '无法完成铃声操作，请重试。';
}

Future<void> _safely(Future<void> Function() cleanup) async {
  try {
    await cleanup();
  } on PlatformException {
    // Disposal can race a platform player that has already stopped.
  } on MissingPluginException {
    // A test or a detached engine has no native player to release.
  }
}
