import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:material_ui/material_ui.dart';

import 'data/event_store.dart';
import 'daybook.dart';
import 'notifications/device_notifications.dart';
import 'ui/home.dart';
import 'ui/phone.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    SuisuiApp(
      book: Daybook(EventStore(EventStore.openOnDevice), DeviceNotifications()),
    ),
  );
}

class SuisuiApp extends StatelessWidget {
  const SuisuiApp({super.key, required this.book});
  final Daybook book;

  @override
  Widget build(BuildContext context) {
    const locale = Locale('zh', 'CN');
    if (usesCupertino) {
      return cupertino.CupertinoApp(
        debugShowCheckedModeBanner: false,
        title: '岁岁有约',
        locale: locale,
        supportedLocales: const [locale],
        localizationsDelegates:
            cupertino.GlobalCupertinoLocalizations.delegates,
        theme: const cupertino.CupertinoThemeData(
          primaryColor: cupertino.CupertinoDynamicColor.withBrightness(
            color: Color(0xff285c51),
            darkColor: Color(0xff9bd4c1),
          ),
          scaffoldBackgroundColor:
              cupertino.CupertinoColors.systemGroupedBackground,
        ),
        home: HomePage(book: book),
      );
    }
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '岁岁有约',
      locale: locale,
      supportedLocales: const [locale],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: _androidTheme(Brightness.light),
      darkTheme: _androidTheme(Brightness.dark),
      home: HomePage(book: book),
    );
  }

  ThemeData _androidTheme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xff285c51),
      brightness: brightness,
    );
    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: const AppBarThemeData(centerTitle: false),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surfaceContainerLow,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
