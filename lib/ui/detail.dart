import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

import '../daybook.dart';
import '../domain/event.dart';
import 'editor.dart';
import 'event_badge.dart';
import 'occurrence_preview.dart';
import 'phone.dart';

class EventDetailPage extends StatelessWidget {
  const EventDetailPage({super.key, required this.book, required this.entry});
  final Daybook book;
  final Upcoming entry;

  Future<void> _edit(BuildContext context, Event event) async {
    final navigator = Navigator.of(context);
    await navigator.push(
      phoneRoute<void>(
        (_) => EventEditor(book: book, event: event),
        editor: true,
      ),
    );
    if (context.mounted &&
        !book.upcoming.any((item) => item.event.id == event.id)) {
      navigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: book,
    builder: (context, _) {
      final current =
          book.upcoming
              .where((item) => item.event.id == entry.event.id)
              .firstOrNull ??
          entry;
      final event = current.event;
      final iosStyle = usesCupertino;
      final titleStyle = iosStyle
          ? ios.CupertinoTheme.of(context).textTheme.navLargeTitleTextStyle
          : Theme.of(context).textTheme.headlineMedium;
      final colors = Theme.of(context).colorScheme;
      final body = SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EventBadge(kind: event.kind),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(event.name, style: titleStyle),
                          const SizedBox(height: 4),
                          Text('${event.kind.label} · 每年'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                OccurrencePreview(
                  book: book,
                  date: event.date,
                  occurrence: current.occurrence,
                  reminder: event.reminder,
                  reminderHour: event.reminderHour,
                  reminderMinute: event.reminderMinute,
                ),
                const SizedBox(height: 16),
                Card(
                  elevation: 0,
                  color: colors.surfaceContainerLowest,
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.calendar_today_outlined),
                        title: const Text('原始日期'),
                        subtitle: Text(event.date.label),
                      ),
                      ListTile(
                        leading: const Icon(Icons.notifications_outlined),
                        title: const Text('提醒规则'),
                        subtitle: Text(
                          event.reminder == Reminder.off
                              ? '已关闭'
                              : '${event.reminder.label} ${event.reminderTimeLabel}',
                        ),
                      ),
                      if (event.reminder != Reminder.off)
                        ListTile(
                          leading: const Icon(Icons.music_note_rounded),
                          title: const Text('铃声'),
                          subtitle: Text(book.toneFor(event.toneId).name),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      if (iosStyle) {
        return ios.CupertinoPageScaffold(
          navigationBar: ios.CupertinoNavigationBar(
            middle: const Text('日子详情'),
            trailing: ios.CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: () => _edit(context, event),
              child: const Text('编辑'),
            ),
          ),
          child: Material(type: MaterialType.transparency, child: body),
        );
      }
      return Scaffold(
        appBar: AppBar(
          title: const Text('日子详情'),
          actions: [
            TextButton.icon(
              onPressed: () => _edit(context, event),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('编辑'),
            ),
          ],
        ),
        body: body,
      );
    },
  );
}
