import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selsela/features/home/widgets/progress_ring.dart';

void main() {
  for (final progress in <double>[0, 0.5, 1]) {
    testWidgets('الحلقة نفسها بمقاس 112 والنسبة تحتها عند $progress', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ProgressRing(progress: progress, size: 112, stroke: 7),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // المهم مقاس المؤشر نفسه، مش مقاس الودجت كلها:
      // من غير Positioned.fill كان بيطلع 36 بس مهما كان size.
      final indicator = tester.getRect(find.byType(CircularProgressIndicator));
      expect(indicator.width, 112);
      expect(indicator.height, 112);
      final label = tester.getRect(find.byType(Text));
      expect(label.top, greaterThanOrEqualTo(indicator.bottom));
      expect(label.width, lessThan(indicator.width));
    });
  }
}
