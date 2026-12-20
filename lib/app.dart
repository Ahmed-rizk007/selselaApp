import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'features/auth/auth_screen.dart';
import 'features/shell/app_shell.dart';
import 'state/appearance_store.dart';
import 'state/auth_store.dart';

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
      home: const AuthGate(),
    );
  }
}

/// بوابة الدخول: مسجل دخول يروح للرئيسية، غير كده لصفحة الدخول.
/// الخروج بيرجّع هنا تلقائيًا لأن الحالة بتتغير.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isLoggedIn =
        context.select<AuthStore, bool>((AuthStore s) => s.isLoggedIn);
    return isLoggedIn ? const AppShell() : const AuthScreen();
  }
}
