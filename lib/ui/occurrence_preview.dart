import 'package:material_ui/material_ui.dart';

import '../daybook.dart';
import '../domain/annual_date.dart';
import '../domain/event.dart';
import '../notifications/reminders.dart';

class OccurrencePreview extends StatelessWidget {
  const OccurrencePreview({
    super.key,
    required this.book,
    required this.date,
    required this.occurrence,
    required this.reminder,
    this.reminderHour = 9,
    this.reminderMinute = 0,
  });

  final Daybook book;
  final AnnualDate date;
  final Occurrence occurrence;
  final Reminder reminder;
  final int reminderHour;
  final int reminderMinute;

  @override
  Widget build(BuildContext context) {
    final now = book.clock();
    final lead = reminder.days;
    final upcomingReminder = lead == null
        ? null
        : nextReminderTime(
            book.calendar.from(date, now),
            lead,
            now,
            hour: reminderHour,
            minute: reminderMinute,
          );
    final missed =
        lead != null &&
        !localReminderTime(
          occurrence,
          lead,
          hour: reminderHour,
          minute: reminderMinute,
        ).isAfter(now);
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('公历日期'),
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
          if (missed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '本次提醒时间已过。',
                style: TextStyle(color: colors.onPrimaryContainer),
              ),
            ),
          if (upcomingReminder != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                '下次提醒　${solarLabel(upcomingReminder)} ${clockLabel(reminderHour, reminderMinute)}',
              ),
            )
          else if (lead != null)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('未来五年内暂无待安排的提醒。'),
            ),
          if (lead != null && book.notifications == NotificationState.disabled)
            const Text('系统通知未开启。'),
        ],
      ),
    );
  }
}
