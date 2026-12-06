import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../daybook.dart';
import '../domain/annual_date.dart';
import 'phone.dart';

class DateEditor extends StatefulWidget {
  const DateEditor({super.key, required this.book, required this.initial});

  final Daybook book;
  final AnnualDate initial;

  @override
  State<DateEditor> createState() => _DateEditorState();
}

class _DateEditorState extends State<DateEditor> {
  late AnnualDate _date = widget.initial;
  late final _year = TextEditingController(
    text: widget.initial.year?.toString(),
  );
  AnnualDate? _otherCalendar;
  late bool _advanced = _date.year != null || _date.leapMonth;
  bool _changedCalendar = false;
  String? _yearError;

  int? get _validYear {
    final year = int.tryParse(_year.text);
    return year != null && year >= 1 && year <= 9999 ? year : null;
  }

  bool get _yearIsInvalid => _year.text.isNotEmpty && _validYear == null;

  @override
  void dispose() {
    _year.dispose();
    super.dispose();
  }

  void _setDate({int? month, int? day, bool? leap}) {
    final next = month ?? _date.month;
    setState(() {
      _otherCalendar = null;
      _date = AnnualDate(
        calendar: _date.calendar,
        month: next,
        day: math.min(day ?? _date.day, maxOriginalDay(_date.calendar, next)),
        year: _validYear,
        leapMonth: leap ?? _date.leapMonth,
      );
    });
  }

  void _chooseCalendar(CalendarKind calendar) {
    if (calendar == _date.calendar) return;
    if (_yearIsInvalid) {
      setState(() {
        _advanced = true;
        _yearError = '请输入 1 至 9999 之间的年份';
      });
      return;
    }
    setState(() {
      final previous = _date;
      _date =
          _otherCalendar ??
          widget.book.calendar.inCalendar(
            previous,
            calendar,
            widget.book.clock(),
          );
      _otherCalendar = previous;
      _year.text = _date.year?.toString() ?? '';
      _changedCalendar = true;
    });
  }

  void _confirm() {
    if (_yearIsInvalid) {
      setState(() {
        _advanced = true;
        _yearError = '请输入 1 至 9999 之间的年份';
      });
      return;
    }
    Navigator.pop(context, _date);
  }

  @override
  Widget build(BuildContext context) {
    final lunar = _date.calendar == CalendarKind.lunar;
    final maxDay = maxOriginalDay(_date.calendar, _date.month);
    final colors = Theme.of(context).colorScheme;
    final actual = widget.book.calendar.from(_date, widget.book.clock()).first;
    final calendarChoices = {
      for (final calendar in CalendarKind.values)
        calendar: Text(calendar.label),
    };
    return PhoneFormPage(
      title: '选择日期',
      onClose: () => Navigator.pop(context),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              if (usesCupertino)
                ios.CupertinoSlidingSegmentedControl<CalendarKind>(
                  groupValue: _date.calendar,
                  children: calendarChoices,
                  onValueChanged: (value) {
                    if (value != null) _chooseCalendar(value);
                  },
                )
              else
                SegmentedButton<CalendarKind>(
                  showSelectedIcon: false,
                  segments: [
                    for (final item in calendarChoices.entries)
                      ButtonSegment(value: item.key, label: item.value),
                  ],
                  selected: {_date.calendar},
                  onSelectionChanged: (selection) =>
                      _chooseCalendar(selection.first),
                ),
              const SizedBox(height: 14),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _DateWheel(
                        key: ValueKey('month-${_date.calendar.name}'),
                        title: '月份',
                        value: _date.month,
                        count: 12,
                        label: (n) => lunar ? lunarMonths[n - 1] : '$n 月',
                        select: (n) => _setDate(month: n),
                      ),
                    ),
                    Expanded(
                      child: _DateWheel(
                        key: ValueKey('day-${_date.calendar.name}-$maxDay'),
                        title: '日期',
                        value: _date.day,
                        count: maxDay,
                        label: (n) => lunar ? lunarDays[n - 1] : '$n 日',
                        select: (n) => _setDate(day: n),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () => setState(() => _advanced = !_advanced),
                icon: Icon(_advanced ? Icons.expand_less : Icons.expand_more),
                label: const Text('更多日期选项'),
              ),
              if (_advanced) ...[
                TextField(
                  controller: _year,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  decoration: InputDecoration(
                    labelText: '${_date.calendar.label}原始年份（可不填）',
                    errorText: _yearError,
                  ),
                  onChanged: (_) {
                    _yearError = null;
                    _setDate();
                  },
                ),
                if (lunar)
                  SwitchListTile.adaptive(
                    title: const Text('原始日期是闰月'),
                    contentPadding: EdgeInsets.zero,
                    value: _date.leapMonth,
                    onChanged: (value) => _setDate(leap: value),
                  ),
                const SizedBox(height: 12),
              ],
              if (_changedCalendar)
                const Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text('日期已换算，确认后会按所选历法每年重复。'),
                ),
              Text(
                '公历日期　${solarLabel(actual.date)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              for (final reason in actual.adjustments) Text(reason.message),
              const SizedBox(height: 16),
              FilledButton(onPressed: _confirm, child: const Text('确定日期')),
            ],
          ),
        ),
      ),
    );
  }
}

class _DateWheel extends StatefulWidget {
  const _DateWheel({
    super.key,
    required this.title,
    required this.value,
    required this.count,
    required this.label,
    required this.select,
  });

  final String title;
  final int value;
  final int count;
  final String Function(int) label;
  final ValueChanged<int> select;

  @override
  State<_DateWheel> createState() => _DateWheelState();
}

class _DateWheelState extends State<_DateWheel> {
  late final _scroll = FixedExtentScrollController(
    initialItem: widget.value - 1,
  );

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final extent = math.max(
      38.0,
      MediaQuery.textScalerOf(context).scale(22) + 14,
    );
    return Column(
      children: [
        const SizedBox(height: 10),
        Text(widget.title, style: Theme.of(context).textTheme.labelLarge),
        SizedBox(
          height: extent * 3.5,
          child: Semantics(
            label: widget.title,
            child: ios.CupertinoPicker(
              key: ValueKey(widget.title),
              scrollController: _scroll,
              itemExtent: extent,
              onSelectedItemChanged: (index) => widget.select(index + 1),
              children: [
                for (var n = 1; n <= widget.count; n++)
                  Center(child: Text(widget.label(n))),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
