import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../daybook.dart';
import '../domain/annual_date.dart';
import '../domain/event.dart';
import 'ios_choice_row.dart';
import 'occurrence_preview.dart';
import 'phone.dart';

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

  String? _validateName(String? value) =>
      value == null || value.trim().isEmpty ? '请填写名称' : null;

  String? _validateYear(String? _) =>
      _original == null ? '请输入 1 至 9999 之间的年份' : null;

  static final _yearFormatters = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(4),
  ];

  String _monthLabel(int n) =>
      _calendar == CalendarKind.lunar ? lunarMonths[n - 1] : '$n月';
  String _dayLabel(int n) =>
      _calendar == CalendarKind.lunar ? lunarDays[n - 1] : '$n日';

  void _save() {
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      Scrollable.ensureVisible(invalid.first.context);
      return;
    }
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
    final title = const Text('删除这条记录？');
    final message = Text('「${event.name}」的待发提醒也会取消。');
    final confirmed = usesCupertino
        ? await ios.showCupertinoDialog<bool>(
            context: context,
            builder: (context) => ios.CupertinoAlertDialog(
              title: title,
              content: message,
              actions: [
                ios.CupertinoDialogAction(
                  isDefaultAction: true,
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('保留'),
                ),
                ios.CupertinoDialogAction(
                  isDestructiveAction: true,
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('删除'),
                ),
              ],
            ),
          )
        : await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: title,
              content: message,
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
    return ListenableBuilder(
      listenable: widget.book,
      builder: (_, _) => OccurrencePreview(
        book: widget.book,
        occurrence: widget.book.calendar
            .from(original, widget.book.clock())
            .first,
        reminder: _reminder,
      ),
    );
  }

  Widget _iosEditor(BuildContext context) {
    final lunar = _calendar == CalendarKind.lunar;
    return ios.CupertinoPageScaffold(
      navigationBar: ios.CupertinoNavigationBar(
        leading: ios.CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        middle: Text(widget.event == null ? '新增日子' : '编辑日子'),
        trailing: ios.CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: _busy ? null : _save,
          child: const Text(
            '保存',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
      child: SafeArea(
        child: AbsorbPointer(
          absorbing: _busy,
          child: Form(
            key: _form,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ios.CupertinoFormSection.insetGrouped(
                    header: const Text('日子'),
                    children: [
                      ios.CupertinoTextFormFieldRow(
                        controller: _name,
                        prefix: const Text('名称'),
                        placeholder: '填写名称',
                        textInputAction: TextInputAction.done,
                        validator: _validateName,
                      ),
                      IosChoiceRow<EventKind>(
                        title: '类型',
                        values: EventKind.values,
                        value: _kind,
                        label: (kind) => kind.label,
                        onChanged: (kind) => setState(() => _kind = kind),
                      ),
                    ],
                  ),
                  ios.CupertinoFormSection.insetGrouped(
                    header: const Text('原始日期'),
                    children: [
                      ios.CupertinoFormRow(
                        prefix: const Text('历法'),
                        child:
                            ios.CupertinoSlidingSegmentedControl<CalendarKind>(
                              groupValue: _calendar,
                              children: {
                                for (final kind in CalendarKind.values)
                                  kind: Text(kind.label),
                              },
                              onValueChanged: (kind) {
                                if (kind != null) _changeDate(calendar: kind);
                              },
                            ),
                      ),
                      ios.CupertinoTextFormFieldRow(
                        controller: _year,
                        prefix: Text('${_calendar.label}年份'),
                        placeholder: '可不填',
                        keyboardType: TextInputType.number,
                        inputFormatters: _yearFormatters,
                        validator: _validateYear,
                        onChanged: (_) => setState(() {}),
                      ),
                      IosChoiceRow<int>(
                        key: const ValueKey('月份'),
                        title: '月份',
                        values: List.generate(12, (i) => i + 1),
                        value: _month,
                        label: _monthLabel,
                        onChanged: (n) => _changeDate(month: n),
                      ),
                      IosChoiceRow<int>(
                        key: const ValueKey('日期'),
                        title: '日期',
                        values: List.generate(
                          maxOriginalDay(_calendar, _month),
                          (i) => i + 1,
                        ),
                        value: _day,
                        label: _dayLabel,
                        onChanged: (n) => setState(() => _day = n),
                      ),
                      if (lunar)
                        ios.CupertinoFormRow(
                          prefix: const Text('闰月'),
                          child: Semantics(
                            label: '闰月',
                            child: ios.CupertinoSwitch(
                              value: _leap,
                              onChanged: (v) => setState(() => _leap = v),
                            ),
                          ),
                        ),
                    ],
                  ),
                  ios.CupertinoFormSection.insetGrouped(
                    children: [
                      IosChoiceRow<Reminder>(
                        title: '提醒',
                        values: Reminder.values,
                        value: _reminder,
                        label: (r) => r.label,
                        onChanged: (r) => setState(() => _reminder = r),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                    child: _preview(),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(_error!),
                    ),
                  if (widget.event != null)
                    ios.CupertinoButton(
                      onPressed: _busy ? null : _delete,
                      child: Text(
                        '删除记录',
                        style: TextStyle(
                          color: ios.CupertinoColors.systemRed.resolveFrom(
                            context,
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (usesCupertino) {
      return PopScope(canPop: !_busy, child: _iosEditor(context));
    }
    final lunar = _calendar == CalendarKind.lunar;
    final month = _numbers(
      '月份',
      _month,
      12,
      _monthLabel,
      (n) => _changeDate(month: n),
    );
    final day = _numbers(
      '日期',
      _day,
      maxOriginalDay(_calendar, _month),
      _dayLabel,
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
                        child: SingleChildScrollView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextFormField(
                                controller: _name,
                                decoration: const InputDecoration(
                                  labelText: '名称',
                                ),
                                textInputAction: TextInputAction.done,
                                validator: _validateName,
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
                                inputFormatters: _yearFormatters,
                                decoration: InputDecoration(
                                  labelText: '${_calendar.label}年份（可不填）',
                                ),
                                onChanged: (_) => setState(() {}),
                                validator: _validateYear,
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
                              _preview(),
                            ],
                          ),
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
