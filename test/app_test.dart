import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suisui_youyue/audio/tones.dart';
import 'package:suisui_youyue/domain/annual_date.dart';
import 'package:suisui_youyue/domain/event.dart';
import 'package:suisui_youyue/main.dart';

import 'support/test_book.dart';

Future<void> tapText(WidgetTester tester, String label) async {
  final matches = find.text(label);
  if (matches.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      matches,
      100,
      scrollable: find.byType(Scrollable).first,
    );
  }
  final target = matches.last;
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> openEditor(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('addEvent')));
  await tester.pumpAndSettle();
}

Future<void> moveWheel(WidgetTester tester, String wheel, int index) async {
  final picker = tester.widget<ios.CupertinoPicker>(
    find.byKey(ValueKey(wheel)),
  );
  picker.scrollController!.jumpToItem(index);
  await tester.pumpAndSettle();
}

Event annual(
  String name,
  CalendarKind kind,
  int month,
  int day, {
  Reminder reminder = Reminder.sameDay,
}) => Event(
  name: name,
  kind: EventKind.birthday,
  date: AnnualDate(calendar: kind, month: month, day: day),
  reminder: reminder,
);

void main() {
  testWidgets(
    '两端自定义提醒时分，取消不生效，保存重开保留',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final gateway = TestNotifications();
      final book = testBook(gateway, () => DateTime(2026, 12, 7, 8));
      await tester.pumpWidget(SuisuiApp(book: book));
      await tester.pumpAndSettle();
      await openEditor(tester);
      await tester.enterText(find.byType(TextFormField), '妈妈生日');
      await tapText(tester, '日期');
      await tapText(tester, '确定日期');

      Future<void> chooseClock() async {
        await tapText(tester, '提醒时间');
        if (defaultTargetPlatform == TargetPlatform.iOS) {
          tester
              .widget<ios.CupertinoDatePicker>(
                find.byType(ios.CupertinoDatePicker),
              )
              .onDateTimeChanged(DateTime(2000, 1, 1, 18, 47));
        } else {
          final inputs = find.descendant(
            of: find.byType(TimePickerDialog),
            matching: find.byType(TextField),
          );
          expect(inputs, findsNWidgets(2));
          await tester.enterText(inputs.at(0), '18');
          await tester.enterText(inputs.at(1), '47');
        }
        await tester.pumpAndSettle();
      }

      await chooseClock();
      await tapText(tester, '取消');
      expect(find.text('09:00'), findsOneWidget);
      await chooseClock();
      await tapText(tester, '确定');
      expect(find.text('18:47'), findsOneWidget);
      expect(find.text('下次提醒　2026年12月7日 18:47'), findsOneWidget);
      await tapText(tester, '保存');
      final saved = book.upcoming.single.event;
      expect((saved.reminderHour, saved.reminderMinute), (18, 47));
      expect(gateway.details.values.first.fireAt.hour, 18);
      expect(gateway.details.values.first.fireAt.minute, 47);
      await tapText(tester, '妈妈生日');
      expect(find.text('当天 18:47'), findsOneWidget);
      await tapText(tester, '编辑');
      expect(find.text('18:47'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets('安卓新增、拒绝权限、编辑、恢复权限和删除', (tester) async {
    final api = TestNotifications()..granted = false;
    final book = testBook(api, () => DateTime(2025, 5, 2, 8));
    await tester.pumpWidget(SuisuiApp(book: book));
    await tester.pumpAndSettle();
    await openEditor(tester);
    await tapText(tester, '保存');
    expect(find.text('请填写名称'), findsOneWidget);
    expect(find.text('请选择日期后保存。'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '妈妈');
    await tapText(tester, '日期');
    await tapText(tester, '更多日期选项');
    await tester.enterText(find.byType(TextField), '1989');
    await tapText(tester, '确定日期');
    await tapText(tester, '保存');
    expect(find.text('今天'), findsOneWidget);
    expect(find.textContaining('通知未开启'), findsOneWidget);
    expect(api.requests, isEmpty);
    await tapText(tester, '妈妈');
    expect(find.text('公历 1989年5月2日'), findsOneWidget);
    expect(find.text('2025年5月2日 · 今天'), findsOneWidget);
    await tapText(tester, '编辑');
    await tester.enterText(find.byType(TextFormField), '父母');
    await tapText(tester, '更多选项');
    await tapText(tester, '类型');
    await tapText(tester, '纪念日');
    await tapText(tester, '提前提醒');
    await tapText(tester, '提前 3 天');
    await tapText(tester, '保存');
    expect(find.text('父母'), findsOneWidget);
    expect(find.text('提前 3 天 09:00'), findsOneWidget);
    expect(find.text('本次提醒时间已过。'), findsOneWidget);
    expect(find.text('下次提醒　2026年4月29日 09:00'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    api.granted = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.textContaining('通知未开启'), findsNothing);
    expect(api.details.values.first.occurrence.calendarYear, 2026);
    await tapText(tester, '父母');
    await tapText(tester, '编辑');
    await tapText(tester, '删除记录');
    await tapText(tester, '保留');
    expect(book.upcoming, hasLength(1));
    await tapText(tester, '删除记录');
    await tapText(tester, '删除');
    expect(find.text('还没有记录的日子'), findsOneWidget);
    expect(api.requests, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('窄屏大字体可以录入闰月三十并看到两条替代原因', (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final book = testBook(TestNotifications(), () => DateTime(2024, 2, 10, 8));
    await tester.pumpWidget(SuisuiApp(book: book));
    await tester.pumpAndSettle();
    await openEditor(tester);
    const name = '全家人一起为外婆庆祝特别的生日';
    await tester.enterText(find.byType(TextFormField), name);
    await tapText(tester, '日期');
    await tapText(tester, '农历');
    await moveWheel(tester, '月份', 0);
    await moveWheel(tester, '日期', 29);
    await tapText(tester, '更多日期选项');
    await tapText(tester, '原始日期是闰月');
    for (final reason in [
      DateAdjustment.missingLeapMonth,
      DateAdjustment.shortLunarMonth,
    ]) {
      expect(find.text(reason.message), findsOneWidget);
    }
    await tapText(tester, '确定日期');
    await tapText(tester, '保存');
    expect(find.text(name), findsOneWidget);
    expect(find.textContaining('农历 闰正月三十'), findsOneWidget);
    expect(book.upcoming.single.event.date.leapMonth, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('首页混合历法按下次发生日期排序', (tester) async {
    final book = testBook(TestNotifications(), () => DateTime(2024, 2, 9, 20));
    await tester.pumpWidget(SuisuiApp(book: book));
    await tester.pumpAndSettle();
    final saved = Future.wait([
      book.save(
        annual('下月纪念', CalendarKind.solar, 3, 1, reminder: Reminder.off),
      ),
      book.save(annual('春节', CalendarKind.lunar, 1, 1, reminder: Reminder.off)),
      book.save(
        annual('除夕', CalendarKind.lunar, 12, 30, reminder: Reminder.off),
      ),
    ]);
    await tester.pumpAndSettle();
    await saved;
    await tester.pumpAndSettle();
    final positions = [
      '除夕',
      '春节',
      '下月纪念',
    ].map((name) => tester.getTopLeft(find.text(name)).dy).toList();
    expect(positions[0], lessThan(positions[1]));
    expect(positions[1], lessThan(positions[2]));
    expect(find.text('今天'), findsOneWidget);
    expect(find.text('还有 1 天'), findsOneWidget);
    expect(find.text('2月10日 · 农历 正月初一'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('iPhone 切换历法实际换算，取消表单需确认且保留原始日期', (tester) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final book = testBook(TestNotifications(), () => DateTime(2026, 12, 6, 14));
    await tester.pumpWidget(SuisuiApp(book: book));
    await tester.pumpAndSettle();
    expect(find.byType(ios.CupertinoApp), findsOneWidget);
    final save = book.save(annual('外婆', CalendarKind.lunar, 11, 12));
    await tester.pumpAndSettle();
    await save;
    await tester.pumpAndSettle();
    await tapText(tester, '外婆');
    await tapText(tester, '编辑');
    await tapText(tester, '日期');
    await tapText(tester, '公历');
    expect(find.text('公历日期　2026年12月20日'), findsOneWidget);
    expect(find.text('日期已换算，确认后会按所选历法每年重复。'), findsOneWidget);
    await tapText(tester, '确定日期');
    expect(find.text('公历 12月20日'), findsOneWidget);
    await tapText(tester, '取消');
    expect(find.text('放弃这次编辑？'), findsOneWidget);
    await tapText(tester, '放弃');
    expect(find.text('农历 冬月十二'), findsOneWidget);
    expect(book.upcoming.single.event.date.calendar, CalendarKind.lunar);
    await tapText(tester, '编辑');
    await tapText(tester, '删除记录');
    expect(find.byType(ios.CupertinoAlertDialog), findsOneWidget);
    await tapText(tester, '删除');
    expect(find.text('还没有记录的日子'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('窄屏 iPhone 深色大字体显示日期倒数和长名称', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final book = testBook(TestNotifications(), () => DateTime(2024, 2, 10, 8));
    await tester.pumpWidget(SuisuiApp(book: book));
    await tester.pumpAndSettle();
    const name = '全家一起为外婆庆祝每年重要的生日';
    final save = book.save(annual(name, CalendarKind.solar, 12, 1));
    await tester.pumpAndSettle();
    await save;
    await tester.pumpAndSettle();
    expect(find.text('12月1日'), findsOneWidget);
    await tapText(tester, name);
    await tapText(tester, '编辑');
    expect(find.text('公历 12月1日'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
    '两端试听内置铃声，剪辑本地文件并将铃声排进通知',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final audio = TestToneAudio();
      final gateway = TestNotifications();
      final book = testBook(
        gateway,
        () => DateTime(2026, 12, 6, 8),
        audio: audio,
      );
      await tester.pumpWidget(SuisuiApp(book: book));
      await tester.pumpAndSettle();
      await openEditor(tester);
      await tester.enterText(find.byType(TextFormField), '妈妈');
      await tapText(tester, '日期');
      await tapText(tester, '确定日期');
      await tapText(tester, '铃声');
      expect(
        find.text('手机系统铃声'),
        defaultTargetPlatform == TargetPlatform.android
            ? findsOneWidget
            : findsNothing,
      );
      expect(builtInTones, hasLength(12));
      await tester.tap(find.byTooltip('试听 草莓叮咚'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('试听 小糖豆'));
      await tester.pumpAndSettle();
      expect(audio.previewed, ['berry_bell', 'preset_sugar_drop']);
      await tapText(tester, '从文件导入');
      expect(find.text('剪辑铃声'), findsOneWidget);
      expect(find.text('已选 0:29.0 · 最长 29 秒'), findsOneWidget);
      final slider = tester.widget<Slider>(
        find.byKey(const ValueKey('clipStart')),
      );
      slider.onChanged!(40000);
      await tester.pumpAndSettle();
      await tapText(tester, '试听片段');
      expect(audio.previewRange?.startMs, 40000);
      expect(audio.previewRange?.endMs, 40200);
      await tester.enterText(find.byType(TextField), '音乐片段');
      await tapText(tester, '保存并选用');
      expect(find.text('音乐片段'), findsOneWidget);
      await tapText(tester, '保存');
      final id = book.upcoming.single.event.toneId;
      expect(id, startsWith('custom_'));
      expect(audio.saved.single.$3, id);
      expect(audio.discarded, ['music.mp3']);
      expect(
        gateway.details.values.every((item) => item.event.toneId == id),
        isTrue,
      );
      await tapText(tester, '妈妈');
      expect(find.text('音乐片段'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.iOS,
      TargetPlatform.android,
    }),
  );

  testWidgets('安卓系统铃声取消后可重选，同一段声音只保存一次', (tester) async {
    final audio = TestToneAudio();
    final gateway = TestNotifications();
    final book = testBook(
      gateway,
      () => DateTime(2026, 12, 6, 8),
      audio: audio,
    );
    await tester.pumpWidget(SuisuiApp(book: book));
    await tester.pumpAndSettle();
    await openEditor(tester);
    await tester.enterText(find.byType(TextFormField), '妈妈');
    await tapText(tester, '日期');
    await tapText(tester, '确定日期');
    await tapText(tester, '铃声');
    await tapText(tester, '手机系统铃声');
    expect(find.text('选择铃声'), findsOneWidget);
    expect(book.savedTones, isEmpty);

    audio.systemTone = const AudioSource(
      'notification.ogg',
      '手机叮铃',
      1400,
      systemKey: '008136ca50447a849798a7072efbad83',
    );
    await tapText(tester, '手机系统铃声');
    expect(find.text('手机叮铃'), findsOneWidget);
    expect(find.text('剪辑铃声'), findsNothing);
    await tapText(tester, '铃声');
    await tapText(tester, '手机系统铃声');
    expect(audio.saved, hasLength(1));
    expect(audio.saved.single.$2.lengthMs, 1400);
    expect(audio.discarded, ['notification.ogg', 'notification.ogg']);

    await tapText(tester, '保存');
    final toneId = book.savedTones.single.id;
    expect(
      gateway.details.values.map((reminder) => reminder.event.toneId).toSet(),
      {toneId},
    );
    await tapText(tester, '妈妈');
    expect(find.text('手机叮铃'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('录音结束后可以剪辑并将录音保存到铃声库', (tester) async {
    final audio = TestToneAudio();
    final book = testBook(
      TestNotifications(),
      () => DateTime(2026, 12, 6, 8),
      audio: audio,
    );
    await tester.pumpWidget(SuisuiApp(book: book));
    await tester.pumpAndSettle();
    await openEditor(tester);
    await tapText(tester, '铃声');
    await tapText(tester, '录一段声音');
    await tester.tap(find.text('开始录音'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(audio.recorded, isTrue);
    await tester.tap(find.text('结束录音'));
    await tester.pumpAndSettle();
    expect(find.text('剪辑铃声'), findsOneWidget);
    expect(find.text('已选 0:04.5 · 最长 29 秒'), findsOneWidget);
    await tapText(tester, '保存并选用');
    expect(find.text('我的录音'), findsOneWidget);
    expect(audio.saved.single.$1.token, 'recording.m4a');
    expect(audio.discarded, ['recording.m4a']);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

class TestToneAudio extends ToneAudio {
  final previewed = <String>[];
  final saved = <(AudioSource, ClipRange, String)>[];
  final discarded = <String>[];
  ClipRange? previewRange;
  AudioSource? systemTone;
  bool recorded = false;

  @override
  Future<AudioSource?> pick() async =>
      const AudioSource('music.mp3', '原唱', 60000);

  @override
  Future<AudioSource?> pickSystemTone() async => systemTone;

  @override
  Future<void> startRecording() async {
    recorded = true;
  }

  @override
  Future<AudioSource> stopRecording() async =>
      const AudioSource('recording.m4a', '我的录音', 4500);

  @override
  Future<void> cancelRecording() async {
    recorded = false;
  }

  @override
  Future<void> discard(AudioSource source) async {
    discarded.add(source.token);
  }

  @override
  Future<void> playTone(Tone tone) async {
    previewed.add(tone.id);
  }

  @override
  Future<void> playClip(AudioSource source, ClipRange range) async {
    previewRange = range;
  }

  @override
  Future<void> stopPlayback() async {}

  @override
  Future<void> save(AudioSource source, ClipRange range, String id) async {
    saved.add((source, range, id));
  }
}
