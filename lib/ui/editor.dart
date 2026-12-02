import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../daybook.dart';
import '../domain/annual_date.dart';
import '../domain/event.dart';
import '../notifications/reminders.dart';

class EventEditor extends StatefulWidget {
  const EventEditor({super.key, required this.book, this.event});
  final Daybook book;
  final Event? event;

  @override
  State<EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<EventEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _year;
  late EventKind _kind;
  late CalendarKind _calendar;
  late Reminder _reminder;
  late int _month;
  late int _day;
  late bool _leap;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    final now = widget.book.clock();
    _name = TextEditingController(text: event?.name);
    _year = TextEditingController(text: event?.date.year?.toString());
    _kind = event?.kind ?? EventKind.birthday;
    _calendar = event?.date.calendar ?? CalendarKind.solar;
    _reminder = event?.reminder ?? Reminder.sameDay;
    _month = event?.date.month ?? now.month;
    _day = event?.date.day ?? now.day;
    _leap = event?.date.leapMonth ?? false;
  }

  @override
  void dispose() {
    _name.dispose();
    _year.dispose();
    super.dispose();
  }

  AnnualDate? get _original {
    final text = _year.text.trim();
    final year = int.tryParse(text);
    if (text.isNotEmpty && (year == null || year < 1 || year > 9999)) {
      return null;
    }
    return AnnualDate(
      calendar: _calendar,
      month: _month,
      day: _day,
      year: year,
      leapMonth: _leap,
    );
  }

  void _changeDate({CalendarKind? calendar, int? month}) {
    setState(() {
      _calendar = calendar ?? _calendar;
      _month = month ?? _month;
      if (_calendar == CalendarKind.solar) _leap = false;
      _day = math.min(_day, maxOriginalDay(_calendar, _month));
    });
  }

  Future<void> _apply(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await operation();
      if (mounted) Navigator.of(context).pop();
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
    if (!_form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final event = Event(
      id: widget.event?.id,
      name: _name.text,
      kind: _kind,
      date: _original!,
      reminder: _reminder,
    );
    _apply(() => widget.book.save(event));
  }

  Future<void> _delete() async {
    final event = widget.event!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这条记录？'),
        content: Text('「${event.name}」的待发提醒也会取消。'),
        scrollable: true,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('保留'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _apply(() => widget.book.delete(event.id!));
    }
  }

  Widget _numbers(
    String label,
    int value,
    int count,
    String Function(int) format,
    ValueChanged<int> select,
  ) => InputDecorator(
    decoration: InputDecoration(labelText: label),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<int>(
        key: ValueKey(label),
        value: value,
        isExpanded: true,
        itemHeight: null,
        items: [
          for (var i = 1; i <= count; i++)
            DropdownMenuItem(
              value: i,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(format(i)),
              ),
            ),
        ],
        onChanged: (value) {
          if (value != null) select(value);
        },
      ),
    ),
  );

  Widget _choices<T>(
    String label,
    List<T> items,
    T selected,
    String Function(T) text,
    ValueChanged<T> choose,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 4),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final item in items)
            ChoiceChip(
              label: Text(text(item)),
              selected: selected == item,
              showCheckmark: false,
              onSelected: (_) => choose(item),
            ),
        ],
      ),
    ],
  );

  Widget _preview() {
    final original = _original;
    if (original == null) return const SizedBox.shrink();
    final now = widget.book.clock();
    final next = widget.book.calendar.from(original, now).first;
    final lead = _reminder.days;
    String? reminderText;
    if (lead != null) {
      final day = reminderDay(next, lead);
      final local = DateTime(day.year, day.month, day.day, 9);
      reminderText = local.isAfter(now)
          ? '当地时间 ${solarLabel(day)} 09:00 提醒'
          : '本次提醒时间已过，将跳过本次提醒。';
    }
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('下次公历', style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          Text(
            '${solarLabel(next.date)} · ${next.countdown(now)}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          for (final reason in next.adjustments)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(reason.message),
            ),
          if (reminderText != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(reminderText),
            ),
          if (lead != null &&
              widget.book.notifications == NotificationState.disabled)
            const Text('系统通知未开启。'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lunar = _calendar == CalendarKind.lunar;
    final month = _numbers(
      '月份',
      _month,
      12,
      (n) => lunar ? lunarMonths[n - 1] : '$n月',
      (n) => _changeDate(month: n),
    );
    final day = _numbers(
      '日期',
      _day,
      maxOriginalDay(_calendar, _month),
      (n) => lunar ? lunarDays[n - 1] : '$n日',
      (n) => setState(() => _day = n),
    );
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.event == null ? '新增日子' : '编辑日子'),
          actions: [
            if (widget.event != null)
              IconButton(
                onPressed: _busy ? null : _delete,
                tooltip: '删除记录',
                icon: const Icon(Icons.delete_outline_rounded),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: Column(
                children: [
                  Expanded(
                    child: AbsorbPointer(
                      absorbing: _busy,
                      child: Form(
                        key: _form,
                        child: ListView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                          children: [
                            TextFormField(
                              controller: _name,
                              decoration: const InputDecoration(
                                labelText: '名称',
                              ),
                              textInputAction: TextInputAction.done,
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? '请填写名称'
                                  : null,
                            ),
                            const SizedBox(height: 18),
                            _choices(
                              '类型',
                              EventKind.values,
                              _kind,
                              (e) => e.label,
                              (e) => setState(() => _kind = e),
                            ),
                            const SizedBox(height: 14),
                            _choices(
                              '历法',
                              CalendarKind.values,
                              _calendar,
                              (c) => c.label,
                              (c) => _changeDate(calendar: c),
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _year,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(4),
                              ],
                              decoration: InputDecoration(
                                labelText: '${_calendar.label}年份（可不填）',
                              ),
                              onChanged: (_) => setState(() {}),
                              validator: (_) => _original == null
                                  ? '请输入 1 至 9999 之间的年份'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            LayoutBuilder(
                              builder: (context, size) {
                                if (size.maxWidth <
                                    MediaQuery.textScalerOf(context)
                                        .scale(210)) {
                                  return Column(
                                    children: [
                                      month,
                                      const SizedBox(height: 14),
                                      day,
                                    ],
                                  );
                                }
                                return Row(
                                  children: [
                                    Expanded(child: month),
                                    const SizedBox(width: 12),
                                    Expanded(child: day),
                                  ],
                                );
                              },
                            ),
                            if (lunar)
                              SwitchListTile.adaptive(
                                title: const Text('闰月'),
                                contentPadding: EdgeInsets.zero,
                                value: _leap,
                                onChanged: (v) => setState(() => _leap = v),
                              ),
                            const SizedBox(height: 18),
                            _choices(
                              '提醒',
                              Reminder.values,
                              _reminder,
                              (r) => r.label,
                              (r) => setState(() => _reminder = r),
                            ),
                            const SizedBox(height: 14),
                            ListenableBuilder(
                              listenable: widget.book,
                              builder: (_, _) => _preview(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(_error!),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy ? null : _save,
                        child: Text(_busy ? '处理中…' : '保存'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
