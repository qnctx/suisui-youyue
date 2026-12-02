import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:material_ui/material_ui.dart';

import '../daybook.dart';
import '../domain/annual_date.dart';
import 'detail.dart';
import 'editor.dart';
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
    Navigator.of(context)
        .push(phoneRoute((_) => EventEditor(book: widget.book), editor: true));
  }

  void _open(Upcoming entry) {
    Navigator.of(
      context,
    ).push(phoneRoute((_) => EventDetailPage(book: widget.book, entry: entry)));
  }

  @override
  Widget build(BuildContext context) {
    final book = widget.book;
    return ListenableBuilder(
      listenable: book,
      builder: (context, _) {
        final entries = book.upcoming;
        final iosStyle = usesCupertino;
        final today = book.clock();
        final slivers = <Widget>[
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
              child: _Notice(text: '未能更新系统提醒，请重试。', onRetry: _refresh),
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
          if (book.loaded && entries.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      iosStyle
                          ? ios.CupertinoIcons.calendar
                          : Icons.event_note_rounded,
                      size: 52,
                      color: iosStyle
                          ? ios.CupertinoTheme.of(context).primaryColor
                          : Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 14),
                    const Text('还没有记录的日子'),
                  ],
                ),
              ),
            ),
          if (entries.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 8, 16, iosStyle ? 24 : 96),
              sliver: SliverList.builder(
                itemCount: entries.length,
                itemBuilder: (_, i) {
                  final entry = entries[i];
                  if (iosStyle) {
                    final countdown = entry.occurrence.countdown(today);
                    final date =
                        '${entry.event.kind.label} · ${entry.event.date.label}';
                    final inlineCountdown =
                        MediaQuery.sizeOf(context).width >=
                        MediaQuery.textScalerOf(context).scale(350);
                    return ClipRRect(
                      borderRadius: BorderRadius.vertical(
                        top: i == 0 ? const Radius.circular(14) : Radius.zero,
                        bottom: i == entries.length - 1
                            ? const Radius.circular(14)
                            : Radius.zero,
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: ios
                              .CupertinoColors
                              .secondarySystemGroupedBackground
                              .resolveFrom(context),
                        ),
                        child: Column(
                          children: [
                            ios.CupertinoListTile(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              title: Text(entry.event.name, maxLines: 2),
                              subtitle: Text(
                                inlineCountdown ? date : '$countdown\n$date',
                                maxLines: inlineCountdown ? 2 : 4,
                              ),
                              additionalInfo: inlineCountdown
                                  ? Text(countdown)
                                  : null,
                              trailing: const ios.CupertinoListTileChevron(),
                              onTap: () => _open(entry),
                            ),
                            if (i < entries.length - 1)
                              Container(
                                height:
                                    1 / MediaQuery.devicePixelRatioOf(context),
                                margin: const EdgeInsets.only(left: 16),
                                color: ios.CupertinoColors.separator
                                    .resolveFrom(context),
                              ),
                          ],
                        ),
                      ),
                    );
                  }
                  return _EventCard(
                    entry: entry,
                    today: today,
                    onTap: () => _open(entry),
                  );
                },
              ),
            ),
        ];
        final scroll = CustomScrollView(slivers: slivers);
        if (iosStyle) {
          return ios.CupertinoPageScaffold(
            child: SafeArea(top: false, child: scroll),
          );
        }
        return Scaffold(
          appBar: AppBar(title: const Text('岁岁有约')),
          floatingActionButton: book.loaded
              ? FloatingActionButton.extended(
                  key: const ValueKey('addEvent'),
                  onPressed: _add,
                  icon: const Icon(Icons.add),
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
          if (usesCupertino)
            ios.CupertinoButton(onPressed: onRetry, child: const Text('重试'))
          else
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
        ? theme.colorScheme.tertiary
        : theme.colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: theme.colorScheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: theme.colorScheme.outlineVariant),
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
