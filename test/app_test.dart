import 'package:cupertino_ui/cupertino_ui.dart' as ios;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:suisui_youyue/domain/annual_date.dart';
import 'package:suisui_youyue/domain/event.dart';
import 'package:suisui_youyue/main.dart';

import 'support/test_book.dart';

void main() {
  testWidgets('从首页新增、拒绝授权、编辑、恢复授权、删除', (tester) async {
    final api = TestNotifications()..granted = false;
    final book = testBook(api, () => DateTime(2025, 5, 2, 8));
    await tester.pumpWidget(SuisuiApp(book: book));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新增日子'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('请填写名称'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, '妈妈');
    await tester.enterText(find.byType(TextFormField).last, '1989');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('今天'), findsOneWidget);
    expect(find.textContaining('通知未开启'), findsOneWidget);
    expect(find.text('原始日期　公历 1989年5月2日'), findsOneWidget);
    expect(find.text('下次公历　2025年5月2日'), findsOneWidget);
    expect(api.requests, isEmpty);
    await tester.tap(find.text('妈妈'));
    await tester.pumpAndSettle();
    expect(find.text('日子详情'), findsOneWidget);
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '父母');
    await tester.enterText(find.byType(TextFormField).last, '');
    await tester.tap(find.text('纪念日'));
    await tester.ensureVisible(find.text('提前 3 天'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('提前 3 天'));
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('父母'), findsOneWidget);
    expect(find.text('提前 3 天'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('纪念日'), findsOneWidget);
    expect(find.text('父母'), findsOneWidget);
    expect(find.text('原始日期　公历 5月2日'), findsOneWidget);
    api.granted = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.textContaining('通知未开启'), findsNothing);
    expect(api.details.values.first.occurrence.calendarYear, 2026);
    await tester.tap(find.text('父母'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('删除记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保留'));
    await tester.pumpAndSettle();
    expect(book.upcoming, hasLength(1));
    await tester.tap(find.byTooltip('删除记录'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('还没有记录的日子'), findsOneWidget);
    expect(api.requests, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('窄屏大字体下可填写农历闰月、看到两项替代、保存长中文名', (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final book = testBook(TestNotifications(), () => DateTime(2024, 2, 10, 8));
    await tester.pumpWidget(SuisuiApp(book: book));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新增日子'));
    await tester.pumpAndSettle();
    const name = '全家人一起为外婆庆祝特别的生日';
    await tester.enterText(find.byType(TextFormField).first, name);
    await tester.ensureVisible(find.text('农历'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('农历'));
    await tester.pumpAndSettle();
    Future<void> pick(String label, String option) async {
      final field = find.byKey(ValueKey(label));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.tap(field);
      await tester.pumpAndSettle();
      final choice = find.text(option);
      await tester.scrollUntilVisible(
        choice,
        140,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(choice);
      await tester.pumpAndSettle();
    }

    await pick('月份', '正月');
    await pick('日期', '三十');
    await tester.ensureVisible(find.text('闰月'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('闰月'));
    await tester.pumpAndSettle();
    for (final reason in [
      DateAdjustment.missingLeapMonth,
      DateAdjustment.shortLunarMonth,
    ]) {
      await tester.ensureVisible(find.text(reason.message));
      await tester.pumpAndSettle();
      expect(find.text(reason.message).hitTestable(), findsOneWidget);
    }
    expect(find.textContaining('2024年3月9日'), findsWidgets);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
    expect(find.text('原始日期　农历 闰正月三十'), findsOneWidget);
    expect(book.upcoming.single.event.date.leapMonth, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('首页混合历法按下一次公历排序', (tester) async {
    final book = testBook(TestNotifications(), () => DateTime(2024, 2, 9, 20));
    Future<void> add(String name, CalendarKind kind, int month, int day) =>
        book.save(
          Event(
            name: name,
            kind: EventKind.other,
            date: AnnualDate(calendar: kind, month: month, day: day),
            reminder: Reminder.off,
          ),
        );
    await tester.pumpWidget(SuisuiApp(book: book));
    await tester.pumpAndSettle();
    final saved = Future.wait([
      add('下月纪念', CalendarKind.solar, 3, 1),
      add('春节', CalendarKind.lunar, 1, 1),
      add('除夕', CalendarKind.lunar, 12, 30),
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
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('iPhone 从分组表单记录闰月，在详情编辑并删除', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = TestNotifications();
    final book = testBook(api, () => DateTime(2024, 2, 10, 8));
    await tester.pumpWidget(SuisuiApp(book: book));
    await tester.pumpAndSettle();
    expect(find.byType(ios.CupertinoApp), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('addEvent')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(find.text('请填写名称'), findsOneWidget);
    await tester.enterText(
      find.byType(ios.CupertinoTextFormFieldRow).first,
      '外婆',
    );
    await tester.tap(find.text('农历'));
    await tester.pumpAndSettle();

    Future<void> pick(Finder row, int index, {bool cancel = false}) async {
      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pumpAndSettle();
      final wheel = tester.widget<ios.CupertinoPicker>(
        find.byType(ios.CupertinoPicker),
      );
      wheel.scrollController!.jumpToItem(index);
      await tester.pumpAndSettle();
      await tester.tap(find.text(cancel ? '取消' : '完成').last);
      await tester.pumpAndSettle();
    }

    final month = find.byKey(const ValueKey('月份'));
    await pick(month, 5, cancel: true);
    expect(
      find.descendant(of: month, matching: find.text('二月')),
      findsOneWidget,
    );
    await pick(month, 0);
    await pick(find.byKey(const ValueKey('日期')), 29);
    final leap = find.byType(ios.CupertinoSwitch);
    await tester.ensureVisible(leap);
    await tester.tap(leap);
    await tester.pumpAndSettle();
    await pick(find.text('提醒'), Reminder.threeDays.index);
    expect(find.text(DateAdjustment.shortLunarMonth.message), findsOneWidget);
    expect(find.text(DateAdjustment.missingLeapMonth.message), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(book.upcoming.single.event.date.label, '农历 闰正月三十');
    expect(api.details.values.first.fireAt.day, 6);
    await tester.tap(find.text('外婆'));
    await tester.pumpAndSettle();
    expect(find.textContaining('2024年3月9日'), findsOneWidget);
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(ios.CupertinoTextFormFieldRow).first,
      '临时修改',
    );
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(find.text('外婆'), findsOneWidget);
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    final remove = find.text('删除记录');
    await tester.ensureVisible(remove);
    await tester.pumpAndSettle();
    await tester.tap(remove);
    await tester.pumpAndSettle();
    expect(find.byType(ios.CupertinoAlertDialog), findsOneWidget);
    await tester.tap(find.text('删除'));
    await tester.pumpAndSettle();
    expect(find.text('还没有记录的日子'), findsOneWidget);
    expect(api.requests, isEmpty);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('小屏 iPhone 在深色大字体下可查看和编辑长名称记录', (tester) async {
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
    const name = '外公外婆结婚纪念日';
    final saved = book.save(
      Event(
        name: name,
        kind: EventKind.anniversary,
        date: AnnualDate(calendar: CalendarKind.lunar, month: 12, day: 30),
        reminder: Reminder.off,
      ),
    );
    await tester.pumpAndSettle();
    await saved;
    await tester.pumpAndSettle();
    expect(find.text(name).hitTestable(), findsOneWidget);
    await tester.tap(find.text(name));
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
    await tester.tap(find.text('编辑'));
    await tester.pumpAndSettle();
    final month = find.byKey(const ValueKey('月份'));
    await tester.ensureVisible(month);
    await tester.tap(month);
    await tester.pumpAndSettle();
    expect(find.byType(ios.CupertinoPicker), findsOneWidget);
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    expect(book.upcoming.single.event.date.label, '农历 腊月三十');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
}
