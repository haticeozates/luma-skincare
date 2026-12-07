import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:luma_flutter/logic/luma_logic.dart';
import 'package:luma_flutter/models/luma_models.dart';
import 'package:luma_flutter/services/luma_storage.dart';
import 'package:luma_flutter/state/luma_controller.dart';
import 'package:luma_flutter/ui/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// K4 · Routine history and statistics. Synthetic routines only; a fake
/// clock moves between days.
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

Routine _routine(String id, List<String> stepIds, {String title = 'Sentetik'}) =>
    Routine(
      id: id,
      title: title,
      time: RoutineTime.night,
      tone: RoutineTone.sage,
      scheduleDays: RoutineDay.values,
      steps: [for (final s in stepIds) RoutineStep(id: s, label: 'Adım $s')],
    );

RoutineDayStat _stat(LumaController c, DateTime date) =>
    routineDayStat(c.routinesPlannedOn(date), c.completedSteps, date);

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 100));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final d1 = DateTime(2026, 3, 9, 20); // Monday
  final d2 = DateTime(2026, 3, 10, 20);
  final d3 = DateTime(2026, 3, 11, 20);

  LumaController withRoutine(_Clock clock) {
    final c = LumaController(clock: clock.call);
    c.saveRoutine(_routine('r1', ['s1', 's2']));
    return c;
  }

  group('changing or deleting a routine keeps earlier days', () {
    test('editing a routine does not change yesterday', () {
      final clock = _Clock(d1);
      final c = withRoutine(clock);
      c.toggleRoutineStep('r1', 's1');
      c.toggleRoutineStep('r1', 's2');
      expect(_stat(c, d1).status, RoutineDayStatus.complete);

      clock.now = d2;
      c.saveRoutine(_routine('r1', ['s1', 's2', 's3'], title: 'Yeni'));
      final past = _stat(c, d1);
      expect(past.status, RoutineDayStatus.complete);
      expect(past.plannedSteps, 2);
      expect(past.completedSteps, 2);
      expect(c.routinesPlannedOn(d1)!.single.title, 'Sentetik');
      expect(_stat(c, d2).plannedSteps, 3);
    });

    test('deleting a routine keeps its past plan and marks', () {
      final clock = _Clock(d1);
      final c = withRoutine(clock);
      c.toggleRoutineStep('r1', 's1');
      c.toggleRoutineStep('r1', 's2');
      final marks = Map<String, bool>.from(c.completedSteps);

      clock.now = d2;
      c.deleteRoutine('r1');
      expect(c.completedSteps, marks);
      expect(_stat(c, d1).status, RoutineDayStatus.complete);
      expect(_stat(c, d2).status, RoutineDayStatus.noPlan);
      expect(c.routineHistory.last.routine, isNull);
      expect(c.routineHistory.last.effectiveFrom, '2026-03-10');
    });

    test('a routine added today is not back-filled into earlier days', () {
      final clock = _Clock(d1);
      final c = withRoutine(clock);
      clock.now = d2;
      c.saveRoutine(_routine('r2', ['x']));
      expect(c.routinesPlannedOn(d1)!.map((r) => r.id), ['r1']);
      expect(c.routinesPlannedOn(d2)!.map((r) => r.id).toSet(), {'r1', 'r2'});
    });
  });

  group('changes on the same day', () {
    test('several edits keep one version for the day and the marks', () {
      final c = withRoutine(_Clock(d1));
      c.toggleRoutineStep('r1', 's1');
      c.saveRoutine(_routine('r1', ['s1', 's2'], title: 'Ad değişti'));
      c.reorderRoutineStep('r1', 0, 2);
      expect(
        c.routineHistory.where((v) => v.routineId == 'r1'),
        hasLength(1),
      );
      expect(c.isStepCompleted('r1', 's1'), isTrue);
      expect(c.todayCompletedCount, 1);
    });

    test('removing a step and adding it back the same day keeps its mark', () {
      final c = withRoutine(_Clock(d1));
      c.toggleRoutineStep('r1', 's1');
      c.saveRoutine(_routine('r1', ['s2']));
      expect(c.todayCompletedCount, 0, reason: 's1 is not planned now');
      expect(c.completedSteps.keys, contains('2026-03-09:r1:s1'));
      c.saveRoutine(_routine('r1', ['s1', 's2']));
      expect(c.todayCompletedCount, 1);
    });
  });

  group('day change and undone marks', () {
    test('an open today does not break the streak; a day without marks ends it',
        () {
      final clock = _Clock(d1);
      final c = withRoutine(clock);
      c.toggleRoutineStep('r1', 's1');
      c.toggleRoutineStep('r1', 's2');
      expect(c.currentStreak, 1);

      clock.now = d2; // new day, nothing marked yet
      expect(_stat(c, d2).status, RoutineDayStatus.noRecord);
      expect(c.currentStreak, 1);
      expect(c.weeklyInsight.noRecordDays, 0, reason: 'today is still open');

      clock.now = d3; // d2 passed without marks
      final week = c.weeklyInsight;
      expect(week.streakDays, 0);
      expect(week.noRecordDays, 1);
      expect(week.recordedRoutineDays, 1);
      // A day without marks is not counted as a failed day in the rate.
      expect(week.completionRate, 1.0);
      expect(week.plannedSteps, 2);
      expect(week.completedSteps, 2);
    });

    test('a partly done today keeps yesterday\'s streak', () {
      final clock = _Clock(d1);
      final c = withRoutine(clock);
      c.toggleRoutineStep('r1', 's1');
      c.toggleRoutineStep('r1', 's2');
      clock.now = d2;
      c.toggleRoutineStep('r1', 's1');
      expect(_stat(c, d2).status, RoutineDayStatus.partial);
      expect(c.currentStreak, 1);
    });

    test('an undone mark is removed and never counted', () {
      final c = withRoutine(_Clock(d1));
      c.toggleRoutineStep('r1', 's1');
      c.toggleRoutineStep('r1', 's1');
      expect(c.completedSteps, isEmpty);
      expect(c.todayCompletedCount, 0);
      expect(c.weeklyInsight.routineHasData, isFalse);
    });

    test('old "false" marks and marks of unplanned steps are not counted', () {
      final c = withRoutine(_Clock(d1));
      c.completedSteps = {
        '2026-03-09:r1:s1': false,
        '2026-03-09:r1:other': true,
        '2026-03-09:ghost:s1': true,
      };
      final stat = _stat(c, d1);
      expect(stat.plannedSteps, 2);
      expect(stat.completedSteps, 0);
      expect(stat.status, RoutineDayStatus.noRecord);
      expect(c.currentStreak, 0);
    });
  });

  group('one streak everywhere', () {
    test('the header, card and weekly insight use the same value', () {
      final clock = _Clock(d1);
      final c = withRoutine(clock);
      c.toggleRoutineStep('r1', 's1'); // partial only
      expect(c.currentStreak, 0, reason: 'a partial day is not a streak day');
      expect(c.weeklyInsight.streakDays, c.currentStreak);
      c.toggleRoutineStep('r1', 's2');
      expect(c.currentStreak, 1);
      expect(c.weeklyInsight.streakDays, 1);
    });

    test('no streak is carried across the unknown-plan boundary', () {
      final plan = plannedRoutinesFromHistory(
        [
          RoutineVersion(
            routineId: 'r1',
            effectiveFrom: '2026-03-09',
            routine: _routine('r1', ['s1']),
          ),
        ],
        '2026-03-09',
        DateTime(2026, 3, 8, 12),
      );
      expect(plan, isNull);
      final streak = buildStreakDays(
        const [],
        {'2026-03-08:r1:s1': true, '2026-03-09:r1:s1': true},
        DateTime(2026, 3, 9, 12),
        (date) => plannedRoutinesFromHistory(
          [
            RoutineVersion(
              routineId: 'r1',
              effectiveFrom: '2026-03-09',
              routine: _routine('r1', ['s1']),
            ),
          ],
          '2026-03-09',
          date,
        ),
      );
      expect(streak, 1);
    });
  });

  group('routine tracking and skin observations are separate', () {
    test('a profile skin type alone is not an observation or data', () {
      final c = LumaController(clock: () => d1);
      c.setSkinType(SkinType.kuru);
      expect(c.checkIn.hasInput, isFalse);
      final week = c.weeklyInsight;
      expect(week.hasData, isFalse);
      expect(week.observationDays, 0);
      expect(week.summary, contains('veri yok'));
    });

    test('observations without routine marks: rate is "no data", not 0%', () {
      final clock = _Clock(d1);
      final c = withRoutine(clock);
      c.setNote('sentetik gözlem');
      clock.now = d2;
      c.setMood(MoodFeeling.iyi);
      final week = c.weeklyInsight;
      expect(week.hasData, isTrue);
      expect(week.routineHasData, isFalse);
      expect(week.observationDays, 2);
      expect(week.summary, contains('tamamlama oranı için veri yok'));
    });

    test('routine marks without observations count only as routine data', () {
      final c = withRoutine(_Clock(d1));
      c.toggleRoutineStep('r1', 's1');
      final week = c.weeklyInsight;
      expect(week.routineHasData, isTrue);
      expect(week.observationDays, 0);
      expect(week.completionRate, .5);
    });

    testWidgets('cards say "Veri yok" when there is nothing to measure', (
      tester,
    ) async {
      final c = LumaController(clock: () => d1)..setSkinType(SkinType.kuru);
      tester.view.physicalSize = const Size(430, 932);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [lumaControllerProvider.overrideWith((ref) => c)],
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    const StreakCard(),
                    WeeklyInsightCard(insight: c.weeklyInsight),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Veri yok'), findsOneWidget);
      expect(find.text('Rutin: veri yok'), findsOneWidget);
      expect(find.text('Cilt günlüğü: veri yok'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
    });
  });

  test('full reset clears the routine history', () {
    final c = withRoutine(_Clock(d1));
    expect(c.routineHistory, isNotEmpty);
    c.resetLocalData(deletePhotos: false);
    expect(c.routineHistory, isEmpty);
  });

  group('saved record: migration and reopen', () {
    late Directory root;
    late _MemoryKeyStore keys;

    setUp(() {
      root = Directory.systemTemp.createTempSync('luma_k4_test');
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

    Map<String, dynamic> saved() =>
        jsonDecode(LumaStorage.box!.get(_key) as String) as Map<String, dynamic>;

    test('an old record keeps its marks; earlier plans stay unknown', () async {
      await open();
      final oldMarks = {
        '2026-03-07:r1:s1': true,
        '2026-03-07:r1:s2': true,
        '2026-03-08:r1:s1': true,
      };
      await LumaStorage.box!.put(
        _key,
        jsonEncode({
          'schemaVersion': 2,
          'routines': [_routine('r1', ['s1', 's2']).toJson()],
          'completedSteps': oldMarks,
          'dailyLog': <Object>[],
        }),
      );
      final c = LumaController(clock: () => d1);
      await c.hydrate();
      expect(c.needsRecovery, isFalse);
      expect(c.routineHistoryStart, '2026-03-09');
      expect(c.completedSteps, oldMarks);
      expect(c.routinesPlannedOn(DateTime(2026, 3, 8, 12)), isNull);
      expect(
        _stat(c, DateTime(2026, 3, 7, 12)).status,
        RoutineDayStatus.unknownPlan,
      );
      final week = c.weeklyInsight;
      expect(week.unknownPlanDays, 6);
      expect(week.routineHasData, isFalse);
      expect(week.streakDays, 0, reason: 'old days are not assumed complete');

      c.toggleRoutineStep('r1', 's1');
      await _settle();
      final record = saved();
      expect(record['schemaVersion'], LumaController.dataSchemaVersion);
      expect(record['routineHistoryStart'], '2026-03-09');
      final stored = Map<String, dynamic>.from(record['completedSteps'] as Map);
      for (final key in oldMarks.keys) {
        expect(stored[key], isTrue);
      }
    });

    test('history survives closing and reopening the app', () async {
      await open();
      final clock = _Clock(d1);
      final c = withRoutine(clock);
      c.toggleRoutineStep('r1', 's1');
      c.toggleRoutineStep('r1', 's2');
      clock.now = d2;
      c.saveRoutine(_routine('r1', ['s1']));
      await _settle();
      await LumaStorage.box!.flush();
      await Hive.close();
      await open();

      final again = LumaController(clock: () => d3);
      await again.hydrate();
      expect(_stat(again, d1).status, RoutineDayStatus.complete);
      expect(_stat(again, d1).plannedSteps, 2);
      expect(_stat(again, d2).plannedSteps, 1);
    });

    test('a damaged routine history is not loaded and not overwritten',
        () async {
      await open();
      final raw = jsonEncode({
        'schemaVersion': 3,
        'routineHistoryStart': '2026-03-09',
        'routineHistory': [
          {'routineId': 'r1', 'effectiveFrom': 'dün', 'routine': null},
        ],
      });
      await LumaStorage.box!.put(_key, raw);
      final c = LumaController(clock: () => d1);
      await c.hydrate();
      expect(c.recoveryReason, DataRecoveryReason.unreadableRecord);
      c.saveRoutine(_routine('r9', ['a']));
      await _settle();
      expect(LumaStorage.box!.get(_key), raw);
    });
  });
}
