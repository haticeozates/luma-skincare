import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// K8.1 · Replays the conditions of the one-time `_dependents.isEmpty`
/// assertion seen in the K8 simulator run: the manual product sheet opened
/// from the first-steps card, the app sent to the background and back, a
/// dropdown changed, and "Dolaba ekle" tapped at once. Synthetic data only.

Future<void> _pumpFrames(WidgetTester tester, int count, int ms) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(Duration(milliseconds: ms));
  }
}

Future<LumaController> _openSheetFromFirstSteps(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1179, 2556);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final c = LumaController()
    ..products = []
    ..routines = [];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [lumaControllerProvider.overrideWith((ref) => c)],
      child: MaterialApp(
        home: Scaffold(
          body: Consumer(
            builder: (context, ref, _) => ListView(
              children: [
                DemoDataCard(controller: ref.watch(lumaControllerProvider)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Kendi ürününü ekle'));
  await _pumpFrames(tester, 10, 100);
  expect(find.text('Dolaba ekle'), findsOneWidget);
  return c;
}

Future<void> _backgroundAndReturn(WidgetTester tester) async {
  final binding = tester.binding;
  binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
  await tester.pump(const Duration(milliseconds: 200));
  binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
  binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pump();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final gapMs in [0, 16, 50, 120, 300]) {
    testWidgets(
      'background, change category, save after ${gapMs}ms closes cleanly',
      (tester) async {
        final c = await _openSheetFromFirstSteps(tester);
        await tester.enterText(find.byType(TextField).at(1), 'Örnek Krem');
        await tester.pump();
        await _backgroundAndReturn(tester);

        // Change the category; the menu is still closing when the save tap
        // comes in.
        await tester.tap(find.text('Serum').last);
        await _pumpFrames(tester, 5, 100);
        await tester.tap(find.text('Nemlendirici').last);
        if (gapMs > 0) await tester.pump(Duration(milliseconds: gapMs));
        await tester.tap(find.text('Dolaba ekle'), warnIfMissed: false);
        await _pumpFrames(tester, 12, 100);
        // With no gap the tap lands on the closing menu, not the button; the
        // user taps again.
        if (find.text('Dolaba ekle').evaluate().isNotEmpty) {
          await tester.tap(find.text('Dolaba ekle'));
          await _pumpFrames(tester, 12, 100);
        }

        expect(tester.takeException(), isNull);
        expect(find.text('Dolaba ekle'), findsNothing);
        expect(c.products, hasLength(1));
        expect(c.products.single.name, 'Örnek Krem');
      },
    );
  }

  testWidgets('background while the dropdown menu is open, then save', (
    tester,
  ) async {
    final c = await _openSheetFromFirstSteps(tester);
    await tester.enterText(find.byType(TextField).at(1), 'Örnek Krem');
    await tester.pump();
    await tester.tap(find.text('Serum').last);
    await _pumpFrames(tester, 5, 100);
    await _backgroundAndReturn(tester);
    await tester.tap(find.text('Tonik').last);
    await tester.tap(find.text('Dolaba ekle'), warnIfMissed: false);
    await _pumpFrames(tester, 12, 100);
    // If the tap landed while the menu closed, the sheet may still be open;
    // finish the save the way a user would.
    if (find.text('Dolaba ekle').evaluate().isNotEmpty) {
      await tester.tap(find.text('Dolaba ekle'));
      await _pumpFrames(tester, 12, 100);
    }

    expect(tester.takeException(), isNull);
    expect(c.products, hasLength(1));
  });
}
