import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

import '../daybook.dart';
import '../domain/annual_date.dart';
import 'detail.dart';
import 'editor.dart';
import 'event_badge.dart';
import 'phone.dart';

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

  void _add() {
    Navigator.of(context).push(
      phoneRoute<void>((_) => EventEditor(book: widget.book), editor: true),
    );
  }

  void _open(Upcoming entry) {
    Navigator.of(context).push(
      phoneRoute<void>((_) => EventDetailPage(book: widget.book, entry: entry)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    final iosStyle = usesCupertino;
    return ListenableBuilder(
      listenable: book,
      builder: (context, _) {
        final today = book.clock();
        final scroll = CustomScrollView(
          slivers: [
            if (iosStyle)
              ios.CupertinoSliverNavigationBar(
                largeTitle: const Text('岁岁有约'),
                trailing: ios.CupertinoButton(
                  key: const ValueKey('addEvent'),
                  padding: EdgeInsets.zero,
                  onPressed: book.loaded ? _add : null,
                  child: const Icon(
                    ios.CupertinoIcons.add,
                    semanticLabel: '新增日子',
                  ),
                ),
              ),
            if (book.readFailed)
              SliverToBoxAdapter(
                child: _Notice(text: '读取本机记录失败。', onRetry: _refresh),
              ),
            if (book.notifications == NotificationState.unavailable)
              SliverToBoxAdapter(
                child: _Notice(text: '未能更新系统提醒。', onRetry: _refresh),
              ),
            if (book.hasReminders &&
                book.notifications == NotificationState.disabled)
              const SliverToBoxAdapter(
                child: _Notice(text: '通知未开启。请在系统设置中允许「岁岁有约」发送通知。'),
              ),
            if (!book.loaded && !book.readFailed)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: iosStyle
                      ? const ios.CupertinoActivityIndicator()
                      : const CircularProgressIndicator(),
                ),
              ),
            if (book.loaded && book.upcoming.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: _EmptyDays(),
              ),
            if (book.upcoming.isNotEmpty)
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, iosStyle ? 26 : 92),
                sliver: SliverList.builder(
                  itemCount: book.upcoming.length,
                  itemBuilder: (_, index) {
                    final entry = book.upcoming[index];
                    return _EventCard(
                      entry: entry,
                      today: today,
                      onTap: () => _open(entry),
                    );
                  },
                ),
              ),
          ],
        );
        if (iosStyle) {
          return ios.CupertinoPageScaffold(
            child: SafeArea(
              top: false,
              child: Material(type: MaterialType.transparency, child: scroll),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(title: const Text('岁岁有约')),
          floatingActionButton: book.loaded
              ? FloatingActionButton.extended(
                  key: const ValueKey('addEvent'),
                  onPressed: _add,
                  elevation: 1,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('新增日子'),
                )
              : null,
          body: SafeArea(
            top: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: scroll,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EmptyDays extends StatelessWidget {
  const _EmptyDays();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 70),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/calendar-sticker.png',
            width: 152,
            height: 152,
            excludeFromSemantics: true,
          ),
          const SizedBox(height: 10),
          Text('还没有记录的日子', style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    ),
  );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: TextStyle(color: colors.onTertiaryContainer)),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('重试')),
        ],
      ),
    );
  }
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
    final colors = theme.colorScheme;
    final event = entry.event;
    final date = entry.occurrence.date;
    final day = date.year == today.year
        ? '${date.month}月${date.day}日'
        : solarLabel(date);
    final label = event.date.calendar == CalendarKind.solar
        ? day
        : '$day · ${event.date.label}';
    final isToday = entry.occurrence.daysFrom(today) == 0;
    final countdown = Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: isToday ? colors.primaryContainer : colors.secondaryContainer,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        entry.occurrence.countdown(today),
        style: theme.textTheme.labelLarge?.copyWith(
          color: isToday
              ? colors.onPrimaryContainer
              : colors.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
    final radius = BorderRadius.circular(23);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.outlineVariant),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EventBadge(kind: event.kind),
                const SizedBox(width: 12),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, limits) {
                      final inline =
                          limits.maxWidth >=
                          MediaQuery.textScalerOf(context).scale(240);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  event.name,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (inline) ...[
                                const SizedBox(width: 8),
                                countdown,
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            label,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          if (!inline) ...[
                            const SizedBox(height: 7),
                            countdown,
                          ],
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
