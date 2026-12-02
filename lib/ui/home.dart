import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../daybook.dart';
import '../domain/annual_date.dart';
import '../domain/event.dart';
import 'editor.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.book});
  final Daybook book;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  void _refresh() {
    unawaited(widget.book.refresh());
    final now = widget.book.clock();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _midnight?.cancel();
    _midnight = Timer(tomorrow.difference(now), _refresh);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    } else {
      _midnight?.cancel();
    }
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _edit([Event? event]) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EventEditor(book: widget.book, event: event),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    return ListenableBuilder(
      listenable: book,
      builder: (context, _) {
        final entries = book.upcoming;
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              '岁岁有约',
              style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 2),
            ),
            actions: [
              if (entries.isNotEmpty)
                IconButton(
                  tooltip: '新增日子',
                  onPressed: _edit,
                  icon: const Icon(Icons.add_rounded),
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: !book.loaded && !book.readFailed
                    ? const Center(child: CircularProgressIndicator())
                    : CustomScrollView(
                        slivers: [
                          if (book.readFailed)
                            SliverToBoxAdapter(
                              child: _Notice(
                                text: '读取本机记录失败。',
                                onRetry: _refresh,
                              ),
                            ),
                          if (book.notifications ==
                              NotificationState.unavailable)
                            SliverToBoxAdapter(
                              child: _Notice(
                                text: '未能更新系统提醒，请重试。',
                                onRetry: _refresh,
                              ),
                            ),
                          if (book.hasReminders &&
                              book.notifications == NotificationState.disabled)
                            const SliverToBoxAdapter(
                              child: _Notice(
                                text: '通知未开启。请在系统设置中允许「岁岁有约」发送通知。',
                              ),
                            ),
                          if (book.loaded && entries.isEmpty)
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.event_note_rounded,
                                        size: 58,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .primary,
                                      ),
                                      const SizedBox(height: 18),
                                      Text(
                                        '还没有记录的日子',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                                      const SizedBox(height: 24),
                                      FilledButton.icon(
                                        onPressed: _edit,
                                        icon: const Icon(Icons.add),
                                        label: const Text('新增日子'),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                            sliver: SliverList.builder(
                              itemCount: entries.length,
                              itemBuilder: (context, index) => _EventCard(
                                entry: entries[index],
                                today: book.clock(),
                                onTap: () => _edit(entries[index].event),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.onRetry});
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    decoration: BoxDecoration(
      color: const Color(0xfff9ebd3),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: const TextStyle(color: Color(0xff614521))),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: const Text('重试')),
      ],
    ),
  );
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.entry,
    required this.today,
    required this.onTap,
  });
  final Upcoming entry;
  final DateTime today;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final event = entry.event;
    final occurrence = entry.occurrence;
    final radius = BorderRadius.circular(18);
    final accent = occurrence.daysFrom(today) == 0
        ? const Color(0xff9a482d)
        : theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: Color(0xffdce2d9)),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      occurrence.countdown(today),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      event.kind.label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  event.name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Text('原始日期　${event.date.label}'),
                const SizedBox(height: 3),
                Text('下次公历　${solarLabel(occurrence.date)}'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
