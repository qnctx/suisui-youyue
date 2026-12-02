import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

import '../daybook.dart';
import '../domain/annual_date.dart';
import '../domain/event.dart';
import '../notifications/reminders.dart';
import 'phone.dart';

class OccurrencePreview extends StatelessWidget {
  const OccurrencePreview({
    super.key,
    required this.book,
    required this.occurrence,
    required this.reminder,
  });

  final Daybook book;
  final Occurrence occurrence;
  final Reminder reminder;

  @override
  Widget build(BuildContext context) {
    final now = book.clock();
    final lead = reminder.days;
    String? reminderText;
    if (lead != null) {
      final day = reminderDay(occurrence, lead);
      final local = DateTime(day.year, day.month, day.day, 9);
      reminderText = local.isAfter(now)
          ? '当地时间 ${solarLabel(day)} 09:00 提醒'
          : '本次提醒时间已过，将跳过本次提醒。';
    }
    final iosStyle = usesCupertino;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: iosStyle
            ? ios.CupertinoColors.secondarySystemGroupedBackground.resolveFrom(
                context,
              )
            : Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('下次公历'),
          const SizedBox(height: 4),
          Text(
            '${solarLabel(occurrence.date)} · ${occurrence.countdown(now)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          for (final reason in occurrence.adjustments)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(reason.message),
            ),
          if (reminderText != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(reminderText),
            ),
          if (lead != null && book.notifications == NotificationState.disabled)
            const Text('系统通知未开启。'),
        ],
      ),
    );
  }
}
