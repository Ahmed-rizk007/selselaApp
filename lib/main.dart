import 'dart:async';

import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/repositories/habit_repository.dart';
import 'data/services/api_client.dart';
import 'state/appearance_store.dart';
import 'state/auth_store.dart';
import 'state/habit_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تحميل بيانات اللغة العربية لتنسيق التواريخ.
  await initializeDateFormatting('ar');

  final ApiClient apiClient = ApiClient();
  final AuthStore authStore = AuthStore(apiClient: apiClient);
  final HabitStore habitStore = HabitStore(
    HabitRepository(),
    apiClient: apiClient,
    tokenProvider: () => authStore.token,
  );
  final AppearanceStore appearanceStore = AppearanceStore();

  // أول ما الدخول ينجح، العادات المحلية (بما فيها التجريبية)
  // بتترفع للحساب وتتدمج مع نسخة السيرفر.
  authStore.onAuthenticated = () => unawaited(habitStore.syncNow());

  // بنحمّل الكل مع بعض قبل أول رسمة عشان مايبقاش فيه "وميض".
  await Future.wait(<Future<void>>[
    habitStore.load(),
    appearanceStore.load(),
    authStore.load(),
  ]);

  // جلسة محفوظة من قبل؟ زامِن في الخلفية من غير ما نعطّل الفتح.
  if (authStore.isLoggedIn) {
    unawaited(habitStore.syncNow());
  }

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<HabitStore>.value(value: habitStore),
        ChangeNotifierProvider<AppearanceStore>.value(value: appearanceStore),
        ChangeNotifierProvider<AuthStore>.value(value: authStore),
      ],
      child: const SelselaApp(),
    ),
  );
}
