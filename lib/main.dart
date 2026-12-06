import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:material_ui/material_ui.dart';

import 'audio/tones.dart';
import 'data/event_store.dart';
import 'daybook.dart';
import 'notifications/device_notifications.dart';
import 'ui/home.dart';
import 'ui/phone.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final audio = ToneAudio();
  final store = EventStore(EventStore.openOnDevice);
  runApp(
    SuisuiApp(
      book: Daybook(store, DeviceNotifications(audio, store), audio: audio),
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
        localizationsDelegates: const [
          ...cupertino.GlobalCupertinoLocalizations.delegates,
          GlobalMaterialLocalizations.delegate,
        ],
        theme: const cupertino.CupertinoThemeData(
          primaryColor: cupertino.CupertinoDynamicColor.withBrightness(
            color: Color(0xff9b4166),
            darkColor: Color(0xffffb1d0),
          ),
          scaffoldBackgroundColor:
              cupertino.CupertinoDynamicColor.withBrightness(
                color: Color(0xfffff8f5),
                darkColor: Color(0xff20191e),
              ),
          barBackgroundColor: cupertino.CupertinoDynamicColor.withBrightness(
            color: Color(0xfafff8f5),
            darkColor: Color(0xfa20191e),
          ),
        ),
        builder: (context, child) => Theme(
          data: _phoneTheme(MediaQuery.platformBrightnessOf(context)),
          child: child!,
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
      theme: _phoneTheme(Brightness.light),
      darkTheme: _phoneTheme(Brightness.dark),
      home: HomePage(book: book),
    );
  }

  ThemeData _phoneTheme(Brightness brightness) {
    final colors = ColorScheme.fromSeed(
      seedColor: const Color(0xffae547b),
      brightness: brightness,
      surface: brightness == Brightness.light
          ? const Color(0xfffff8f5)
          : const Color(0xff20191e),
    );
    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarThemeData(
        centerTitle: false,
        backgroundColor: colors.surface,
        titleTextStyle: TextStyle(
          color: colors.onSurface,
          fontSize: 21,
          fontWeight: FontWeight.w700,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.surfaceContainerLowest,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
      ),
    );
  }
}
