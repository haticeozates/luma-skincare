import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_flutter/services/reminder_service.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Closing a sheet or dialog with a focused text field must not use a disposed
/// controller while the closing animation is still running.
class _RecordingReminderService extends ReminderService {
  var cancelCount = 0;

  @override
  Future<void> cancelAll() async => cancelCount++;
}

void main() {
  Future<void> pumpHost(
    WidgetTester tester,
    void Function(BuildContext, WidgetRef) open, {
    LumaController? controller,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          if (controller != null)
            lumaControllerProvider.overrideWith((ref) => controller),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => open(context, ref),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('adding a manual product with a focused field closes cleanly', (
    tester,
  ) async {
    await pumpHost(tester, showManualProductSheet);
    await tester.enterText(find.widgetWithText(TextField, 'Ürün adı'), 'Krem');
    await tester.ensureVisible(find.text('Dolaba ekle'));
    await tester.tap(find.text('Dolaba ekle'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Ürünü elle ekle'), findsNothing);
  });

  testWidgets('profile sheet with a focused name field saves cleanly', (
    tester,
  ) async {
    await pumpHost(tester, showProfileSheet);
    await tester.enterText(find.widgetWithText(TextField, 'Ad'), 'Test');
    final save = find.text('Kaydet');
    await tester.scrollUntilVisible(
      save,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  // K2: plain-text clipboard backup and paste-in import are off in V1
  // (AppEdition.plainTextBackupEnabled). The card explains this instead.
  testWidgets('V1 profile shows no plain-text backup actions', (tester) async {
    await pumpHost(tester, showProfileSheet);
    final note = find.textContaining('Yedek alma ve geri yükleme');
    await tester.scrollUntilVisible(
      note,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(note, findsOneWidget);
    expect(find.text('Yerel veri yedeğini kopyala'), findsNothing);
    expect(find.text('Yedeği içe aktar'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reset asks first and also cancels reminders', (tester) async {
    final reminders = _RecordingReminderService();
    final controller = LumaController(reminderService: reminders)
      ..loadDemoData();
    final productCount = controller.products.length;
    expect(productCount, greaterThan(0));
    await pumpHost(tester, showProfileSheet, controller: controller);
    final reset = find.text('Yerel veriyi sıfırla');
    await tester.scrollUntilVisible(
      reset,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(reset);
    await tester.pumpAndSettle();

    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(find.text('Tüm yerel veri silinsin mi?'), findsOneWidget);
    await tester.tap(find.text('Vazgeç'));
    await tester.pumpAndSettle();
    expect(controller.products, hasLength(productCount));
    expect(reminders.cancelCount, 0);

    await tester.tap(reset);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sıfırla'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(controller.products, isEmpty);
    expect(reminders.cancelCount, 1);
    expect(find.text('Profil ve ayarlar'), findsNothing);
  });
}
