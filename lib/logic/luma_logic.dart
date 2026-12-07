import '../config/app_edition.dart';
import '../data/sample_products.dart';
import '../data/labels.dart';
import '../models/luma_models.dart';

const affiliateDisclosureCopy =
    'Bu bağlantılar mağazaların arama sayfasını açar. Luma komisyon almaz; fiyat, stok ve ürün bilgisini doğrulamaz. Ürün notları dolabın, cilt günlüğün ve hazır kurallara göre hazırlanır.';

RoutineDay weekdayKey([DateTime? date]) {
  final weekday = (date ?? DateTime.now()).weekday;
  return switch (weekday) {
    DateTime.monday => RoutineDay.mon,
    DateTime.tuesday => RoutineDay.tue,
    DateTime.wednesday => RoutineDay.wed,
    DateTime.thursday => RoutineDay.thu,
    DateTime.friday => RoutineDay.fri,
    DateTime.saturday => RoutineDay.sat,
    _ => RoutineDay.sun,
  };
}

DateTime parseDateKey(String dateKey) => DateTime.parse('${dateKey}T12:00:00');

String completionKey(String date, String routineId, String stepId) =>
    '$date:$routineId:$stepId';

int totalSteps(List<Routine> routines) =>
    routines.fold(0, (sum, routine) => sum + routine.steps.length);

List<Routine> routinesForDate(List<Routine> routines, DateTime date) {
  final day = weekdayKey(date);
  return routines
      .where((routine) => routine.scheduleDays.contains(day))
      .toList();
}

int completedStepsForDay(
  List<Routine> routines,
  Map<String, bool> completedSteps,
  String dateKey,
) {
  var count = 0;
  for (final routine in routines) {
    for (final step in routine.steps) {
      if (completedSteps[completionKey(dateKey, routine.id, step.id)] == true) {
        count++;
      }
    }
  }
  return count;
}

double completionRateForDate(
  List<Routine> routines,
  Map<String, bool> completedSteps,
  DateTime date,
) {
  final dateRoutines = routinesForDate(routines, date);
  final total = totalSteps(dateRoutines);
  if (total == 0) return 0;
  return completedStepsForDay(dateRoutines, completedSteps, todayKey(date)) /
      total;
}

/// Plan lookup for a day: the routines planned then, or null when the plan
/// of that day is unknown (before the routine history starts).
typedef RoutinePlanLookup = List<Routine>? Function(DateTime date);

/// Routines planned on [date] according to the dated [history]. Returns null
/// for days before [historyStart]: an unknown plan is never invented.
List<Routine>? plannedRoutinesFromHistory(
  List<RoutineVersion> history,
  String? historyStart,
  DateTime date,
) {
  final key = todayKey(date);
  if (historyStart == null || key.compareTo(historyStart) < 0) return null;
  final latest = <String, RoutineVersion>{};
  for (final version in history) {
    if (version.effectiveFrom.compareTo(key) > 0) continue;
    final known = latest[version.routineId];
    if (known == null ||
        version.effectiveFrom.compareTo(known.effectiveFrom) >= 0) {
      latest[version.routineId] = version;
    }
  }
  final day = weekdayKey(date);
  return [
    for (final version in latest.values)
      if (version.routine != null &&
          version.routine!.scheduleDays.contains(day))
        version.routine!,
  ];
}

/// Status of one day. Only marks on steps planned that day are counted, and
/// only marks that are still set (an undone mark does not count).
RoutineDayStat routineDayStat(
  List<Routine>? planned,
  Map<String, bool> completedSteps,
  DateTime date,
) {
  final key = todayKey(date);
  if (planned == null) {
    return RoutineDayStat(
      dateKey: key,
      status: RoutineDayStatus.unknownPlan,
      plannedSteps: 0,
      completedSteps: 0,
    );
  }
  final total = totalSteps(planned);
  final done = total == 0
      ? 0
      : completedStepsForDay(planned, completedSteps, key);
  final status = total == 0
      ? RoutineDayStatus.noPlan
      : done == 0
      ? RoutineDayStatus.noRecord
      : done >= total
      ? RoutineDayStatus.complete
      : RoutineDayStatus.partial;
  return RoutineDayStat(
    dateKey: key,
    status: status,
    plannedSteps: total,
    completedSteps: done,
  );
}

/// The one streak definition (K4): consecutive fully completed days, going
/// back from today. Today counts only once it is complete (the day is not
/// over yet). Days with no plan are skipped. A planned day without marks or
/// with missing steps ends the streak; the start of the routine history
/// (unknown plan) ends it too, so nothing before it is assumed.
int buildStreakDays(
  List<Routine> routines,
  Map<String, bool> completedSteps, [
  DateTime? now,
  RoutinePlanLookup? planFor,
]) {
  final current = now ?? DateTime.now();
  final lookup = planFor ?? (date) => routinesForDate(routines, date);
  var streak = 0;
  for (var offset = 0; offset < 366; offset++) {
    final date = current.subtract(Duration(days: offset));
    final stat = routineDayStat(lookup(date), completedSteps, date);
    switch (stat.status) {
      case RoutineDayStatus.complete:
        streak++;
      case RoutineDayStatus.noPlan:
        continue;
      case RoutineDayStatus.unknownPlan:
        return streak;
      case RoutineDayStatus.partial:
      case RoutineDayStatus.noRecord:
        if (offset == 0) continue;
        return streak;
    }
  }
  return streak;
}

/// Fewer recorded days than this give only the measured numbers, no verdict.
const minRecordedDaysForWeeklyComment = 3;

WeeklyInsight buildWeeklyInsight({
  required List<Routine> routines,
  required Map<String, bool> completedSteps,
  required DailyCheckIn checkIn,
  required List<SkinProgressEntry> progressEntries,
  DateTime? now,
  RoutinePlanLookup? planFor,
  Map<String, DailyCheckIn>? dailyLog,
}) {
  final current = now ?? DateTime.now();
  final lookup = planFor ?? (date) => routinesForDate(routines, date);
  var completed = 0;
  var planned = 0;
  var recordedDays = 0;
  var noRecordDays = 0;
  var unknownDays = 0;
  var bestRate = -1.0;
  var bestDay = current;
  final stats = <RoutineDayStat>[];

  for (var offset = 6; offset >= 0; offset--) {
    final date = current.subtract(Duration(days: offset));
    final stat = routineDayStat(lookup(date), completedSteps, date);
    stats.add(stat);
    switch (stat.status) {
      case RoutineDayStatus.unknownPlan:
        unknownDays++;
      case RoutineDayStatus.noPlan:
        break;
      case RoutineDayStatus.noRecord:
        // Today without marks is still open, not a missed day.
        if (offset != 0) noRecordDays++;
      case RoutineDayStatus.partial:
      case RoutineDayStatus.complete:
        recordedDays++;
        planned += stat.plannedSteps;
        completed += stat.completedSteps;
        final rate = stat.completedSteps / stat.plannedSteps;
        if (rate > bestRate) {
          bestRate = rate;
          bestDay = date;
        }
    }
  }

  // Skin observations: the dated log of the last 7 days when available.
  final windowKeys = {
    for (var offset = 0; offset < 7; offset++)
      todayKey(current.subtract(Duration(days: offset))),
  };
  final observations = dailyLog == null
      ? [if (checkIn.hasInput) checkIn]
      : [
          for (final entry in dailyLog.entries)
            if (windowKeys.contains(entry.key) && entry.value.hasInput)
              entry.value,
        ];

  final concernCounts = <SkinConcern, int>{};
  for (final observation in observations) {
    for (final concern in observation.concerns) {
      concernCounts[concern] = (concernCounts[concern] ?? 0) + 2;
    }
  }
  for (final entry in progressEntries.take(4)) {
    for (final concern in entry.concerns) {
      concernCounts[concern] = (concernCounts[concern] ?? 0) + 1;
    }
  }
  SkinConcern? topConcern;
  for (final entry in concernCounts.entries) {
    if (topConcern == null || entry.value > (concernCounts[topConcern] ?? 0)) {
      topConcern = entry.key;
    }
  }

  final routineHasData = recordedDays > 0;
  final rate = routineHasData ? completed / planned : 0.0;
  // K8.1: a low-rate tip needs the same minimum days as the comment.
  final focus = _weeklyFocus(
    topConcern,
    recordedDays >= minRecordedDaysForWeeklyComment ? rate : null,
    progressEntries,
  );
  final hasData =
      routineHasData || observations.isNotEmpty || progressEntries.isNotEmpty;
  // K8.1: state what was measured; judge a trend only with enough days.
  final measured =
      'Kayıt girdiğin $recordedDays günde $completed/$planned adımı tamamladın.';
  final summary = !hasData
      ? 'Henüz yorum için veri yok. Rutin ekleyip adımları işaretledikçe haftalık özet burada görünür.'
      : !routineHasData
      ? 'Bu hafta rutin işareti yok; tamamlama oranı için veri yok. Cilt günlüğünde ${observations.length} gün kayıt var.'
      : recordedDays < minRecordedDaysForWeeklyComment
      ? '$measured Haftalık yorum için en az $minRecordedDaysForWeeklyComment günlük kayıt gerekir.'
      : rate >= .8
      ? '$measured Mevcut düzeni korumak yeterli görünüyor.'
      : rate >= .45
      ? '$measured Bazı adımlar işaretlenmemiş; sabah ve akşam temel adımları sabitlemek kolaylaştırabilir.'
      : '$measured Hedefi küçültmek kolaylaştırabilir: temizle, nemlendir, gündüz SPF.';

  return WeeklyInsight(
    completionRate: rate,
    streakDays: buildStreakDays(routines, completedSteps, current, lookup),
    bestDayLabel: bestRate > 0 ? shortDate(bestDay) : 'Veri yok',
    mostCommonConcern: topConcern,
    suggestedFocus: focus,
    summary: summary,
    hasData: hasData,
    routineHasData: routineHasData,
    plannedSteps: planned,
    completedSteps: completed,
    recordedRoutineDays: recordedDays,
    noRecordDays: noRecordDays,
    unknownPlanDays: unknownDays,
    observationDays: observations.length,
    dayStats: stats,
  );
}

DateTime nextPeriodStart(PeriodProfile profile, [DateTime? now]) {
  final current = now ?? DateTime.now();
  if (profile.lastStartDate.isEmpty) return current;
  var next = parseDateKey(profile.lastStartDate);
  while (next.isBefore(current)) {
    next = next.add(Duration(days: profile.cycleLength));
  }
  return next;
}

int daysUntil(DateTime date, [DateTime? now]) {
  final current = now ?? DateTime.now();
  return ((date.difference(current).inHours / 24).ceil()).clamp(0, 999);
}

int daysBetween(String startDate, [DateTime? endDate]) {
  final end = endDate ?? DateTime.now();
  return end.difference(parseDateKey(startDate)).inDays.clamp(0, 99999);
}

DateTime addMonths(String dateKey, int months) {
  final date = parseDateKey(dateKey);
  return DateTime(date.year, date.month + months, date.day, 12);
}

String shortDate(DateTime date) {
  const months = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];
  return '${date.day} ${months[date.month - 1]}';
}

/// Neutral status used while cycle tracking is off or no start date was entered.
/// Its phase never triggers the "careful day" rules, and it carries no cycle note.
CycleStatus neutralCycleStatus({required bool trackingEnabled}) => CycleStatus(
  dayOfCycle: 0,
  phase: CyclePhase.follicular,
  phaseLabel: trackingEnabled ? 'Veri yok' : 'Döngü takibi kapalı',
  summary: trackingEnabled
      ? 'Son başlangıç tarihini girince döngü bilgisi burada görünür.'
      : '',
  skinNote: '',
);

CycleStatus buildCycleStatus(PeriodProfile profile, [DateTime? now]) {
  if (profile.lastStartDate.isEmpty) {
    return neutralCycleStatus(trackingEnabled: true);
  }
  final daysSince = daysBetween(profile.lastStartDate, now);
  final dayOfCycle = (daysSince % profile.cycleLength) + 1;
  final ovulationWindow = (profile.cycleLength - 14).clamp(10, 24);

  if (dayOfCycle <= 5) {
    return const CycleStatus(
      dayOfCycle: 1,
      phase: CyclePhase.period,
      phaseLabel: 'Regl fazı',
      summary: 'Enerji daha düşük olabilir; rutini kısa ve yatıştırıcı tut.',
      skinNote:
          'Bariyer hassaslaşabilir. Temizle, nemlendir, gündüz SPF ile kapat.',
    ).withDay(dayOfCycle);
  }

  if (dayOfCycle >= ovulationWindow - 1 && dayOfCycle <= ovulationWindow + 1) {
    return const CycleStatus(
      dayOfCycle: 1,
      phase: CyclePhase.ovulation,
      phaseLabel: 'Ovulasyon çevresi',
      summary: 'Cilt daha parlak hissedebilir ama yağlanma artabilir.',
      skinNote:
          'Hafif dokular ve düzenli SPF iyi gider; yeni aktifleri abartma.',
    ).withDay(dayOfCycle);
  }

  if (dayOfCycle > ovulationWindow + 1) {
    return const CycleStatus(
      dayOfCycle: 1,
      phase: CyclePhase.luteal,
      phaseLabel: 'Luteal faz',
      summary: 'PMS, şişkinlik ve sivilce eğilimi görülebilir.',
      skinNote:
          'Gözenek odağını nazik tut; kurutucu ürünleri üst üste bindirme.',
    ).withDay(dayOfCycle);
  }

  return const CycleStatus(
    dayOfCycle: 1,
    phase: CyclePhase.follicular,
    phaseLabel: 'Foliküler faz',
    summary: 'Cilt daha dengeli hissedebilir; düzen kurmak için iyi dönem.',
    skinNote:
        'Nem, SPF ve sabit rutinle ilerle. Yeni ürün deneyeceksen tek tek ekle.',
  ).withDay(dayOfCycle);
}

RoutineAudit buildRoutineAudit(
  List<Product> products,
  List<Routine> routines,
  DailyCheckIn checkIn,
) {
  // K6: with no products and no routines there is nothing to audit.
  if (products.isEmpty && routines.isEmpty) {
    return const RoutineAudit(
      score: 0,
      title: 'Veri yok',
      summary:
          'Dolabına ürün veya rutin eklediğinde temel adım kontrolü burada görünür.',
      strengths: [],
      gaps: [],
      cautions: [],
    );
  }
  final categories = products.map((product) => product.category).toSet();
  final routineCategories = <ProductCategory>{};
  final strengths = <String>[];
  final gaps = <String>[];
  final cautions = <String>[];

  for (final routine in routines) {
    final strongActivesInRoutine = <String>[];
    for (final step in routine.steps) {
      final product = products
          .where((item) => item.id == step.productId)
          .firstOrNull;
      if (product != null) {
        routineCategories.add(product.category);
        final activeText = '${product.name} ${product.active}'.toLowerCase();
        if (_isStrongActive(activeText)) {
          strongActivesInRoutine.add(product.name);
        }
      }
    }
    if (strongActivesInRoutine.length > 1) {
      cautions.add(
        '${routine.title} içinde birden fazla güçlü aktif aynı rutinde görünüyor. Bu adımları farklı gecelere böl.',
      );
    }
  }

  categories.contains(ProductCategory.cleanser)
      ? strengths.add('Dolabında temel temizleyici var.')
      : gaps.add('Dolabında temizleyici kayıtlı değil.');
  categories.contains(ProductCategory.moisturizer)
      ? strengths.add('Nemlendirici adımı bariyer için hazır.')
      : gaps.add('Dolabında nemlendirici kayıtlı değil.');
  categories.contains(ProductCategory.spf)
      ? strengths.add('SPF dolapta olduğu için gündüz rutini daha güçlü.')
      : gaps.add('Dolabında SPF kategorisinde ürün kayıtlı değil.');

  if (!routines.any((routine) => routine.time == RoutineTime.morning)) {
    gaps.add('Sabah rutini oluşturulmamış.');
  }
  if (!routines.any((routine) => routine.time == RoutineTime.night)) {
    gaps.add('Akşam rutini oluşturulmamış.');
  }
  if (categories.contains(ProductCategory.spf) &&
      !routineCategories.contains(ProductCategory.spf)) {
    gaps.add('SPF dolapta var ama rutin adımına bağlanmamış.');
  }
  if (categories.contains(ProductCategory.exfoliant) &&
      categories.contains(ProductCategory.serum)) {
    cautions.add(
      'Peeling ve serum aynı akşamda üst üste geliyorsa sıklığı azalt.',
    );
  }
  if (checkIn.concerns.contains(SkinConcern.hassasiyet) &&
      (categories.contains(ProductCategory.exfoliant) ||
          _hasActiveKeyword(products, [
            'retinol',
            'glycolic',
            'lactic',
            'salicylic',
          ]))) {
    cautions.add(
      'Hassasiyet günlerinde retinol/asit/peeling ürünlerini kısa rutinden ayır.',
    );
  }
  if (checkIn.periodFlow != PeriodFlow.none) {
    cautions.add(
      'Regl günlerinde yeni ürün denemek yerine tanıdık ürünlerle kal.',
    );
  }

  final score =
      (92 - gaps.length * 12 - cautions.length * 7 + strengths.length * 4)
          .clamp(42, 96);
  // The score is kept for V2 compatibility; V1 shows only the rule results below.
  return RoutineAudit(
    score: score,
    title: gaps.isNotEmpty
        ? 'Eksik temel adım: ${gaps.length}'
        : cautions.isNotEmpty
        ? 'Dikkat notu: ${cautions.length}'
        : 'Temel adımlar yerinde',
    summary:
        'Kontrol edilenler: temizleyici, nemlendirici ve SPF kategorisi; sabah ve akşam rutini; aynı rutinde güçlü aktifler; bugünkü hassasiyet ve regl kaydı.',
    strengths: strengths.take(4).toList(),
    gaps: gaps.take(4).toList(),
    cautions: cautions.take(4).toList(),
  );
}

DailyCoachBrief buildDailyCoachBrief({
  required RoutineAudit audit,
  required DailyCheckIn checkIn,
  required CycleStatus cycleStatus,
  required WeeklyInsight weeklyInsight,
}) {
  final actionSteps = <String>[];
  if (!weeklyInsight.hasData && cycleStatus.dayOfCycle == 0) {
    // Nothing entered yet: do not present an analysis or a risk warning.
    return const DailyCoachBrief(
      title: 'Henüz bilgi yok',
      primaryAction:
          'Luma bugün için bir değerlendirme yapamıyor; önce kendi ürünlerini ve rutinini ekleyebilirsin.',
      actionSteps: [
        'Kendi ürününü ekle.',
        'Bir rutin oluştur.',
        'İstersen bugünkü cilt kaydını doldur.',
      ],
      badgeLabel: 'Veri yok',
      riskLevel: DailyRiskLevel.steady,
      supportingNote:
          'Bu ekran yalnızca senin girdiğin bilgilere göre doldurulur.',
    );
  }
  // K8.1: sensitivity (entered sensitivity or redness) and tightness/dryness
  // are separate signals, and low sleep or a low score is not "sensitive".
  final enteredSensitivity =
      checkIn.concerns.contains(SkinConcern.hassasiyet) ||
      (checkIn.skinFeelingChosen && checkIn.skinFeeling == SkinFeeling.kizarik);
  final enteredTightness =
      checkIn.skinFeelingChosen && checkIn.skinFeeling == SkinFeeling.gergin;
  final cycleSensitivity =
      (checkIn.periodFlowChosen && checkIn.periodFlow != PeriodFlow.none) ||
      cycleStatus.phase == CyclePhase.period;
  final isSensitiveDay = enteredSensitivity || cycleSensitivity;
  final lowScore = checkIn.skinScore > 0 && checkIn.skinScore <= 2;
  final shortSleep = checkIn.sleepHours > 0 && checkIn.sleepHours < 6;
  final lowRecovery = lowScore || shortSleep;

  if (isSensitiveDay ||
      enteredTightness ||
      lowRecovery ||
      audit.cautions.isNotEmpty) {
    actionSteps.addAll([
      'Rutini sade tut: temizle, nemlendir, gündüz SPF ile kapat.',
      'Bu gece yeni aktif/asit/retinol başlatma.',
      'Cilt tepkisini not al; yarın aynı ürünleri koru.',
    ]);
    return DailyCoachBrief(
      title: isSensitiveDay || enteredTightness
          ? 'Bugün bariyer modu'
          : 'Bugün sade rutin günü',
      primaryAction: enteredSensitivity
          ? 'Bugün hassasiyet veya kızarıklık girdin; sade ve yatıştırıcı bir rutin iyi olabilir.'
          : enteredTightness
          ? 'Bugün cildini gergin olarak işaretledin; nemlendirmeyi öne alan sade bir rutin iyi bir seçenek.'
          : shortSleep && lowScore
          ? 'Bugün uykunu 6 saatin altında ve cilt puanını düşük girdin; yeni ürün denemek yerine bildiğin sade rutine kalmak iyi olabilir.'
          : shortSleep
          ? 'Bugün uykunu 6 saatin altında girdin; yeni ürün denemek yerine bildiğin sade rutine kalmak iyi olabilir.'
          : lowScore
          ? 'Bugün cilt puanını düşük girdin; yeni ürün denemek yerine bildiğin sade rutine kalmak iyi olabilir.'
          : audit.cautions.isNotEmpty && !cycleSensitivity
          ? 'Dolabındaki bazı ürünler için dikkat notu var; sade bir rutin iyi bir seçenek olabilir.'
          : 'Regl günlerinde cilt bazen daha hassas olabilir; sade ve yatıştırıcı bir rutin iyi bir seçenek.',
      actionSteps: actionSteps,
      badgeLabel: 'Dikkatli gün',
      riskLevel: DailyRiskLevel.careful,
      supportingNote: cycleStatus.skinNote,
    );
  }

  // K8.1: a low weekly rate counts only with enough recorded days, and the
  // message names which reason applied.
  final lowWeeklyRate =
      weeklyInsight.routineHasData &&
      weeklyInsight.recordedRoutineDays >= minRecordedDaysForWeeklyComment &&
      weeklyInsight.completionRate < .55;
  if (audit.gaps.isNotEmpty || lowWeeklyRate) {
    actionSteps.addAll([
      audit.gaps.isNotEmpty
          ? audit.gaps.first
          : 'Bugün sadece en temel adımları bitir.',
      'Sabah/akşam checklistte en az 2 adımı tamamla.',
      'Yeni ürün yerine mevcut ürünleri rutine bağla.',
    ]);
    return DailyCoachBrief(
      title: 'Bugün düzen kurma günü',
      primaryAction: audit.gaps.isNotEmpty
          ? 'Rutininde eksik bir temel adım var; yeni ürün eklemek yerine onu sabitlemek iyi olabilir.'
          : 'Kayıtlı günlerde adımların yarısından azı işaretlenmiş; rutini büyütmek yerine temel adımları sabitlemek iyi olabilir.',
      actionSteps: actionSteps,
      badgeLabel: 'Odak günü',
      riskLevel: DailyRiskLevel.focused,
      supportingNote: weeklyInsight.suggestedFocus,
    );
  }

  actionSteps.addAll([
    'Mevcut rutini değiştirmeden tamamla.',
    'SPF adımını atlama; dışarıdaysan tazele.',
    'Bugünkü cilt kaydına kısa bir not ekle.',
  ]);
  return DailyCoachBrief(
    title: 'Bugün koruma ve süreklilik',
    primaryAction:
        'Rutin temelin iyi görünüyor; en büyük kazanç ürünü artırmak değil düzeni korumak.',
    actionSteps: actionSteps,
    badgeLabel: 'Dengeli gün',
    riskLevel: DailyRiskLevel.steady,
    supportingNote: weeklyInsight.summary,
  );
}

WeeklyFocusPlan buildWeeklyFocusPlan({
  required RoutineAudit audit,
  required DailyCheckIn checkIn,
  required WeeklyInsight weeklyInsight,
  required List<SkinProgressEntry> progressEntries,
}) {
  // K8.1: dryness alone gets its own plan below; it is not sensitivity.
  final drynessOnly =
      checkIn.concerns.contains(SkinConcern.kuruluk) &&
      !checkIn.concerns.contains(SkinConcern.hassasiyet);
  final sensitiveWeek =
      checkIn.concerns.contains(SkinConcern.hassasiyet) ||
      (checkIn.periodFlowChosen && checkIn.periodFlow != PeriodFlow.none) ||
      (checkIn.skinScore > 0 && checkIn.skinScore <= 2) ||
      audit.cautions.isNotEmpty;

  if (!weeklyInsight.hasData && !checkIn.hasInput) {
    return const WeeklyFocusPlan(
      title: 'Haftalık odak için veri yok',
      summary:
          'Ürün ve rutin ekleyip birkaç gün cilt kaydı girdikten sonra haftalık odak burada görünür.',
      focusLabel: 'Veri yok',
      targetLabel: 'Hedef henüz belirlenmedi',
      targetCompletionRate: 0,
      actions: [
        'Kendi ürününü ekle ve bir rutin oluştur.',
        'Bugün yüzün nasıl? bölümüne ilk cilt kaydını gir.',
      ],
      checkpointLabel: 'Bu bölüm, girdiğin bilgilere göre oluşur.',
    );
  }

  if (sensitiveWeek) {
    return const WeeklyFocusPlan(
      title: 'Bariyer haftası',
      summary:
          'Bu hafta amaç cildi zorlamadan sakinleştirmek. Yeni aktif eklemek yerine rutini kısalt.',
      focusLabel: '3 sakin gece',
      targetLabel: 'Hedef: 3 gün sade akşam rutini',
      targetCompletionRate: .65,
      actions: [
        'Peeling, retinol ve güçlü asit gibi aktif ürünleri üst üste kullanma.',
        'Akşamları yalnız temizleyici ve nemlendiriciyle kısa bir rutin yap.',
        'Kızarıklık veya yanma varsa not al ve ürünü tekrar etmeden önce bekle.',
      ],
      checkpointLabel:
          'Pazar günü hassasiyet ve kızarıklık notlarını karşılaştır.',
    );
  }

  if (drynessOnly) {
    return const WeeklyFocusPlan(
      title: 'Nem haftası',
      summary:
          'Bu hafta kuruluk girdin. Amaç nemi korumak; yeni ürün eklemeden rutini sabit tut.',
      focusLabel: 'Akşam nemlendirme',
      targetLabel: 'Hedef: 5 gün akşam nemlendirici adımı',
      targetCompletionRate: .7,
      actions: [
        'Nemlendiriciyi temizlemeden hemen sonra, cilt hafif nemliyken uygula.',
        'Kuruluk sürerken peeling ve güçlü asitleri sık kullanma.',
        'Gerginlik veya pul pul dökülme olursa günlüğe not al.',
      ],
      checkpointLabel: 'Pazar günü kuruluk notlarını karşılaştır.',
    );
  }

  if ((weeklyInsight.routineHasData && weeklyInsight.completionRate < .6) ||
      audit.gaps.isNotEmpty) {
    return WeeklyFocusPlan(
      title: 'Tutarlılık haftası',
      summary:
          'Rutin etkisini görmek için bu hafta ürün artırmadan düzeni sabitle.',
      focusLabel: '5 gün takip',
      targetLabel: 'Hedef: haftanın 5 günü checklist tamamla',
      targetCompletionRate: .72,
      actions: [
        audit.gaps.isNotEmpty
            ? audit.gaps.first
            : 'Sabah/akşam en az iki temel adımı tamamla.',
        'SPF adımını sabah rutininin son adımı yap.',
        'Her akşam cilt kaydına kısa bir not ekle.',
      ],
      checkpointLabel: 'Hafta sonunda seri ve tamamlanma oranına bak.',
    );
  }

  return WeeklyFocusPlan(
    title: 'Işıltı koruma haftası',
    summary:
        'Temel düzen iyi. Bu hafta cildi yormadan koruma, nem ve ışıldama sinyalini izle.',
    focusLabel: 'Dengeli rutin',
    targetLabel: 'Hedef: yeni ürün eklemeden düzeni koru',
    targetCompletionRate: .8,
    actions: [
      'Mevcut ürünleri değiştirmeden 7 gün gözlemle.',
      'SPF ve nem adımlarını atlama.',
      'Haftalık notta en iyi cilt gününü işaretle.',
    ],
    checkpointLabel: weeklyInsight.summary,
  );
}

String buildDiaryInsight(DailyCheckIn checkIn) {
  final scoreText = checkIn.skinScore == 0
      ? 'cilt skoru girilmemiş bir gün'
      : checkIn.skinScore >= 4
      ? 'iyi bir cilt günü'
      : checkIn.skinScore == 3
      ? 'orta dengede bir gün'
      : 'daha hassas bir gün';
  if (checkIn.sleepHours > 0 && checkIn.sleepHours < 6) {
    return 'Bugün $scoreText. Uyku düşük olduğu için ciltte matlık veya hassasiyet artabilir. Odak: nem + kısa rutin.';
  }
  if (checkIn.waterGlasses > 0 && checkIn.waterGlasses < 4) {
    return 'Bugün $scoreText. Su takibi düşük; kuruluk hissi varsa nemlendiriciyi hafif nemli cilde uygula.';
  }
  if (checkIn.concerns.isNotEmpty) {
    final concerns = checkIn.concerns
        .map((concern) => concernLabels[concern])
        .join(', ');
    return 'Bugün $scoreText. Odak notların: $concerns. Rutini bu sorunları sakin takip edecek kadar sade tut.';
  }
  return 'Bugün $scoreText. Belirgin sorun yoksa rutini değiştirmeden düzeni korumak en iyi sinyal.';
}

AiResponse buildLocalAiAdvisorPlan({
  required RoutineAudit audit,
  required DailyCheckIn checkIn,
  required CycleStatus cycleStatus,
  required List<Product> products,
  required String question,
  required List<ChatMessage> chatHistory,
}) {
  final categories = products.map((product) => product.category).toSet();
  final questionConcerns = _inferConcerns(question.toLowerCase());

  final concerns = questionConcerns.isNotEmpty
      ? questionConcerns
      : checkIn.concerns.toSet();

  final morning = [
    categories.contains(ProductCategory.cleanser)
        ? 'Dolabındaki nazik temizleyiciyle kısa bir temizlik yap.'
        : 'Sabahı su veya çok nazik bir temizleyiciyle sade başlat.',
    concerns.contains(SkinConcern.hassasiyet) ||
            concerns.contains(SkinConcern.kuruluk)
        ? 'Tedavi adımını sabah hafif tut; nem ve bariyer desteğini öne al.'
        : 'Cilt sakinse sabah tedavi yerine düzen ve SPF daha değerli.',
    categories.contains(ProductCategory.moisturizer)
        ? 'Nemlendiriciyi ince tabaka uygula; gerginlik varsa ikinci ince kat ekle.'
        : 'Dolabında nemlendirici kayıtlı değil; sabah rutinine güçlü aktif ekleme.',
    categories.contains(ProductCategory.spf)
        ? 'SPF adımını son adım yap; güne çıkıyorsan gün içinde tazele.'
        : 'Dolabında SPF kategorisinde ürün kayıtlı değil; gündüz güneş koruması temel adımdır.',
  ];
  final evening = [
    categories.contains(ProductCategory.cleanser)
        ? 'Akşam temizliğini 45-60 saniyeyi geçirmeden yap.'
        : 'Dolabında temizleyici kayıtlı değil; akşam yüzünü ılık suyla nazikçe temizle.',
    cycleStatus.phase == CyclePhase.period ||
            checkIn.skinFeeling == SkinFeeling.kizarik
        ? 'Bu akşam aktifleri azalt; bariyer ve nem odaklı kısa rutin yap.'
        : concerns.contains(SkinConcern.siyahNokta) &&
              categories.contains(ProductCategory.exfoliant)
        ? 'Peeling/BHA adımını haftada 1-2 geceyle sınırla; aynı gece retinol ekleme.'
        : 'Cilt dengeliyse serum adımını düşük sıklıkta koru ve rutini değiştirme.',
    categories.contains(ProductCategory.moisturizer)
        ? 'Nemlendiriciyle bariyeri kapat; aktif kullandıysan ekstra ürün ekleme.'
        : 'Dolabında nemlendirici kayıtlı değil; akşam rutinini kısa tut.',
  ];
  // K6: product suggestions belong to the shopping layer, which is off in V1.
  final suggested = AppEdition.shoppingFeaturesEnabled
      ? _pickSuggestedProducts(products, concerns, audit, categories)
      : const <CatalogProduct>[];

  final plan = AiAdvisorPlan(
    title: concerns.isNotEmpty
        ? '${concernLabels[concerns.first]} odaklı Luma planı'
        : 'Dolabına göre kişisel plan',
    // No statistical confidence exists for a rule-based plan; the value is not displayed.
    confidence: 0,
    context: _planContextSentence(checkIn, cycleStatus),
    morningProtocol: morning,
    eveningProtocol: evening,
    avoidTonight: [
      'Yeni bir ürünü aynı gün birden fazla aktif ürünle birlikte başlatma.',
      if (categories.contains(ProductCategory.exfoliant) ||
          question.toLowerCase().contains('asit'))
        'AHA/BHA/peeling ile retinolü aynı akşam üst üste kullanma.',
      if (checkIn.periodFlow != PeriodFlow.none)
        'Regl günlerinde rutini büyütme; cilt tepkisini not alıp sakin ilerle.',
    ],
    shoppingStrategy: suggested.isEmpty
        ? ''
        : '${suggested.first.brand} ${suggested.first.name}: ${categoryLabels[suggested.first.category]} adımını güçlendirmek için mantıklı seçenek.',
    suggestedProductIds: suggested.map((product) => product.id).toList(),
    weeklyMission: audit.gaps.isNotEmpty
        ? 'Bu hafta hedef: denetimdeki eksik temel adımları rutinine bağla (${audit.gaps.length} madde).'
        : 'Bu hafta hedef: yeni ürün eklemeden mevcut rutini sürdürmek.',
    isFallback: true,
  );

  final message = questionConcerns.isNotEmpty
      ? 'Sorundaki anahtar sözcüğe göre planı ${concernLabels[concerns.first]} odağıyla yeniden düzenledim.'
      : (question.trim().isEmpty
            ? 'Planı bugünkü cilt kaydına göre yerel kurallarla hazırladım.'
            : 'Sorunda tanıdığım bir anahtar sözcük yok; planı bugünkü cilt durumuna göre hazırladım.');

  return AiResponse(
    message: message,
    requiresPlanUpdate: true, // Fallback logic currently always returns a plan.
    plan: plan,
  );
}

List<CatalogProduct> resolveAdvisorProducts(List<String> productIds) {
  final ids = productIds.toSet();
  return bundledSampleProducts
      .where((product) => ids.contains(product.id))
      .toList();
}

List<CatalogProduct> resolveAdvisorProductsForShopping(
  List<String> productIds, {
  required List<Product> ownedProducts,
  required List<Routine> routines,
  required DailyCheckIn checkIn,
  required CycleStatus cycleStatus,
}) {
  final resolved = resolveAdvisorProducts(productIds);
  return [...resolved]..sort((a, b) {
    final aInsight = buildProductCompatibilityInsight(
      product: a,
      ownedProducts: ownedProducts,
      routines: routines,
      checkIn: checkIn,
      cycleStatus: cycleStatus,
    );
    final bInsight = buildProductCompatibilityInsight(
      product: b,
      ownedProducts: ownedProducts,
      routines: routines,
      checkIn: checkIn,
      cycleStatus: cycleStatus,
    );
    final priority = _purchasePriorityWeight(
      aInsight.purchasePriority,
    ).compareTo(_purchasePriorityWeight(bInsight.purchasePriority));
    if (priority != 0) return priority;
    final linkRank = (b.hasPurchaseLinks ? 1 : 0).compareTo(
      a.hasPurchaseLinks ? 1 : 0,
    );
    if (linkRank != 0) return linkRank;
    return a.rank.compareTo(b.rank);
  });
}

List<CatalogProduct> recommendedAlternativesForProduct({
  required CatalogProduct product,
  required List<CatalogProduct> catalog,
  required List<Product> ownedProducts,
  required DailyCheckIn checkIn,
  required CycleStatus cycleStatus,
  int limit = 3,
}) {
  final ownedIds = ownedProducts
      .map((item) => item.catalogId)
      .whereType<String>()
      .toSet();
  final candidates = catalog.where((candidate) {
    if (candidate.id == product.id || ownedIds.contains(candidate.id)) {
      return false;
    }
    final sameCategory = candidate.category == product.category;
    final sameConcern =
        candidate.concerns.any(product.concerns.contains) ||
        candidate.concerns.any(checkIn.concerns.contains);
    return sameCategory || sameConcern;
  }).toList();

  candidates.sort((a, b) {
    final aInsight = buildProductCompatibilityInsight(
      product: a,
      ownedProducts: ownedProducts,
      routines: const [],
      checkIn: checkIn,
      cycleStatus: cycleStatus,
    );
    final bInsight = buildProductCompatibilityInsight(
      product: b,
      ownedProducts: ownedProducts,
      routines: const [],
      checkIn: checkIn,
      cycleStatus: cycleStatus,
    );
    final cautionRank =
        (aInsight.purchasePriority == PurchasePriority.caution ? 1 : 0)
            .compareTo(
              bInsight.purchasePriority == PurchasePriority.caution ? 1 : 0,
            );
    if (cautionRank != 0) return cautionRank;
    final linkRank = (b.hasPurchaseLinks ? 1 : 0).compareTo(
      a.hasPurchaseLinks ? 1 : 0,
    );
    if (linkRank != 0) return linkRank;
    final scoreRank = bInsight.score.compareTo(aInsight.score);
    if (scoreRank != 0) return scoreRank;
    return a.rank.compareTo(b.rank);
  });

  return candidates.take(limit).toList();
}

String purchaseLinkFallbackCopy(CatalogProduct product) {
  return '${product.brand} ${product.name} için satın alma bağlantısı yok. Ürünü dolabına veya istek listene ekleyip rutin uyumunu takip edebilirsin.';
}

List<({ProductCategory category, String label, bool isCovered})>
categoryCoverage(List<Product> products) {
  final categories = products.map((product) => product.category).toSet();
  const core = [
    ProductCategory.cleanser,
    ProductCategory.moisturizer,
    ProductCategory.spf,
    ProductCategory.serum,
  ];
  return core
      .map(
        (category) => (
          category: category,
          label: categoryLabels[category]!,
          isCovered: categories.contains(category),
        ),
      )
      .toList();
}

ShoppingReadiness buildShoppingReadiness(List<Product> products) {
  final categories = products.map((product) => product.category).toSet();
  final priority = <ProductCategory>[
    if (!categories.contains(ProductCategory.spf)) ProductCategory.spf,
    if (!categories.contains(ProductCategory.cleanser))
      ProductCategory.cleanser,
    if (!categories.contains(ProductCategory.moisturizer))
      ProductCategory.moisturizer,
  ];
  final skip = <ProductCategory>[
    if (categories.contains(ProductCategory.serum)) ProductCategory.serum,
    if (categories.contains(ProductCategory.exfoliant))
      ProductCategory.exfoliant,
    if (categories.contains(ProductCategory.mask)) ProductCategory.mask,
  ];
  if (priority.isNotEmpty) {
    return ShoppingReadiness(
      title: 'Alışveriş önceliği net',
      summary:
          'Önce temel eksikleri tamamla; aktif/maske gibi keyfi ürünleri sonraya bırak.',
      priorityCategories: priority,
      skipCategories: skip,
      isReadyToBuy: true,
    );
  }
  return ShoppingReadiness(
    title: 'Alışveriş şart değil',
    summary:
        'Temel dolap hazır görünüyor. Bu hafta satın almak yerine ürünleri bitirme ve rutin düzeni daha değerli.',
    priorityCategories: const [],
    skipCategories: skip,
    isReadyToBuy: false,
  );
}

DataVaultSummary buildDataVaultSummary({
  required List<Product> products,
  required List<Routine> routines,
  required List<SkinProgressEntry> progressEntries,
  required Map<String, bool> completedSteps,
  required Set<String> wishlistIds,
  required List<ChatMessage> chatMessages,
}) {
  final completedCount = completedSteps.values.where((value) => value).length;
  final sections = <DataVaultSection>[
    DataVaultSection(
      label: 'Ürünler',
      count: products.length,
      description:
          'Dolabına eklediğin ürünler, PAO, favori ve bitmek üzere bilgileri.',
    ),
    DataVaultSection(
      label: 'Rutinler',
      count: routines.length,
      description: 'Sabah/akşam planların, adımlar ve bağlı ürünler.',
    ),
    // K8.1: V1 cannot add photo entries; the row shows only when older
    // entries exist, so they can still be seen and deleted.
    if (AppEdition.progressPhotosEnabled || progressEntries.isNotEmpty)
      DataVaultSection(
        label: 'Fotoğraflı ilerleme',
        count: progressEntries.length,
        description:
            'Cihazında saklanan fotoğraf yolları, skor, not ve dönem fazı.',
      ),
    DataVaultSection(
      label: 'Tamamlanan adımlar',
      count: completedCount,
      description:
          'Günlük checklist geçmişinde tamamlandı olarak işaretlenen adımlar.',
    ),
    // K8.1: coach questions cannot be written in V1; name them only if old
    // ones are stored.
    if (AppEdition.freeTextCoachEnabled || chatMessages.isNotEmpty)
      DataVaultSection(
        label: 'İstek listesi ve Koç geçmişi',
        count: wishlistIds.length + chatMessages.length,
        description:
            'İstek listene eklediğin ürünler ve önceki sürümde Luma Koç’a yazdığın sorular.',
      )
    else
      DataVaultSection(
        label: 'İstek listesi',
        count: wishlistIds.length,
        description: 'İstek listene eklediğin ürünler.',
      ),
  ];
  final hasPhotos = progressEntries.isNotEmpty;
  final total = sections.fold<int>(0, (sum, section) => sum + section.count);

  return DataVaultSummary(
    title: 'Luma veri kasası',
    summary: total == 0
        ? 'Henüz cihazda kişisel bakım kaydı yok.'
        : '$total yerel kayıt cihazında tutuluyor.',
    totalRecords: total,
    sections: sections,
    privacyNote: hasPhotos
        ? 'Kayıtların bu cihazda şifreli tutulur; fotoğraflar uygulamanın özel klasöründe saklanır. Hiçbiri buluta yüklenmez veya cihaz yedeklerine eklenmez.'
        : 'Kayıtların bu cihazda şifreli tutulur. Hiçbiri buluta yüklenmez veya cihaz yedeklerine eklenmez.',
  );
}

ReleaseReadinessReport buildReleaseReadinessReport({
  required UserProfile profile,
  required List<Product> products,
  required List<Routine> routines,
  required ReminderSettings reminderSettings,
  required bool hasLegalCopy,
  required bool hasMedicalDisclaimer,
  required bool hasAffiliateDisclosure,
  required bool aiFallbackAvailable,
}) {
  final categories = products.map((product) => product.category).toSet();
  final hasCoreCoverage =
      categories.contains(ProductCategory.cleanser) &&
      categories.contains(ProductCategory.moisturizer) &&
      categories.contains(ProductCategory.spf);
  final hasCoreRoutine = routines.any((routine) => routine.steps.length >= 2);
  final hasPurchaseLinks = bundledSampleProducts.any(
    (product) => product.hasPurchaseLinks,
  );
  final items = <ReleaseReadinessItem>[
    ReleaseReadinessItem(
      title: 'Onboarding ve profil',
      detail: profile.onboardingCompleted
          ? 'Cilt tipi, hedefler ve hassasiyet seviyesi hazır.'
          : 'İlk açılış profil akışı tamamlanmalı.',
      status: profile.onboardingCompleted
          ? ReadinessStatus.pass
          : ReadinessStatus.blocker,
    ),
    ReleaseReadinessItem(
      title: 'Temel dolap kapsaması',
      detail: hasCoreCoverage
          ? 'Temizleyici, nemlendirici ve SPF akışı temsil ediliyor.'
          : 'Demo/kullanıcı başlangıcı için temel kategori kapsaması eksik.',
      status: hasCoreCoverage ? ReadinessStatus.pass : ReadinessStatus.warning,
    ),
    ReleaseReadinessItem(
      title: 'Düzenlenebilir rutin',
      detail: hasCoreRoutine
          ? 'Kullanıcı rutin oluşturup düzenleyebilir.'
          : 'En az bir gerçekçi rutin şablonu veya kullanıcı rutini gerekli.',
      status: hasCoreRoutine ? ReadinessStatus.pass : ReadinessStatus.blocker,
    ),
    ReleaseReadinessItem(
      title: 'Hatırlatma sistemi',
      detail: reminderSettings.isEnabled
          ? 'Yerel sabah/akşam hatırlatma akışı açık.'
          : 'Bildirimler opsiyonel; ayarlardan açılabilir.',
      status: reminderSettings.isEnabled
          ? ReadinessStatus.pass
          : ReadinessStatus.warning,
    ),
    ReleaseReadinessItem(
      title: 'Yerel plan',
      detail: aiFallbackAvailable
          ? 'Plan yerel kural motoruyla cihaz içinde üretilir.'
          : 'Plan üretilemezse güvenli yerel plan gösterilmeli.',
      status: aiFallbackAvailable
          ? ReadinessStatus.pass
          : ReadinessStatus.blocker,
    ),
    ReleaseReadinessItem(
      title: 'Yasal ve medikal açıklamalar',
      detail: hasLegalCopy && hasMedicalDisclaimer
          ? 'Gizlilik, kullanım ve tıbbi tavsiye değildir metni hazır.'
          : 'Mağaza öncesi gizlilik ve medikal uyarı metinleri tamamlanmalı.',
      status: hasLegalCopy && hasMedicalDisclaimer
          ? ReadinessStatus.pass
          : ReadinessStatus.blocker,
    ),
    ReleaseReadinessItem(
      title: 'Affiliate şeffaflığı',
      detail: hasAffiliateDisclosure && hasPurchaseLinks
          ? 'Satın alma yönlendirmeleri affiliate açıklamasıyla gösteriliyor.'
          : 'Ürün linklerinde şeffaf kaynak/komisyon açıklaması gerekli.',
      status: hasAffiliateDisclosure && hasPurchaseLinks
          ? ReadinessStatus.pass
          : ReadinessStatus.warning,
    ),
  ];
  final weighted = items.fold<int>(0, (score, item) {
    return score +
        switch (item.status) {
          ReadinessStatus.pass => 100,
          ReadinessStatus.warning => 55,
          ReadinessStatus.blocker => 0,
        };
  });
  final percent = (weighted / items.length).round().clamp(0, 100);
  final blockerCount = items
      .where((item) => item.status == ReadinessStatus.blocker)
      .length;

  return ReleaseReadinessReport(
    title: blockerCount == 0 ? 'Yayına yaklaşan MVP' : 'Yayın öncesi eksikler',
    summary: blockerCount == 0
        ? 'Kritik akışlar hazır; kalan işler daha çok polish ve mağaza metni.'
        : '$blockerCount kritik madde tamamlanmadan mağaza yayınına geçme.',
    percent: percent,
    items: items,
  );
}

StoreLaunchKit buildStoreLaunchKit(ReleaseReadinessReport readiness) {
  final checklist = <ReleaseReadinessItem>[
    ...readiness.items,
    const ReleaseReadinessItem(
      title: 'Uygulama ikon ve splash',
      detail:
          'Mağaza öncesi ikon, splash ve ekran görüntüleri aynı soft-premium marka diliyle export edilmeli.',
      status: ReadinessStatus.warning,
    ),
    const ReleaseReadinessItem(
      title: 'Gizlilik web linki',
      detail:
          'Mağaza formu için gizlilik politikası herkese açık bir URL olarak yayınlanmalı.',
      status: ReadinessStatus.warning,
    ),
  ];

  const draft = StoreListingDraft(
    appName: 'Luma',
    subtitle: 'Cilt bakım rutini ve dolap koçu',
    shortDescription:
        'Ürün dolabını kur, rutinini takip et, cilt günlerini akıllı notlarla izle.',
    promotionalText:
        'Luma, günlük bakımını sadeleştirir: dolap, rutin, döngü ve ilerleme tek yerde.',
    keywords: [
      'cilt bakımı',
      'skincare',
      'rutin takip',
      'cilt günlüğü',
      'regl takibi',
      'ürün dolabı',
      'güzellik',
      'spf',
      'akne',
      'hassas cilt',
    ],
    fullDescription:
        'Luma kişisel cilt bakım ajandandır. Elindeki ürünleri dijital dolabına ekleyebilir, sabah ve akşam rutinlerini takip edebilir, haftalık odak planı alabilir ve fotoğraflı ilerleme notlarıyla cildinin değişimini daha düzenli gözlemleyebilirsin.\n\n'
        'Neler yapabilirsin?\n'
        '- Ürün dolabını oluştur ve favori/bitmek üzere ürünlerini takip et.\n'
        '- Sabah ve akşam rutinlerini checklist olarak tamamla.\n'
        '- Cilt durumunu, mood ve döngü fazını günlük olarak kaydet.\n'
        '- Haftalık odak planı ve yerel Luma önerileriyle rutini sadeleştir.\n'
        '- Fotoğraflı ilerleme kayıtlarıyla aynı ışıkta haftalık karşılaştırma yap.\n'
        '- Ürün detaylarında aktif içerik, kullanım zamanı ve satın alma önceliğini gör.\n\n'
        'Luma tıbbi tavsiye, tanı veya tedavi sunmaz. Öneriler kişisel bakım düzeni ve ürün takibi içindir; ciddi veya kalıcı cilt sorunlarında dermatoloğa danışılmalıdır.',
    screenshotCaptions: [
      'Bugünün bakım koçu: rutin, cilt durumu ve haftalık odak',
      'Kendi ürün dolabını oluştur ve eksik kategorileri gör',
      'Ürün detaylarında aktif içerik ve Luma skoru',
      'Rutinlerini şablondan başlat, sırala ve düzenle',
      'Fotoğraflı ilerleme ve haftalık cilt notları',
    ],
    privacyPolicyDraft:
        'Bu MVP’de ürün dolabı, rutinler, check-in, döngü ve ilerleme kayıtları cihaz içinde tutulur. Fotoğraflar buluta yüklenmez. Harici yapay zekâ servisi kullanılmaz; mağaza yayını öncesi gerçek gizlilik politikası web URL’si hazırlanmalıdır.',
    supportNote:
        'Destek e-postası, gizlilik politikası URL’si ve gerçek affiliate açıklaması mağaza yayını öncesi netleştirilmelidir.',
  );

  final blockerCount = checklist
      .where((item) => item.status == ReadinessStatus.blocker)
      .length;
  return StoreLaunchKit(
    title: blockerCount == 0
        ? 'Mağaza paketi hazırlaşıyor'
        : 'Mağaza öncesi eksikler',
    summary: blockerCount == 0
        ? 'Listeleme metinleri hazır; ikon, ekran görüntüsü ve web linkleri son adım.'
        : '$blockerCount kritik madde çözülmeden mağaza başvurusu yapılmamalı.',
    draft: draft,
    checklist: checklist,
  );
}

ProgressTrendInsight buildProgressTrendInsight(
  List<SkinProgressEntry> progressEntries,
  WeeklyInsight weeklyInsight,
) {
  // K6: a trend needs enough scored records; one or two points are not a trend, and a
  // score of 0 means "not entered". The output describes the numbers, it does not judge.
  final scored = progressEntries
      .where((entry) => entry.skinScore > 0)
      .toList(growable: false);
  final addHint = AppEdition.progressPhotosEnabled
      ? 'Aynı ışıkta düzenli kayıt eklemeye devam et.'
      : 'Bu sürümde yeni ilerleme kaydı eklenemez; mevcut kayıtların yerinde duruyor.';
  if (scored.length < minScoredEntriesForTrend) {
    return ProgressTrendInsight(
      title: 'Trend için yeterli kayıt yok',
      summary:
          'Trend en az $minScoredEntriesForTrend puanlı kayıtla hesaplanır. Şu an ${scored.length} puanlı kayıt var.',
      scoreDelta: 0,
      recommendedAction: addHint,
      confidenceLabel: 'Veri yetersiz',
    );
  }
  final latest = scored.first.skinScore;
  final earlier = scored.skip(1).take(minScoredEntriesForTrend - 1).toList();
  final earlierAverage =
      earlier.fold<int>(0, (sum, entry) => sum + entry.skinScore) /
      earlier.length;
  final delta = (latest - earlierAverage).round();
  final comparison = delta == 0
      ? 'önceki ${earlier.length} kaydın ortalamasıyla aynı'
      : 'önceki ${earlier.length} kaydın ortalamasından ${delta.abs()} puan ${delta > 0 ? 'yüksek' : 'düşük'}';
  return ProgressTrendInsight(
    title: delta > 0
        ? 'Son kayıt daha yüksek'
        : delta < 0
        ? 'Son kayıt daha düşük'
        : 'Belirgin fark yok',
    summary:
        'Son kaydındaki cilt puanı $comparison. Bu yalnız senin girdiğin puanların karşılaştırmasıdır; neden veya teşhis içermez.',
    scoreDelta: delta,
    recommendedAction: delta < 0
        ? 'Rahatsızlık sürerse ya da artarsa bir dermatoloğa danış. $addHint'
        : addHint,
    confidenceLabel: '${scored.length} puanlı kayıt',
  );
}

/// Minimum number of scored progress records before any trend is shown (K6).
const minScoredEntriesForTrend = 4;

ProductCompatibilityInsight buildProductCompatibilityInsight({
  required CatalogProduct product,
  required List<Product> ownedProducts,
  required List<Routine> routines,
  required DailyCheckIn checkIn,
  required CycleStatus cycleStatus,
  String? aiComment,
}) {
  final ownedCategories = ownedProducts.map((item) => item.category).toSet();
  final ownedCatalogIds = ownedProducts
      .map((item) => item.catalogId)
      .whereType<String>()
      .toSet();
  // K6: every line below names the fact it comes from. Unknown category or ingredient
  // data produces no claim, and nothing here is a purchase suggestion or a score.
  // K7: hand-written, unchecked labels (bundled list) are not used for any rule.
  final knownActive = product.hasTrustedActive;
  final activeText = knownActive ? '${product.name} ${product.active}' : '';
  final categoryKnown = product.hasTrustedCategory;
  final categoryLabel = categoryLabels[product.category]!;
  final positives = <String>[];
  final cautions = <String>[];
  final routineNotes = <String>[];

  if (categoryKnown && product.category == ProductCategory.spf) {
    positives.add('Güneş kremi kategorisinde: gündüz rutininin koruma adımı.');
  }
  const barrierTerms = [
    'ceramide',
    'panthenol',
    'centella',
    'cica',
    'glycerin',
  ];
  final barrierHits = knownActive
      ? barrierTerms
            .where((term) => containsIngredientTerm(activeText, term))
            .toList()
      : const <String>[];
  if (barrierHits.isNotEmpty) {
    positives.add(
      'İçerik notunda nem/bariyer bileşeni geçiyor: ${barrierHits.join(', ')}.',
    );
  }
  // K7: concern tags are Luma's keyword reading, not product facts; they are not
  // matched against the user's day.

  final hasStrongActive = knownActive && _isStrongActive(activeText);
  if (!product.labelsFromSource) {
    cautions.add(
      'Kategori ve içerik notu doğrulanmamış; Luma bunlarla uyum veya güvenlik yorumu yapmaz. Ambalajdaki içindekiler listesine bak.',
    );
  } else if (!knownActive) {
    cautions.add(
      'İçerik bilgisi yok; Luma bu ürünün içeriği hakkında yorum yapmaz. Ambalajdaki içindekiler listesine bak.',
    );
  }
  if (hasStrongActive) {
    cautions.add(
      'İçerik notunda güçlü aktif (retinol, AHA/BHA veya peeling) geçiyor: haftada 1-2 geceyle başla.',
    );
  }
  if (checkIn.concerns.contains(SkinConcern.hassasiyet) && hasStrongActive) {
    cautions.add(
      'Hassasiyet işaretli bir günde bu ürünü bariyer rutiniyle aynı geceye sıkıştırma.',
    );
  }
  if (cycleStatus.phase == CyclePhase.period && hasStrongActive) {
    cautions.add(
      'Regl günlerinde yeni aktif başlatmak yerine cilt tepkisini bekle.',
    );
  }
  if (ownedCatalogIds.contains(product.id)) {
    routineNotes.add('Bu ürün zaten dolabında.');
  }

  if (!product.categoryKnown) {
    routineNotes.add(
      'Kategori bilinmiyor; rutin eşleştirmesi yapılmadı. Dolaba eklerken türünü sen seçersin.',
    );
  } else if (!categoryKnown) {
    routineNotes.add(
      'Kategori doğrulanmamış; dolap ve rutin karşılaştırması yapılmadı.',
    );
  } else {
    if (!ownedCategories.contains(product.category)) {
      routineNotes.add(
        'Dolabında $categoryLabel kategorisinde ürün kayıtlı değil.',
      );
    }
    final routineUsesCategory = routines.any((routine) {
      return routine.steps.any((step) {
        final owned = ownedProducts
            .where((item) => item.id == step.productId)
            .firstOrNull;
        return owned?.category == product.category;
      });
    });
    // K8.1: this compares linked products only. A step with no product (for
    // example "Temizleme") exists, but its category is unknown, so say that
    // instead of "no such step".
    final hasUnlinkedStep = routines.any(
      (routine) => routine.steps.any(
        (step) =>
            step.productId == null ||
            !ownedProducts.any((item) => item.id == step.productId),
      ),
    );
    routineNotes.add(
      routineUsesCategory
          ? 'Rutinlerinde $categoryLabel kategorisindeki bir ürüne bağlı adım var.'
          : hasUnlinkedStep
          ? 'Rutinlerinde $categoryLabel kategorisindeki bir ürüne bağlı adım yok. Ürüne bağlanmamış adımların kategorisi bilinmediği için bu karşılaştırmaya girmez.'
          : 'Rutinlerinde $categoryLabel kategorisindeki bir ürüne bağlı adım yok.',
    );
  }

  // Kept for V2 (shopping layer); not shown in V1.
  final priority = _purchasePriorityFor(
    product: product,
    ownedCategories: ownedCategories,
    isOwned: ownedCatalogIds.contains(product.id),
    hasStrongActive: hasStrongActive,
    checkIn: checkIn,
  );
  final baseScore =
      74 +
      positives.length * 6 -
      cautions.length * 9 +
      (priority == PurchasePriority.high ? 8 : 0) -
      (priority == PurchasePriority.caution ? 10 : 0);
  final score = baseScore.clamp(38, 96);
  final lumaScoreLabel = _lumaScoreLabel(priority, score);

  final unchecked = product.labelsFromSource ? '' : ' (doğrulanmamış)';
  final facts = <String>[
    product.categoryKnown
        ? 'Kategori$unchecked: $categoryLabel'
        : 'Kategori: Bilinmiyor',
    product.hasKnownActive
        ? 'içerik notu$unchecked: ${product.active}'
        : 'içerik: Bilinmiyor',
  ];
  return ProductCompatibilityInsight(
    score: score,
    title: hasStrongActive
        ? 'Güçlü aktif içeriyor'
        : !product.labelsFromSource
        ? 'Etiketler doğrulanmamış'
        : !knownActive || !categoryKnown
        ? 'Bilgi eksik'
        : 'Kural notları',
    summary: '${product.brand} ${product.name}. ${facts.join(' · ')}.',
    lumaScoreLabel: lumaScoreLabel,
    lumaScoreReason: _lumaScoreReason(lumaScoreLabel, product, cautions),
    purchasePriority: priority,
    positives: positives.take(4).toList(),
    cautions: cautions.isEmpty
        ? ['Yeni ürünü tek başına ve düşük sıklıkla başlat.']
        : cautions.take(4).toList(),
    routineNotes: routineNotes.take(4).toList(),
    aiComment: aiComment,
  );
}

IngredientAnalysis analyzeIngredientText(
  String raw, {
  required UserProfile profile,
  required DailyCheckIn checkIn,
}) {
  final normalized = _normalizeIngredientText(raw);
  if (normalized.trim().isEmpty) {
    return const IngredientAnalysis(
      score: 0,
      scoreLabel: 'İçerik bekleniyor',
      summary:
          'İçindekiler listesini yazdığında Luma aktifleri, bariyer desteklerini ve dikkat notlarını çıkarır.',
      positives: [],
      cautions: [],
      routineTips: [
        'Ürünün arka etiketindeki INCI/içindekiler listesini yapıştır.',
      ],
      safetyNote:
          'Bu analiz tıbbi tavsiye değildir; yalnızca kişisel bakım düzenini anlamana yardımcı olur.',
    );
  }

  final positives = <String>[];
  final cautions = <String>[];
  final tips = <String>[];
  var risk = 0;
  var support = 0;

  void positive(String text) {
    if (!positives.contains(text)) positives.add(text);
    support += 1;
  }

  void caution(String text, {int weight = 1}) {
    if (!cautions.contains(text)) cautions.add(text);
    risk += weight;
  }

  if (_containsAny(normalized, ['niacinamide', 'niasinamid'])) {
    positive(
      'Niasinamid: leke görünümü, sebum dengesi ve bariyer desteği için nazik bir yardımcı olabilir.',
    );
  }
  if (_containsAny(normalized, ['glycerin', 'gliserin'])) {
    positive(
      'Gliserin: nem tutmaya yardımcı, bariyer dostu bir nemlendirici destek.',
    );
  }
  if (_containsAny(normalized, ['ceramide', 'seramid'])) {
    positive('Seramid: bariyer onarımı odağı için güçlü bir artı.');
  }
  if (_containsAny(normalized, ['panthenol', 'pantenol', 'madecassoside'])) {
    positive(
      'Yatıştırıcı destek: hassas/gün sonu gerginlik dönemlerinde iyi tamamlayıcı olabilir.',
    );
  }
  if (_containsAny(normalized, [
    'hyaluronic',
    'hyaluronik',
    'sodium hyaluronate',
  ])) {
    positive(
      'Hyaluronik asit: nem desteği sağlar; üstüne nemlendiriciyle kapatmak iyi olur.',
    );
  }

  final hasBha = _containsAny(normalized, ['salicylic', 'salisilik', 'bha']);
  final hasAha = _containsAny(normalized, [
    'glycolic',
    'glikolik',
    'lactic',
    'laktik',
    'mandelic',
    'aha',
  ]);
  final hasRetinoid = _containsAny(normalized, [
    'retinol',
    'retinal',
    'retinoid',
    'adapalene',
  ]);

  if (hasBha) {
    caution(
      'Salisilik asit/BHA: sivilce ve siyah nokta odağında işe yarayabilir; hassas veya regl günlerinde seyrek başlamak daha iyi.',
    );
    tips.add(
      'BHA içeren ürünü ilk hafta 2-3 geceyle sınırla ve aynı gece peeling/retinol bindirme.',
    );
  }
  if (hasAha) {
    caution(
      'AHA/asit: parlaklık ve doku için etkili olabilir; bariyer zayıfsa yakma/kuruluk yapabilir.',
    );
    tips.add('Asitli ürün kullandığın gün ertesi sabah SPF adımını atlama.');
  }
  if (hasRetinoid) {
    caution(
      'Retinol/retinoid: güçlü aktif kategorisi; yavaş başlamak ve gündüz SPF kullanmak önemli.',
      weight: 2,
    );
    tips.add(
      'Retinoidleri asitlerle aynı gece kullanma; nemlendiriciyle bariyer desteği ekle.',
    );
  }
  if (_containsAny(normalized, ['parfum', 'parfüm', 'fragrance'])) {
    caution(
      'Parfüm/fragrance: hassasiyet veya kızarıklık eğilimi olan ciltlerde dikkat gerektirebilir.',
    );
  }
  if (_containsAny(normalized, ['alcohol denat', 'denatured alcohol'])) {
    caution(
      'Alcohol denat: bazı ciltlerde kuruluk/gerginlik hissini artırabilir.',
    );
  }

  final isSensitiveDay =
      (profile.skinTypeChosen && profile.skinType == SkinType.hassas) ||
      (profile.sensitivityChosen &&
          profile.sensitivityLevel == SensitivityLevel.high) ||
      checkIn.concerns.contains(SkinConcern.hassasiyet) ||
      (checkIn.periodFlowChosen && checkIn.periodFlow != PeriodFlow.none);
  if (isSensitiveDay && risk > 0) {
    risk += 1;
    tips.add(
      'Bugün hassasiyet/döngü etkisi varsa rutini temizleyici + nemlendirici + SPF çizgisinde sakin tut.',
    );
  }
  if (tips.isEmpty) {
    tips.add(
      'Yeni ürünü önce haftada birkaç kez dene ve cildinin verdiği tepkiyi Luma günlüğüne not et.',
    );
  }

  // K6: when no listed term was recognised, say so instead of a neutral verdict.
  if (support == 0 && risk == 0 && positives.isEmpty && cautions.isEmpty) {
    return const IngredientAnalysis(
      score: 0,
      scoreLabel: 'Tanınan terim yok',
      summary:
          'Bu listede Luma’nın tanıdığı bir içerik terimi bulunamadı, bu yüzden içerik hakkında yorum yapılmıyor. Bu, ürünün iyi ya da kötü olduğu anlamına gelmez.',
      positives: [],
      cautions: [],
      routineTips: [
        'Yeni ürünü önce haftada birkaç kez dene ve cildinin verdiği tepkiyi Luma günlüğüne not et.',
      ],
      safetyNote:
          'Bu analiz tıbbi tavsiye değildir; tanı veya tedavi yerine geçmez. Kalıcı/şiddetli cilt sorunlarında dermatoloğa danış.',
    );
  }

  // The score is not shown in V1 (K6); the label names the rule outcome.
  final score = (72 + support * 6 - risk * 12).clamp(18, 96);
  final label = risk >= 3
      ? 'Dikkatli kullan'
      : risk >= 1
      ? 'Kontrollü dene'
      : support >= 2
      ? 'Bariyer dostu'
      : 'Nötr';
  final summary = switch (label) {
    'Dikkatli kullan' =>
      'Bu içerik listesinde faydalı destekler var ama aktif/parfüm/hassasiyet kombinasyonu nedeniyle kontrollü ilerlemek daha güvenli.',
    'Kontrollü dene' =>
      'Listede dikkat isteyen en az bir terim var; aktifleri rutindeki diğer güçlü ürünlerle aynı güne yığmamaya dikkat et.',
    'Bariyer dostu' =>
      'İçerik listesi nem ve bariyer desteği açısından olumlu sinyaller taşıyor.',
    _ =>
      'Luma’nın tanıdığı terimler arasında dikkat isteyen bir aktif yok. Bu, ürünün güvenli olduğu anlamına gelmez; yeni ürünü rutine yavaş eklemek iyi olur.',
  };

  return IngredientAnalysis(
    score: score,
    scoreLabel: label,
    summary: summary,
    positives: positives,
    cautions: cautions,
    routineTips: tips.toSet().toList(),
    safetyNote:
        'Bu analiz tıbbi tavsiye değildir; tanı veya tedavi yerine geçmez. Kalıcı/şiddetli cilt sorunlarında dermatoloğa danış.',
  );
}

String _normalizeIngredientText(String raw) {
  return raw
      .toLowerCase()
      .replaceAll('ı', 'i')
      .replaceAll('ğ', 'g')
      .replaceAll('ü', 'u')
      .replaceAll('ş', 's')
      .replaceAll('ö', 'o')
      .replaceAll('ç', 'c');
}

bool _containsAny(String text, List<String> needles) {
  return needles.any((needle) => containsIngredientTerm(text, needle));
}

bool _isTermChar(int codeUnit) {
  return (codeUnit >= 0x30 && codeUnit <= 0x39) ||
      (codeUnit >= 0x41 && codeUnit <= 0x5A) ||
      (codeUnit >= 0x61 && codeUnit <= 0x7A) ||
      codeUnit > 0x7F;
}

/// K6: matches [term] only where a word starts in [text], so "aha" is not found inside
/// "daha" and "bha" not inside "abhaya". Terms of three letters or fewer (aha, bha, spf)
/// must also end at a word boundary. Turkish letters are folded first ("Gliserin" =
/// "gliserin"); longer terms may continue ("ceramide" matches "ceramides").
bool containsIngredientTerm(String text, String term) {
  final haystack = _normalizeIngredientText(text);
  final needle = _normalizeIngredientText(term).trim();
  if (needle.isEmpty) return false;
  final wholeWord = needle.length <= 3;
  var index = haystack.indexOf(needle);
  while (index != -1) {
    final startsWord =
        index == 0 || !_isTermChar(haystack.codeUnitAt(index - 1));
    final end = index + needle.length;
    final endsOk =
        !wholeWord ||
        end == haystack.length ||
        !_isTermChar(haystack.codeUnitAt(end));
    if (startsWord && endsOk) return true;
    index = haystack.indexOf(needle, index + 1);
  }
  return false;
}

/// True when any of [terms] appears in [text] under [containsIngredientTerm] rules.
bool containsAnyIngredientTerm(String text, Iterable<String> terms) =>
    terms.any((term) => containsIngredientTerm(text, term));

String _weeklyFocus(
  SkinConcern? concern,
  double? completionRate,
  List<SkinProgressEntry> progressEntries,
) {
  if (progressEntries.isEmpty && AppEdition.progressPhotosEnabled) {
    return 'Bu hafta ilk cilt fotoğrafını ekle ve aynı ışıkta tekrar et.';
  }
  // No marks is "no data", not a low rate.
  if (completionRate != null && completionRate < .45) {
    return 'Rutini 3 temel adıma indir: temizle, nemlendir, SPF.';
  }
  return switch (concern) {
    SkinConcern.sivilce =>
      'Sivilce günlerinde aktifleri artırma; düzenli, sade akşam rutini kur.',
    SkinConcern.siyahNokta =>
      'Gözenek odağını haftada 1-2 geceyle sınırlı tut.',
    SkinConcern.kuruluk =>
      'Nem adımını hafif nemli cilde uygula ve bariyer desteğini öne al.',
    SkinConcern.hassasiyet =>
      'Bu hafta yeni ürün başlatma; kızarıklık notlarını takip et.',
    SkinConcern.gozAlti =>
      'Uyku, su ve göz çevresi ürününü düzenli kullanma odağı koy.',
    SkinConcern.isiltisiz =>
      'Işıltı için SPF ve düzenli nem adımını ana hedef yap.',
    null => 'Yeni ürün eklemeden 5 günlük rutin serisi yakala.',
  };
}

bool _hasActiveKeyword(List<Product> products, List<String> keywords) {
  return products.any((product) {
    final value = '${product.name} ${product.active}';
    return containsAnyIngredientTerm(value, keywords);
  });
}

bool _hasAny(String text, List<String> keywords) {
  return containsAnyIngredientTerm(text, keywords);
}

bool _isStrongActive(String text) {
  return _hasAny(text, [
    'retinol',
    'retinal',
    'glycolic',
    'lactic',
    'salicylic',
    'mandelic',
    'bha',
    'aha',
    'peel',
    'peeling',
  ]);
}

PurchasePriority _purchasePriorityFor({
  required CatalogProduct product,
  required Set<ProductCategory> ownedCategories,
  required bool isOwned,
  required bool hasStrongActive,
  required DailyCheckIn checkIn,
}) {
  if (hasStrongActive && checkIn.concerns.contains(SkinConcern.hassasiyet)) {
    return PurchasePriority.caution;
  }
  if (isOwned) return PurchasePriority.low;
  if (product.category == ProductCategory.spf &&
      !ownedCategories.contains(ProductCategory.spf)) {
    return PurchasePriority.high;
  }
  if (product.category == ProductCategory.moisturizer &&
      !ownedCategories.contains(ProductCategory.moisturizer)) {
    return PurchasePriority.high;
  }
  if (product.category == ProductCategory.cleanser &&
      !ownedCategories.contains(ProductCategory.cleanser)) {
    return PurchasePriority.high;
  }
  if (!ownedCategories.contains(product.category)) {
    return PurchasePriority.medium;
  }
  if (product.concerns.any(checkIn.concerns.contains)) {
    return PurchasePriority.medium;
  }
  return PurchasePriority.low;
}

String _lumaScoreLabel(PurchasePriority priority, int score) {
  return switch (priority) {
    PurchasePriority.high => 'Eksik tamamlar',
    PurchasePriority.caution => 'Dikkatli',
    PurchasePriority.low => 'Şimdilik gereksiz',
    PurchasePriority.medium => score >= 78 ? 'Uygun' : 'İyi tamamlayıcı',
  };
}

String _lumaScoreReason(
  String label,
  CatalogProduct product,
  List<String> cautions,
) {
  return switch (label) {
    'Eksik tamamlar' =>
      '${categoryLabels[product.category]} kategorisi rutinin temelini güçlendirebilir.',
    'Dikkatli' =>
      cautions.isNotEmpty
          ? cautions.first
          : 'Aktif içerik veya hassasiyet nedeniyle düşük sıklıkla denenmeli.',
    'Şimdilik gereksiz' =>
      'Dolabında benzer görevde ürün var; önce mevcut ürünü bitirmek daha mantıklı.',
    _ =>
      'Bugünkü cilt odağın ve rutin düzeninle uyumlu bir tamamlayıcı olabilir.',
  };
}

int _purchasePriorityWeight(PurchasePriority priority) {
  return switch (priority) {
    PurchasePriority.high => 0,
    PurchasePriority.medium => 1,
    PurchasePriority.low => 2,
    PurchasePriority.caution => 3,
  };
}

Set<SkinConcern> _inferConcerns(String question) {
  final concerns = <SkinConcern>{};
  if (question.contains('sivilce') || question.contains('akne')) {
    concerns.add(SkinConcern.sivilce);
  }
  if (question.contains('siyah') ||
      question.contains('gözenek') ||
      question.contains('gozenek')) {
    concerns.add(SkinConcern.siyahNokta);
  }
  if (question.contains('kuru') ||
      question.contains('kuruluk') ||
      question.contains('gergin')) {
    concerns.add(SkinConcern.kuruluk);
  }
  if (question.contains('hassas') ||
      question.contains('kızar') ||
      question.contains('kizar')) {
    concerns.add(SkinConcern.hassasiyet);
  }
  if (question.contains('göz') ||
      question.contains('goz') ||
      question.contains('mor')) {
    concerns.add(SkinConcern.gozAlti);
  }
  if (question.contains('ışılt') ||
      question.contains('isilt') ||
      question.contains('mat')) {
    concerns.add(SkinConcern.isiltisiz);
  }
  return concerns;
}

List<CatalogProduct> _pickSuggestedProducts(
  List<Product> products,
  Set<SkinConcern> concerns,
  RoutineAudit audit,
  Set<ProductCategory> categories,
) {
  final owned = products
      .map((product) => product.catalogId)
      .whereType<String>()
      .toSet();

  // Prioritize categories based on missing core steps or explicit concerns
  final preferred = <ProductCategory>[
    if (!categories.contains(ProductCategory.spf)) ProductCategory.spf,
    if (!categories.contains(ProductCategory.moisturizer))
      ProductCategory.moisturizer,
    if (!categories.contains(ProductCategory.cleanser))
      ProductCategory.cleanser,
    if (concerns.contains(SkinConcern.gozAlti)) ProductCategory.eye,
    if (concerns.contains(SkinConcern.siyahNokta) ||
        concerns.contains(SkinConcern.sivilce))
      ProductCategory.serum,
    if (concerns.contains(SkinConcern.kuruluk) ||
        concerns.contains(SkinConcern.hassasiyet))
      ProductCategory.toner,
  ];

  // Also include general categories if nothing matched or as fallback
  if (!preferred.contains(ProductCategory.serum)) {
    preferred.add(ProductCategory.serum);
  }
  if (!preferred.contains(ProductCategory.toner)) {
    preferred.add(ProductCategory.toner);
  }

  final selected = <CatalogProduct>[];
  for (final category in preferred) {
    // 1. Try to find a product in this category that matches at least one concern
    var match = bundledSampleProducts
        .where(
          (product) =>
              product.category == category &&
              !owned.contains(product.id) &&
              !selected.any((item) => item.id == product.id) &&
              product.concerns.any((c) => concerns.contains(c)),
        )
        .firstOrNull;

    // 2. If no product matches the concern, just pick the first available one in this category
    match ??= bundledSampleProducts
        .where(
          (product) =>
              product.category == category &&
              !owned.contains(product.id) &&
              !selected.any((item) => item.id == product.id),
        )
        .firstOrNull;

    if (match != null) selected.add(match);
    if (selected.length == 3) break;
  }
  return selected;
}

extension _CycleStatusCopy on CycleStatus {
  CycleStatus withDay(int day) {
    return CycleStatus(
      dayOfCycle: day,
      phase: phase,
      phaseLabel: phaseLabel,
      summary: summary,
      skinNote: skinNote,
    );
  }
}

/// Builds the plan context from only the inputs the user actually provided.
String _planContextSentence(DailyCheckIn checkIn, CycleStatus cycleStatus) {
  final parts = <String>[
    if (checkIn.skinFeelingChosen)
      '${skinFeelingLabels[checkIn.skinFeeling]} hissi',
    if (cycleStatus.dayOfCycle > 0) cycleStatus.phaseLabel.toLowerCase(),
    if (checkIn.skinScore > 0) '${checkIn.skinScore}/5 cilt skoru',
  ];
  if (parts.isEmpty) {
    return 'Henüz giriş yapmadığın için genel bir başlangıç planı gösteriliyor.';
  }
  return '${parts.join(', ')} bilgisine göre hazırlandı.';
}

/// Routine steps that point at a product (K7): what a deletion would unlink.
List<({String routineTitle, String stepLabel})> stepsLinkedToProduct(
  String productId,
  List<Routine> routines,
) {
  return [
    for (final routine in routines)
      for (final step in routine.steps)
        if (step.productId == productId)
          (routineTitle: routine.title, stepLabel: step.label),
  ];
}

/// Body of the product delete confirmation (K7). Names every linked routine step,
/// so the user sees exactly what changes before confirming.
String productDeletionMessage(
  Product product,
  List<({String routineTitle, String stepLabel})> links,
) {
  final label = [
    product.brand,
    product.name,
  ].map((part) => part.trim()).where((part) => part.isNotEmpty).join(' ');
  final name = '"$label"';
  final base = '$name dolabından silinir. Geçmiş işaretlemelerin korunur.';
  if (links.isEmpty) {
    return '$base Bu ürün hiçbir rutin adımına bağlı değil.';
  }
  final shown = links
      .take(5)
      .map((link) => '• ${link.routineTitle}: ${link.stepLabel}')
      .join('\n');
  final more = links.length > 5 ? '\n• ve ${links.length - 5} adım daha' : '';
  return '$base\n\n${links.length} rutin adımı bu ürüne bağlı. Adımlar silinmez, yalnız ürün bağlantıları kaldırılır:\n$shown$more';
}

/// Readable lines for a stored skin entry (K7). Only what was actually entered is
/// listed; unchosen fields and zero values are left out, nothing is filled in.
List<String> checkInSummaryLines(DailyCheckIn entry) {
  return [
    if (entry.skinFeelingChosen) 'His: ${skinFeelingLabels[entry.skinFeeling]}',
    if (entry.skinScore > 0)
      'Cilt puanı (senin girdiğin): ${entry.skinScore}/5',
    if (entry.concerns.isNotEmpty)
      'Odak: ${entry.concerns.map((c) => concernLabels[c]).join(', ')}',
    if (entry.moodChosen) 'Ruh hali: ${moodLabels[entry.mood]}',
    if (entry.periodFlowChosen) 'Regl: ${periodFlowLabels[entry.periodFlow]}',
    if (entry.waterGlasses > 0) 'Su: ${entry.waterGlasses} bardak',
    if (entry.sleepHours > 0) 'Uyku: ${entry.sleepHours} saat',
    if (entry.note.trim().isNotEmpty) 'Not: ${entry.note.trim()}',
  ];
}

/// Which days the weekly numbers cover (K7). The rate uses only days with at least
/// one mark; planned days without marks and days with an unknown plan are not in it.
String weeklyCoverageText(WeeklyInsight insight) {
  final excluded = <String>[
    if (insight.noRecordDays > 0)
      '${insight.noRecordDays} planlı günde kayıt yok',
    if (insight.unknownPlanDays > 0)
      '${insight.unknownPlanDays} günün planı bilinmiyor',
  ];
  final routinePart = insight.routineHasData
      ? 'Tamamlanma oranı son 7 günün yalnız kayıt girilen ${insight.recordedRoutineDays} günü üzerinden hesaplandı'
            '${excluded.isEmpty ? '.' : '; ${excluded.join(', ')}. Bu günler orana katılmaz.'}'
      : 'Son 7 günde işaretlenmiş rutin adımı yok, bu yüzden oran hesaplanmadı.';
  final observationPart = insight.observationDays > 0
      ? ' Cilt günlüğü özeti, kayıt girdiğin ${insight.observationDays} güne dayanır.'
      : '';
  return '$routinePart$observationPart';
}

/// Fixed note under every trend or weekly summary (K7).
const selfReportedDataNote =
    'Bu özetler yalnız senin işaretlediğin adımlara ve bildirdiğin gözlemlere dayanır; tıbbi sonuç veya neden-sonuç ilişkisi göstermez.';
