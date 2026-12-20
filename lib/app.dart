import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'features/shell/app_shell.dart';
import 'state/appearance_store.dart';

/// جذر التطبيق: اللغة، الاتجاه (RTL)، والثيم الفاتح/الغامق.
class SelselaApp extends StatelessWidget {
  const SelselaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeMode mode =
        context.select<AppearanceStore, ThemeMode>((AppearanceStore s) => s.mode);

    return MaterialApp(
      title: 'سِلسلة',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      themeMode: mode,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: const AppShell(),
    );
  }
}
