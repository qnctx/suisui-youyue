import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

import '../audio/tones.dart';
import '../daybook.dart';
import '../domain/annual_date.dart';
import '../domain/event.dart';
import 'date_editor.dart';
import 'occurrence_preview.dart';
import 'phone.dart';
import 'reminder_time_picker.dart';
import 'tone_picker.dart';

class EventEditor extends StatefulWidget {
  const EventEditor({super.key, required this.book, this.event});

  final Daybook book;
  final Event? event;

  @override
  State<EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<EventEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.event?.name);
  late AnnualDate? _date = widget.event?.date;
  late EventKind _kind = widget.event?.kind ?? EventKind.birthday;
  late Reminder _reminder = widget.event?.reminder ?? Reminder.sameDay;
  late Reminder _lastEnabled = _reminder == Reminder.off
      ? Reminder.sameDay
      : _reminder;
  late String? _tone = widget.event == null
      ? builtInTones.first.id
      : widget.event!.toneId;
  late TimeOfDay _time = TimeOfDay(
    hour: widget.event?.reminderHour ?? 9,
    minute: widget.event?.reminderMinute ?? 0,
  );
  bool _expanded = false;
  bool _busy = false;
  bool _dateRequired = false;
  String? _error;

  bool get _dirty {
    final old = widget.event;
    return _name.text.trim() != (old?.name ?? '') ||
        _date?.label != old?.date.label ||
        _kind != (old?.kind ?? EventKind.birthday) ||
        _reminder != (old?.reminder ?? Reminder.sameDay) ||
        _tone != (old == null ? builtInTones.first.id : old.toneId) ||
        _time.hour != (old?.reminderHour ?? 9) ||
        _time.minute != (old?.reminderMinute ?? 0);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final now = widget.book.clock();
    final date = await Navigator.of(context).push<AnnualDate>(
      phoneRoute(
        (_) => DateEditor(
          book: widget.book,
          initial:
              _date ??
              AnnualDate(
                calendar: CalendarKind.solar,
                month: now.month,
                day: now.day,
              ),
        ),
        editor: true,
      ),
    );
    if (date == null || !mounted) return;
    setState(() {
      _date = date;
      _dateRequired = false;
    });
  }

  Future<void> _chooseTone() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final tone = await Navigator.of(context).push<Tone>(
      phoneRoute((_) => TonePickerPage(book: widget.book, selected: _tone)),
    );
    if (tone != null && mounted) {
      setState(() => _tone = tone == systemTone ? null : tone.id);
    }
  }

  Future<void> _chooseReminder() async {
    final next = await _choose(
      '什么时候提醒',
      Reminder.values.where((item) => item != Reminder.off),
      (item) => item.label,
    );
    if (next != null && mounted) {
      setState(() {
        _reminder = next;
        _lastEnabled = next;
      });
    }
  }

  Future<void> _chooseTime() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final time = await pickReminderTime(context, _time);
    if (time != null && mounted) setState(() => _time = time);
  }

  Future<T?> _choose<T>(
    String title,
    Iterable<T> choices,
    String Function(T) label,
  ) {
    if (usesCupertino) {
      return ios.showCupertinoModalPopup<T>(
        context: context,
        builder: (context) => ios.CupertinoActionSheet(
          title: Text(title),
          actions: [
            for (final item in choices)
              ios.CupertinoActionSheetAction(
                onPressed: () => Navigator.pop(context, item),
                child: Text(label(item)),
              ),
          ],
          cancelButton: ios.CupertinoActionSheetAction(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
        ),
      );
    }
    return showModalBottomSheet<T>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              for (final item in choices)
                ListTile(
                  title: Text(label(item)),
                  onTap: () => Navigator.pop(context, item),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _close() async {
    if (_busy) return;
    if (_dirty &&
        !await confirmPhone(
          context,
          title: '放弃这次编辑？',
          message: '这次修改还没有保存。',
          action: '放弃',
        )) {
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  Future<void> _apply(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '无法写入本机，请重试。';
        });
      }
    }
  }

  void _save() {
    final invalid = _form.currentState!.validateGranularly();
    setState(() => _dateRequired = _date == null);
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(invalid.first.context);
      return;
    }
    if (_date == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final record = Event(
      id: widget.event?.id,
      name: _name.text,
      kind: _kind,
      date: _date!,
      reminder: _reminder,
      toneId: _tone,
      reminderHour: _time.hour,
      reminderMinute: _time.minute,
    );
    _apply(() => widget.book.save(record));
  }

  Future<void> _delete() async {
    final event = widget.event!;
    if (await confirmPhone(
          context,
          title: '删除这条记录？',
          message: '「${event.name}」的待发提醒也会取消。',
          action: '删除',
        ) &&
        mounted) {
      await _apply(() => widget.book.delete(event.id!));
    }
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    final date = _date;
    final colors = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_busy && !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: PhoneFormPage(
        title: widget.event == null ? '新增日子' : '编辑日子',
        onClose: _close,
        child: AbsorbPointer(
          absorbing: _busy,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _form,
                onChanged: () => setState(() {}),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: [
                    TextFormField(
                      controller: _name,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(labelText: '名称'),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                          ? '请填写名称'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      color: colors.surfaceContainerLowest,
                      child: _EditRow(
                        icon: Icons.calendar_month_rounded,
                        title: '日期',
                        value: date?.label ?? '请选择日期',
                        onTap: _chooseDate,
                      ),
                    ),
                    if (_dateRequired)
                      Padding(
                        padding: const EdgeInsets.only(left: 12, top: 4),
                        child: Text(
                          '请选择日期后保存。',
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                    const SizedBox(height: 12),
                    Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      color: colors.surfaceContainerLowest,
                      child: Column(
                        children: [
                          SwitchListTile.adaptive(
                            secondary: Icon(
                              Icons.notifications_none_rounded,
                              color: colors.primary,
                            ),
                            title: const Text('提醒'),
                            value: _reminder != Reminder.off,
                            onChanged: (on) => setState(() {
                              _reminder = on ? _lastEnabled : Reminder.off;
                            }),
                          ),
                          if (_reminder != Reminder.off) ...[
                            _EditRow(
                              icon: Icons.schedule_rounded,
                              title: '提前提醒',
                              value: _reminder.label,
                              onTap: _chooseReminder,
                            ),
                            _EditRow(
                              icon: Icons.schedule_rounded,
                              title: '提醒时间',
                              value: clockLabel(_time.hour, _time.minute),
                              onTap: _chooseTime,
                            ),
                            _EditRow(
                              icon: Icons.music_note_rounded,
                              title: '铃声',
                              value: book.toneFor(_tone).name,
                              onTap: _chooseTone,
                            ),
                          ],
                        ],
                      ),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _expanded = !_expanded),
                        icon: Icon(
                          _expanded ? Icons.expand_less : Icons.expand_more,
                        ),
                        label: const Text('更多选项'),
                      ),
                    ),
                    if (_expanded)
                      Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        elevation: 0,
                        color: colors.surfaceContainerLowest,
                        child: _EditRow(
                          icon: Icons.label_outline_rounded,
                          title: '类型',
                          value: _kind.label,
                          onTap: () async {
                            final kind = await _choose(
                              '日子类型',
                              EventKind.values,
                              (item) => item.label,
                            );
                            if (kind != null && mounted) {
                              setState(() => _kind = kind);
                            }
                          },
                        ),
                      ),
                    if (date != null)
                      ListenableBuilder(
                        listenable: book,
                        builder: (context, _) => OccurrencePreview(
                          book: book,
                          date: date,
                          occurrence: book.calendar
                              .from(date, book.clock())
                              .first,
                          reminder: _reminder,
                          reminderHour: _time.hour,
                          reminderMinute: _time.minute,
                        ),
                      ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          _error!,
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _busy ? null : _save,
                      child: Text(_busy ? '处理中…' : '保存'),
                    ),
                    if (widget.event != null)
                      TextButton(
                        onPressed: _busy ? null : _delete,
                        style: TextButton.styleFrom(
                          foregroundColor: colors.error,
                        ),
                        child: const Text('删除记录'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EditRow extends StatelessWidget {
  const _EditRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
    title: Text(title),
    subtitle: Text(value),
    trailing: const Icon(Icons.chevron_right),
    onTap: onTap,
  );
}
