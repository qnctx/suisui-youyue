import 'package:material_ui/material_ui.dart';

import 'data/event_store.dart';
import 'daybook.dart';
import 'notifications/device_notifications.dart';
import 'ui/home.dart';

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
    final colors = ColorScheme.fromSeed(seedColor: const Color(0xff285c51))
        .copyWith(
          primary: const Color(0xff285c51),
          surface: const Color(0xfffaf9f4),
          onSurface: const Color(0xff24352f),
          primaryContainer: const Color(0xffdcebe2),
        );
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '岁岁有约',
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: colors,
        scaffoldBackgroundColor: colors.surface,
        appBarTheme: AppBarThemeData(
          backgroundColor: colors.surface,
          foregroundColor: colors.onSurface,
          centerTitle: false,
          scrolledUnderElevation: 0,
        ),
        inputDecorationTheme: InputDecorationThemeData(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      home: HomePage(book: book),
    );
  }
}
