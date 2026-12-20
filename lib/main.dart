import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/repositories/habit_repository.dart';
import 'state/appearance_store.dart';
import 'state/habit_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // تحميل بيانات اللغة العربية لتنسيق التواريخ.
  await initializeDateFormatting('ar');

  final HabitStore habitStore = HabitStore(HabitRepository());
  final AppearanceStore appearanceStore = AppearanceStore();

  // بنحمّل الاتنين مع بعض قبل أول رسمة عشان مايبقاش فيه "وميض".
  await Future.wait(<Future<void>>[
    habitStore.load(),
    appearanceStore.load(),
  ]);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<HabitStore>.value(value: habitStore),
        ChangeNotifierProvider<AppearanceStore>.value(value: appearanceStore),
      ],
      child: const SelselaApp(),
    ),
  );
}
