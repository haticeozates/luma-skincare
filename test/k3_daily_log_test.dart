import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:luma_flutter/data/seed_data.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/luma_storage.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// K3 · Dated daily log. Synthetic data only; a fake clock crosses days.
const _key = 'luma_flutter_state_v1';

class _Clock {
  _Clock(this.now);
  DateTime now;
  DateTime call() => now;
}

class _MemoryKeyStore implements BoxKeyStore {
  List<int>? value;

  @override
  Future<List<int>?> read() async => value;

  @override
  Future<void> write(List<int> key) async => value = List<int>.from(key);
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 100));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('day change', () {
    test('a new day starts empty and the previous day is kept', () {
      final clock = _Clock(DateTime(2026, 3, 10, 9));
      final c = LumaController(clock: clock.call);
      c.setMood(MoodFeeling.stresli);
      c.setNote('sentetik gün 1');
      c.setSkinScore(4);

      clock.now = DateTime(2026, 3, 11, 8);
      expect(c.checkIn.date, '2026-03-11');
      expect(c.checkIn.hasInput, isFalse);
      expect(c.checkIn.note, isEmpty);

      c.setNote('sentetik gün 2');
      final day1 = c.dailyLog['2026-03-10']!;
      expect(day1.note, 'sentetik gün 1');
      expect(day1.moodChosen, isTrue);
      expect(day1.skinScore, 4);
      expect(c.dailyLog['2026-03-11']!.note, 'sentetik gün 2');
      expect(c.dailyHistory.map((e) => e.date), ['2026-03-11', '2026-03-10']);
    });

    test('midnight while open: refreshDay moves to the empty new day', () {
      final clock = _Clock(DateTime(2026, 3, 10, 23, 59, 30));
      final c = LumaController(clock: clock.call);
      var notified = 0;
      c.addListener(() => notified++);
      c.setNote('gece yarısından önce');
      expect(c.refreshDay(), isFalse, reason: 'same day: nothing to do');

      clock.now = DateTime(2026, 3, 11, 0, 0, 5);
      notified = 0;
      expect(c.refreshDay(), isTrue);
      expect(notified, 1);
      expect(c.refreshDay(), isFalse, reason: 'only once per new day');
      expect(c.checkIn.hasInput, isFalse);
      expect(c.dailyLog['2026-03-10']!.note, 'gece yarısından önce');

      c.setNote('gece yarısından sonra');
      expect(c.dailyLog['2026-03-10']!.note, 'gece yarısından önce');
      expect(c.dailyLog['2026-03-11']!.note, 'gece yarısından sonra');
    });

    test('an edit after midnight never lands on yesterday, even without refresh',
        () {
      final clock = _Clock(DateTime(2026, 3, 10, 23, 59));
      final c = LumaController(clock: clock.call);
      c.toggleConcern(SkinConcern.kuruluk);
      clock.now = DateTime(2026, 3, 11, 0, 1);
      c.toggleConcern(SkinConcern.sivilce); // no refreshDay call in between
      expect(c.dailyLog['2026-03-10']!.concerns, [SkinConcern.kuruluk]);
      expect(c.dailyLog['2026-03-11']!.concerns, [SkinConcern.sivilce]);
    });

    test('routine check marks also follow the controller clock', () {
      final clock = _Clock(DateTime(2026, 3, 10, 22));
      final c = LumaController(clock: clock.call)..loadDemoData();
      final routine = c.routines.first;
      final step = routine.steps.first;
      c.toggleRoutineStep(routine.id, step.id);
      expect(c.isStepCompleted(routine.id, step.id), isTrue);
      clock.now = DateTime(2026, 3, 11, 7);
      expect(c.isStepCompleted(routine.id, step.id), isFalse);
      expect(
        c.completedSteps.keys.single,
        startsWith('2026-03-10:'),
      );
    });
  });

  group('same-day edits', () {
    test('editing the same day again updates one entry, never duplicates', () {
      final clock = _Clock(DateTime(2026, 4, 2, 8));
      final c = LumaController(clock: clock.call);
      c.setNote('ilk');
      clock.now = DateTime(2026, 4, 2, 21);
      c.setNote('ikinci');
      c.setWaterGlasses(5);
      c.setWaterGlasses(6);
      expect(c.dailyLog, hasLength(1));
      expect(c.checkIn.note, 'ikinci');
      expect(c.checkIn.waterGlasses, 6);
    });

    test('clearing every answer removes the empty day', () {
      final c = LumaController(clock: () => DateTime(2026, 4, 2, 8));
      c.toggleConcern(SkinConcern.kuruluk);
      expect(c.dailyLog, hasLength(1));
      c.toggleConcern(SkinConcern.kuruluk);
      expect(c.dailyLog, isEmpty);
    });
  });

  group('skin type lives in the profile', () {
    test('setting skin type updates the profile and survives a new day', () {
      final clock = _Clock(DateTime(2026, 5, 1, 9));
      final c = LumaController(clock: clock.call);
      c.setSkinType(SkinType.kuru);
      expect(c.profile.skinType, SkinType.kuru);
      expect(c.profile.skinTypeChosen, isTrue);
      expect(c.dailyLog, isEmpty, reason: 'skin type alone is not a day entry');

      clock.now = DateTime(2026, 5, 2, 9);
      expect(c.checkIn.skinType, SkinType.kuru);
      expect(c.checkIn.skinTypeChosen, isTrue);
    });

    test('day entries are stored without skin type', () {
      final c = LumaController(clock: () => DateTime(2026, 5, 1, 9));
      c.setSkinType(SkinType.yagli);
      c.setNote('sentetik');
      final json = c.dailyLog.values.single.toLogJson();
      expect(json.containsKey('skinType'), isFalse);
      expect(json.containsKey('skinTypeChosen'), isFalse);
    });
  });

  group('cycle tracking off', () {
    test('clears period flow in every readable day and keeps the rest', () {
      final clock = _Clock(DateTime(2026, 6, 1, 9));
      final c = LumaController(clock: clock.call);
      c.updateProfile(c.profile.copyWith(tracksCycle: true));
      c.setPeriodFlow(PeriodFlow.light);
      c.setNote('not kalsın');
      clock.now = DateTime(2026, 6, 2, 9);
      c.setPeriodFlow(PeriodFlow.medium); // only cycle data on this day
      expect(c.hasCycleData, isTrue);

      c.updateProfile(c.profile.copyWith(tracksCycle: false));
      expect(c.hasCycleData, isFalse);
      final day1 = c.dailyLog['2026-06-01']!;
      expect(day1.periodFlow, PeriodFlow.none);
      expect(day1.periodFlowChosen, isFalse);
      expect(day1.note, 'not kalsın');
      expect(c.dailyLog.containsKey('2026-06-02'), isFalse);
      for (final entry in c.dailyLog.values) {
        expect(entry.toLogJson()['periodFlow'], 'none');
      }
    });

    testWidgets('the dialog names the kept-aside files it cannot clean', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () =>
                  showCycleOffConfirmDialog(context, quarantinedRecords: 1),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.textContaining('bütün günlerin regl akışı'), findsOneWidget);
      expect(find.textContaining('temizlenemez'), findsOneWidget);
    });
  });

  test('full reset removes the whole daily history', () {
    final clock = _Clock(DateTime(2026, 7, 1, 9));
    final c = LumaController(clock: clock.call);
    c.setNote('gün 1');
    clock.now = DateTime(2026, 7, 2, 9);
    c.setNote('gün 2');
    c.resetLocalData(deletePhotos: false);
    expect(c.dailyLog, isEmpty);
    expect(c.undatedCheckIn, isNull);
    expect(c.checkIn.hasInput, isFalse);
  });

  group('saved record: reopen and migration', () {
    late Directory root;
    late _MemoryKeyStore keys;

    setUp(() {
      root = Directory.systemTemp.createTempSync('luma_k3_test');
      Directory('${root.path}/secure').createSync();
      Directory('${root.path}/legacy').createSync();
      keys = _MemoryKeyStore();
    });

    tearDown(() async {
      await Hive.close();
      LumaStorage.status = StorageStatus.ready;
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    Future<void> open() async {
      expect(
        await LumaStorage.open(
          secureDir: '${root.path}/secure',
          legacyDir: '${root.path}/legacy',
          keyStore: keys,
        ),
        StorageStatus.ready,
      );
    }

    Future<void> reopen() async {
      await _settle();
      await LumaStorage.box!.flush();
      await Hive.close();
      await open();
    }

    Map<String, dynamic> saved() =>
        jsonDecode(LumaStorage.box!.get(_key) as String) as Map<String, dynamic>;

    Future<LumaController> load(DateTime now) async {
      final c = LumaController(clock: () => now);
      await c.hydrate();
      return c;
    }

    test('reopening the same day shows today; the next day starts empty',
        () async {
      await open();
      final first = LumaController(clock: () => DateTime(2026, 8, 3, 22));
      first.setMood(MoodFeeling.yorgun);
      first.setNote('sentetik akşam');
      await reopen();

      final sameDay = await load(DateTime(2026, 8, 3, 23));
      expect(sameDay.needsRecovery, isFalse);
      expect(sameDay.checkIn.note, 'sentetik akşam');
      expect(sameDay.checkIn.moodChosen, isTrue);

      final nextDay = await load(DateTime(2026, 8, 4, 7));
      expect(nextDay.checkIn.hasInput, isFalse);
      expect(nextDay.dailyLog['2026-08-03']!.note, 'sentetik akşam');
      expect(saved()['schemaVersion'], LumaController.dataSchemaVersion);
      expect(saved().containsKey('checkIn'), isFalse);
    });

    Future<void> writeLegacy(Map<String, dynamic> checkIn, {
      Map<String, dynamic>? profile,
    }) async {
      await open();
      await LumaStorage.box!.put(
        _key,
        jsonEncode({
          'products': <Object>[],
          'routines': <Object>[],
          'checkIn': checkIn,
          'profile': ?profile,
        }),
      );
    }

    test('old dated check-in moves to its own date; skin type to profile',
        () async {
      await writeLegacy(
        {
          'date': '2026-03-10',
          'skinType': 'kuru',
          'skinTypeChosen': true,
          'mood': 'stresli',
          'moodChosen': true,
          'note': 'eski sentetik not',
        },
        profile: {
          'name': '',
          'skinType': 'karma',
          'skinTypeChosen': false,
          'goals': <String>[],
          'sensitivityLevel': 'medium',
          'sensitivityChosen': false,
          'tracksCycle': false,
          'onboardingCompleted': true,
        },
      );
      final c = await load(DateTime(2026, 9, 1, 9));
      expect(c.needsRecovery, isFalse);
      final entry = c.dailyLog['2026-03-10']!;
      expect(entry.note, 'eski sentetik not');
      expect(entry.moodChosen, isTrue);
      expect(c.dailyLog.containsKey('2026-09-01'), isFalse,
          reason: 'old day is not today');
      expect(c.checkIn.note, isEmpty);
      expect(c.profile.skinType, SkinType.kuru);
      expect(c.profile.skinTypeChosen, isTrue);
      expect(c.undatedCheckIn, isNull);

      // The first save writes the new form; the old day is still there.
      c.setNote('yeni gün');
      await _settle();
      final record = saved();
      expect(record.containsKey('checkIn'), isFalse);
      final dates = [
        for (final e in record['dailyLog'] as List) (e as Map)['date'],
      ];
      expect(dates, ['2026-09-01', '2026-03-10']);
    });

    for (final badDate in [null, '', 'dün', '2026-02-31']) {
      test('old check-in with date "$badDate" is kept undated, never dated',
          () async {
        await writeLegacy({
          'date': ?badDate,
          'note': 'tarihsiz sentetik',
          'skinScore': 2,
        });
        final c = await load(DateTime(2026, 9, 1, 9));
        expect(c.needsRecovery, isFalse);
        expect(c.dailyLog, isEmpty);
        expect(c.checkIn.hasInput, isFalse);
        expect(c.undatedCheckIn!.note, 'tarihsiz sentetik');

        c.setMood(MoodFeeling.iyi);
        await reopen();
        final again = await load(DateTime(2026, 9, 2, 9));
        expect(again.undatedCheckIn!.note, 'tarihsiz sentetik');
        expect(again.dailyLog.keys, ['2026-09-01']);
      });
    }

    test('an empty old check-in adds no day', () async {
      await writeLegacy({'date': '2026-03-10'});
      final c = await load(DateTime(2026, 9, 1, 9));
      expect(c.dailyLog, isEmpty);
      expect(c.undatedCheckIn, isNull);
    });

    test('old record with cycle tracking off drops the old period flow',
        () async {
      await writeLegacy(
        {'date': '2026-03-10', 'periodFlow': 'heavy', 'periodFlowChosen': true},
        profile: {
          'name': '',
          'skinType': 'karma',
          'goals': <String>[],
          'sensitivityLevel': 'medium',
          'tracksCycle': false,
          'onboardingCompleted': true,
        },
      );
      final c = await load(DateTime(2026, 9, 1, 9));
      expect(c.dailyLog, isEmpty);
      expect(c.hasCycleData, isFalse);
    });

    test('a day with a damaged date is not loaded and not overwritten',
        () async {
      await open();
      final raw = jsonEncode({
        'schemaVersion': 2,
        'products': <Object>[],
        'dailyLog': [
          {'date': '10.03.2026', 'note': 'sentetik'},
        ],
      });
      await LumaStorage.box!.put(_key, raw);
      final c = await load(DateTime(2026, 9, 1, 9));
      expect(c.recoveryReason, DataRecoveryReason.unreadableRecord);
      c.setNote('yazılmamalı');
      await _settle();
      expect(LumaStorage.box!.get(_key), raw);
    });

    test('a record from a newer schema is left untouched', () async {
      await open();
      final raw = jsonEncode({
        'schemaVersion': LumaController.dataSchemaVersion + 1,
        'dailyLog': <Object>[],
      });
      await LumaStorage.box!.put(_key, raw);
      final c = await load(DateTime(2026, 9, 1, 9));
      expect(c.recoveryReason, DataRecoveryReason.newerVersion);
      expect(LumaStorage.box!.get(_key), raw);
    });
  });

  test('history survives an internal export/import round trip', () async {
    final clock = _Clock(DateTime(2026, 10, 1, 9));
    final source = LumaController(clock: clock.call);
    source.setNote('gün 1');
    clock.now = DateTime(2026, 10, 2, 9);
    source.setNote('gün 2');
    final target = LumaController(clock: clock.call);
    final result = await target.importLocalDataJson(source.exportLocalDataJson());
    expect(result.isSuccess, isTrue);
    expect(target.dailyLog.keys.toSet(), {'2026-10-01', '2026-10-02'});
    expect(target.checkIn.note, 'gün 2');
  });

  testWidgets('returning from background moves the screen to the new day', (
    tester,
  ) async {
    final clock = _Clock(DateTime(2026, 11, 5, 23, 50));
    final c = LumaController(clock: clock.call)
      ..isReady = true
      ..profile = initialUserProfile.copyWith(onboardingCompleted: true);
    c.setNote('dünkü sentetik not');
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [lumaControllerProvider.overrideWith((ref) => c)],
        child: const MaterialApp(home: LumaHome()),
      ),
    );
    await tester.pump();
    expect(c.checkIn.note, 'dünkü sentetik not');

    clock.now = DateTime(2026, 11, 6, 8);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    expect(c.checkIn.hasInput, isFalse);
    expect(c.dailyLog['2026-11-05']!.note, 'dünkü sentetik not');
    expect(c.refreshDay(), isFalse, reason: 'resume already moved the day');

    await tester.pumpWidget(const SizedBox());
  });
}
