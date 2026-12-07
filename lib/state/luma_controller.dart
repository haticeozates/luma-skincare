import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../config/app_edition.dart';
import '../config/firebase_catalog_config.dart';
import '../data/sample_products.dart';
import '../data/labels.dart';
import '../data/routine_templates.dart';
import '../data/seed_data.dart';
import '../data/verified_catalog.dart';
import '../logic/luma_logic.dart';
import '../models/luma_models.dart';
import '../services/luma_storage.dart';
import '../services/open_beauty_facts_service.dart';
import '../services/progress_photo_service.dart';
import '../services/reminder_service.dart';
import '../services/gemma_service.dart';
import '../services/firebase_catalog_service.dart';

/// Why saved records are not shown (see [LumaController.recoveryReason]).
enum DataRecoveryReason {
  /// The saved record exists but could not be read or parsed.
  unreadableRecord,

  /// The saved record was written by a newer app version.
  newerVersion,

  /// Local storage could not be opened safely (for example the key store).
  storageUnavailable,
}

final lumaControllerProvider = ChangeNotifierProvider<LumaController>((ref) {
  final controller = LumaController();
  controller.hydrate();
  return controller;
});

class LumaController extends ChangeNotifier {
  LumaController({
    OpenBeautyFactsService? openBeautyFactsService,
    CatalogCloudSource? firebaseCatalogSource,
    ProgressPhotoService? progressPhotoService,
    ReminderService? reminderService,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _openBeautyFactsService =
           openBeautyFactsService ?? OpenBeautyFactsService(),
       _firebaseCatalogSource =
           firebaseCatalogSource ?? FirebaseCatalogService(),
       _progressPhotoService = progressPhotoService ?? ProgressPhotoService(),
       _reminderService = reminderService ?? ReminderService(),
       _gemmaService = GemmaService();

  static const _storageKey = 'luma_flutter_state_v1';

  /// Version of the saved record. Records without it come from earlier
  /// versions and load as before; a higher number is never overwritten.
  /// 2 (K3): dated daily log replaces the single `checkIn` record.
  /// 3 (K4): dated routine history (`routineHistory`).
  /// 4 (K5): optional, user-verified product opening date and PAO.
  static const dataSchemaVersion = 4;

  /// Source of "now"; tests pass a fake clock to cross midnight.
  final DateTime Function() _clock;

  final OpenBeautyFactsService _openBeautyFactsService;
  final CatalogCloudSource _firebaseCatalogSource;
  final ProgressPhotoService _progressPhotoService;
  final ReminderService _reminderService;
  final GemmaService _gemmaService;

  bool isReady = false;
  int activeTab = 0;

  List<Product> products = List<Product>.from(initialProducts);
  List<Routine> routines = List<Routine>.from(initialRoutines);

  /// Dated versions of every routine (K4). Past days are planned from the
  /// version valid on that day, so editing or deleting a routine never
  /// changes earlier days. Changes on the same day replace that day's version.
  List<RoutineVersion> routineHistory = [];

  /// First day the routine history covers. Earlier days have an unknown plan
  /// (records from before K4); they are never filled in with today's routines.
  String? routineHistoryStart;

  /// Daily skin observations, one entry per calendar day (YYYY-MM-DD).
  /// Editing today never changes another day; a new day starts empty.
  Map<String, DailyCheckIn> dailyLog = {};

  /// An old single check-in whose date was missing or invalid. It is kept so
  /// nothing is lost, but it is never assigned an invented date.
  DailyCheckIn? undatedCheckIn;

  /// Today's date key from the controller's clock.
  String get today => todayKey(_clock());

  late String _seenDay = today;

  /// Today's observations. Skin type comes from the profile, not the day.
  DailyCheckIn get checkIn {
    final day = today;
    final entry = dailyLog[day] ?? initialCheckIn().copyWith(date: day);
    return entry.copyWith(
      skinType: profile.skinType,
      skinTypeChosen: profile.skinTypeChosen,
    );
  }

  /// Stores [value] as today's entry (its date is always set to today).
  set checkIn(DailyCheckIn value) => _storeToday(value);

  void _storeToday(DailyCheckIn value) {
    final day = today;
    _seenDay = day;
    final entry = value.copyWith(
      date: day,
      skinType: initialCheckIn().skinType,
      skinTypeChosen: false,
    );
    if (entry.hasInput) {
      dailyLog[day] = entry;
    } else {
      dailyLog.remove(day);
    }
  }

  /// Days with saved observations, newest first.
  List<DailyCheckIn> get dailyHistory {
    final days = dailyLog.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final day in days) dailyLog[day]!];
  }

  /// Call at midnight and when the app returns to the foreground. When the
  /// date has changed the screen moves to the new, empty day; earlier days
  /// stay in [dailyLog] unchanged. Returns true if the day changed.
  bool refreshDay() {
    final day = today;
    if (day == _seenDay) return false;
    _seenDay = day;
    aiPlan = _fallbackPlan().plan;
    notifyListeners();
    return true;
  }

  PeriodProfile periodProfile = initialPeriodProfile;
  UserProfile profile = initialUserProfile;
  ReminderSettings reminderSettings = initialReminderSettings;
  List<SkinProgressEntry> progressEntries = [];
  Map<String, bool> completedSteps = {};
  Set<String> wishlistIds = {};
  Map<String, String> productAiComments = {};

  String catalogQuery = '';
  ProductCategory? catalogCategory;
  ProductImageQuality? catalogImageQuality;
  int catalogVisibleLimit = 48;
  bool _catalogPoolPreloaded = false;

  /// Last term sent to Open Beauty Facts (K6). The same term is not sent twice in a row.
  String? lastSubmittedCatalogSearch;

  /// Shortest term sent to the network; shorter input only filters local data.
  static const minCatalogSearchLength = 3;

  bool isGemmaInstalled = false;
  double gemmaDownloadProgress = 0.0;
  bool isGemmaDownloading = false;
  String? gemmaDownloadError;

  List<CatalogProduct> liveProducts = [];
  List<CatalogProduct> cloudCatalogProducts = [];
  bool isLiveSearchLoading = false;
  bool isCloudCatalogLoading = false;
  String? liveSearchError;
  String? cloudCatalogError;
  bool isBarcodeLookupLoading = false;
  String? barcodeLookupError;
  CatalogProduct? lastBarcodeProduct;

  bool get isCloudCatalogConfigured => FirebaseCatalogConfig.hasUsableProjectId;

  String get cloudCatalogDisplayName => FirebaseCatalogConfig.displayProjectId;

  String aiQuestion = '';
  AiAdvisorPlan? aiPlan;
  List<ChatMessage> chatMessages = [];
  bool isAiLoading = false;
  bool isProgressPhotoLoading = false;
  String? aiError;
  String? progressPhotoError;
  String? reminderError;
  String? productAiLoadingId;
  String? productAiError;

  /// Set when saved records could not be loaded safely. While it is set the
  /// app shows a recovery screen and never writes, so the original record is
  /// neither deleted nor overwritten.
  DataRecoveryReason? recoveryReason;

  bool get needsRecovery => recoveryReason != null;

  /// Storage could not be opened because the key is missing or wrong (not
  /// merely locked); a confirmed reset may then start fresh.
  bool get canResetStorage =>
      recoveryReason == DataRecoveryReason.storageUnavailable &&
      LumaStorage.canResetAfterConfirmation;

  /// True when this launch started empty because the encrypted file could not
  /// be opened with the stored key (the file was kept aside, not deleted).
  bool get startedAfterUnreadableStore =>
      LumaStorage.status == StorageStatus.recoveredEmpty;

  Future<void> hydrate() async {
    recoveryReason = _loadSavedState();
    // The routine history starts on the day it is first seen (K4); it is
    // written with the next save. Nothing earlier is assumed.
    if (!needsRecovery) _syncRoutineHistory();
    aiPlan ??= _fallbackPlan().plan;
    try {
      await _reminderService.initialize();
      if (reminderSettings.isEnabled) {
        final scheduled = await _reminderService.scheduleDaily(
          reminderSettings,
        );
        if (!scheduled) _markRemindersOff(reminderPermissionDeniedMessage);
      }
    } catch (_) {
      if (reminderSettings.isEnabled) _markRemindersOff(reminderFailedMessage);
    }
    _checkGemmaStatus();
    isReady = true;
    notifyListeners();
  }

  /// Reads the saved record without changing it. Returns why recovery is
  /// needed, or null when the record was loaded (or there was none).
  DataRecoveryReason? _loadSavedState() {
    if (LumaStorage.status == StorageStatus.unavailable) {
      return DataRecoveryReason.storageUnavailable;
    }
    final box = LumaStorage.box;
    if (box == null) return null;
    try {
      final raw = box.get(_storageKey);
      if (raw == null) return null;
      final decoded = jsonDecode(raw as String);
      if (decoded is! Map) return DataRecoveryReason.unreadableRecord;
      final json = Map<String, dynamic>.from(decoded);
      if (_isNewerSchema(json)) return DataRecoveryReason.newerVersion;
      _applyState(_parseState(json));
      return null;
    } catch (error) {
      // Only the error type is logged; never the record itself.
      debugPrint('Kayıt okunamadı: ${error.runtimeType}');
      return DataRecoveryReason.unreadableRecord;
    }
  }

  static bool _isNewerSchema(Map<String, dynamic> json) {
    final version = json['schemaVersion'];
    return version is int && version > dataSchemaVersion;
  }

  /// Recovery screen: try to open storage and read the record again.
  Future<void> retryLoad() async {
    if (recoveryReason == DataRecoveryReason.storageUnavailable) {
      await LumaStorage.reopen();
    }
    await hydrate();
  }

  /// Recovery screen, after the user confirmed: remove the unreadable record
  /// and start with empty local data.
  Future<void> discardUnreadableAndReset() async {
    if (recoveryReason == DataRecoveryReason.storageUnavailable) {
      if (!canResetStorage) return;
      // The unreadable encrypted file is kept aside, so its photo copies are
      // kept as well; only the in-app state starts empty.
      await LumaStorage.resetAfterConfirmation();
      if (LumaStorage.box == null) {
        notifyListeners();
        return;
      }
      recoveryReason = null;
      resetLocalData(deletePhotos: false);
      return;
    }
    final box = LumaStorage.box;
    if (box == null || recoveryReason == null) return;
    await box.delete(_storageKey);
    recoveryReason = null;
    resetLocalData();
  }

  List<Routine> get todayRoutines {
    final day = weekdayKey(_clock());
    return routines
        .where((routine) => routine.scheduleDays.contains(day))
        .toList();
  }

  int get todayStepCount => totalSteps(todayRoutines);

  int get todayCompletedCount =>
      completedStepsForDay(todayRoutines, completedSteps, today);

  /// Routines planned on [date]: today is the current list; earlier days come
  /// from the dated history; null means the plan of that day is unknown.
  List<Routine>? routinesPlannedOn(DateTime date) {
    final key = todayKey(date);
    final day = today;
    if (key.compareTo(day) >= 0) {
      final weekday = weekdayKey(date);
      return routines
          .where((routine) => routine.scheduleDays.contains(weekday))
          .toList();
    }
    return plannedRoutinesFromHistory(
      routineHistory,
      routineHistoryStart ?? day,
      date,
    );
  }

  /// Records the current routines as today's versions: new or changed
  /// routines get a version from today, removed ones a "deleted" version.
  /// A second change on the same day replaces that day's version.
  void _syncRoutineHistory() {
    final day = today;
    routineHistoryStart ??= day;
    final latest = <String, RoutineVersion>{};
    for (final version in routineHistory) {
      final known = latest[version.routineId];
      if (known == null ||
          version.effectiveFrom.compareTo(known.effectiveFrom) >= 0) {
        latest[version.routineId] = version;
      }
    }
    void upsert(RoutineVersion version) {
      final index = routineHistory.indexWhere(
        (item) =>
            item.routineId == version.routineId &&
            item.effectiveFrom == version.effectiveFrom,
      );
      if (index == -1) {
        routineHistory = [...routineHistory, version];
      } else {
        routineHistory = [
          for (var i = 0; i < routineHistory.length; i++)
            i == index ? version : routineHistory[i],
        ];
      }
    }

    final currentIds = <String>{};
    for (final routine in routines) {
      currentIds.add(routine.id);
      final known = latest[routine.id]?.routine;
      if (known == null ||
          jsonEncode(known.toJson()) != jsonEncode(routine.toJson())) {
        upsert(
          RoutineVersion(
            routineId: routine.id,
            effectiveFrom: day,
            routine: routine,
          ),
        );
      }
    }
    for (final entry in latest.entries) {
      if (entry.value.routine != null && !currentIds.contains(entry.key)) {
        upsert(RoutineVersion(routineId: entry.key, effectiveFrom: day));
      }
    }
  }

  double get completionRate =>
      todayStepCount == 0 ? 0 : todayCompletedCount / todayStepCount;

  WeeklyInsight get weeklyInsight => buildWeeklyInsight(
    routines: routines,
    completedSteps: completedSteps,
    checkIn: checkIn,
    progressEntries: progressEntries,
    now: _clock(),
    planFor: routinesPlannedOn,
    dailyLog: dailyLog,
  );

  DailyCoachBrief get dailyCoachBrief => buildDailyCoachBrief(
    audit: routineAudit,
    checkIn: checkIn,
    cycleStatus: cycleStatus,
    weeklyInsight: weeklyInsight,
  );

  WeeklyFocusPlan get weeklyFocusPlan => buildWeeklyFocusPlan(
    audit: routineAudit,
    checkIn: checkIn,
    weeklyInsight: weeklyInsight,
    progressEntries: progressEntries,
  );

  ShoppingReadiness get shoppingReadiness => buildShoppingReadiness(products);

  ProgressTrendInsight get progressTrend =>
      buildProgressTrendInsight(progressEntries, weeklyInsight);

  DataVaultSummary get dataVaultSummary => buildDataVaultSummary(
    products: products,
    routines: routines,
    progressEntries: progressEntries,
    completedSteps: completedSteps,
    wishlistIds: wishlistIds,
    chatMessages: chatMessages,
  );

  ReleaseReadinessReport get releaseReadiness => buildReleaseReadinessReport(
    profile: profile,
    products: products,
    routines: routines,
    reminderSettings: reminderSettings,
    hasLegalCopy: true,
    hasMedicalDisclaimer: true,
    hasAffiliateDisclosure: true,
    aiFallbackAvailable: true,
  );

  StoreLaunchKit get storeLaunchKit => buildStoreLaunchKit(releaseReadiness);

  SkinProgressEntry? get latestProgressEntry =>
      progressEntries.isEmpty ? null : progressEntries.first;

  SkinProgressEntry? get previousProgressEntry =>
      progressEntries.length < 2 ? null : progressEntries[1];

  DateTime get nextPeriodDate => nextPeriodStart(periodProfile);

  int get daysToNextPeriod => daysUntil(nextPeriodDate);

  bool get cycleTrackingEnabled => profile.tracksCycle;

  /// With tracking off, no cycle data reaches the plan or the screens.
  CycleStatus get cycleStatus => cycleTrackingEnabled
      ? buildCycleStatus(periodProfile)
      : neutralCycleStatus(trackingEnabled: false);

  RoutineAudit get routineAudit =>
      buildRoutineAudit(products, routines, checkIn);

  String get diaryInsight => buildDiaryInsight(checkIn);

  List<({ProductCategory category, String label, bool isCovered})>
  get coverage => categoryCoverage(products);

  List<CatalogProduct> get catalogProducts {
    final merged = _allCatalogProducts;
    final query = catalogQuery.trim().toLowerCase();
    final words = query.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    // Results of the search the user sent are shown as returned: Open Beauty Facts
    // matches on fields Luma does not keep, so re-filtering them would hide real hits.
    final submitted =
        lastSubmittedCatalogSearch != null &&
        lastSubmittedCatalogSearch!.toLowerCase() == query;
    final liveIds = {for (final product in liveProducts) product.id};
    final filtered = merged.where((product) {
      // K6: an unknown category never matches a category filter.
      final matchesCategory =
          catalogCategory == null ||
          (product.categoryKnown && product.category == catalogCategory);
      final matchesImageQuality =
          catalogImageQuality == null ||
          product.imageQuality == catalogImageQuality;
      final text =
          '${product.brand} ${product.name} ${product.active} ${product.tags.join(' ')} ${product.barcodes.join(' ')}'
              .toLowerCase();
      final matchesQuery =
          query.isEmpty ||
          (submitted && liveIds.contains(product.id)) ||
          words.every(text.contains);
      // Portfolio edition: synthetic samples never appear among the results of a
      // real product search the user sent.
      final hiddenSample =
          submitted && product.sourceName == sampleProductSourceName;
      return matchesCategory &&
          matchesImageQuality &&
          matchesQuery &&
          !hiddenSample;
    }).toList();
    filtered.sort(_compareCatalogProducts);
    return filtered;
  }

  List<CatalogProduct> get visibleCatalogProducts =>
      catalogProducts.take(catalogVisibleLimit).toList(growable: false);

  bool get hasMoreCatalogProducts =>
      catalogProducts.length > catalogVisibleLimit;

  // K6: order by source and list position only. A missing photo does not push a real
  // product down or out of view.
  int _compareCatalogProducts(CatalogProduct a, CatalogProduct b) {
    final sourceComparison = _sourceSortTier(a).compareTo(_sourceSortTier(b));
    if (sourceComparison != 0) return sourceComparison;
    return a.rank.compareTo(b.rank);
  }

  int _sourceSortTier(CatalogProduct product) {
    if (product.sourceName.toLowerCase().contains('firebase')) return 0;
    if (AppEdition.unverifiedCatalogEnabled &&
        verifiedCatalogProducts.any((item) => item.id == product.id)) {
      return 1;
    }
    return 2;
  }

  List<CatalogProduct> get _allCatalogProducts {
    final merged = <String, CatalogProduct>{};
    // K6: the unverified local list is not catalog data in V1.
    if (AppEdition.unverifiedCatalogEnabled) {
      for (final product in verifiedCatalogProducts) {
        merged[product.id] = product;
      }
    }
    for (final product in bundledSampleProducts) {
      merged[product.id] = product.copyWith(
        rank: verifiedCatalogProducts.length + product.rank,
      );
    }
    for (final product in cloudCatalogProducts) {
      merged[product.id] = product;
    }
    for (final product in liveProducts) {
      merged[product.id] = product;
    }
    return merged.values.toList(growable: false);
  }

  Map<ProductImageQuality, int> get catalogImageQualityCounts {
    final counts = {
      for (final quality in ProductImageQuality.values) quality: 0,
    };
    for (final product in _allCatalogProducts) {
      counts[product.imageQuality] = (counts[product.imageQuality] ?? 0) + 1;
    }
    return counts;
  }

  List<Product> get favoriteProducts =>
      products.where((product) => product.isFavorite).toList();

  List<Product> get runningLowProducts =>
      products.where((product) => product.isRunningLow).toList();

  List<CatalogProduct> get advisorSuggestedProducts {
    return resolveAdvisorProductsForShopping(
      aiPlan?.suggestedProductIds ?? const [],
      ownedProducts: products,
      routines: routines,
      checkIn: checkIn,
      cycleStatus: cycleStatus,
    );
  }

  List<RoutineTemplate> get templates => routineTemplates;

  List<PremiumFeature> get plusFeatures => premiumFeatures;

  RoutineTemplate get suggestedTemplate {
    if (checkIn.periodFlow != PeriodFlow.none) {
      return routineTemplates.firstWhere(
        (item) => item.id == 'template-period-calm',
      );
    }
    if (checkIn.concerns.contains(SkinConcern.sivilce) ||
        checkIn.concerns.contains(SkinConcern.siyahNokta)) {
      return routineTemplates.firstWhere(
        (item) => item.id == 'template-acne-pores',
      );
    }
    if (checkIn.concerns.contains(SkinConcern.hassasiyet) ||
        checkIn.concerns.contains(SkinConcern.kuruluk)) {
      return routineTemplates.firstWhere(
        (item) => item.id == 'template-barrier',
      );
    }
    return routineTemplates.firstWhere((item) => item.id == 'template-glow');
  }

  /// Days until the period after opening ends. Only for user-confirmed
  /// opening date and PAO; otherwise null (no definite expiry claim).
  int? paoDaysLeft(Product product) {
    if (!product.hasVerifiedShelfLife) return null;
    final expiry = addMonths(
      product.openedAt!,
      product.periodAfterOpeningMonths!,
    );
    return expiry.difference(_clock()).inDays;
  }

  void setTab(int index) {
    activeTab = index;
    notifyListeners();
  }

  /// True when any cycle information has been entered (used for the delete warning).
  bool get hasCycleData =>
      periodProfile.lastStartDate.isNotEmpty ||
      dailyLog.values.any((entry) => entry.hasCycleData) ||
      (undatedCheckIn?.hasCycleData ?? false);

  /// Removes period-flow answers from every readable daily entry. Kept-aside
  /// unreadable files cannot be opened, so they cannot be cleaned here.
  void _clearCycleFieldsInLog() {
    dailyLog = {
      for (final entry in dailyLog.entries)
        entry.key: entry.value.withoutCycleData(),
    }..removeWhere((_, entry) => !entry.hasInput);
    final undated = undatedCheckIn?.withoutCycleData();
    undatedCheckIn = (undated != null && undated.hasInput) ? undated : null;
  }

  void updateProfile(UserProfile value) {
    final turningOff = profile.tracksCycle && !value.tracksCycle;
    profile = value;
    if (!value.tracksCycle) _clearCycleFieldsInLog();
    if (turningOff) {
      // Turning tracking off deletes the stored cycle information (the UI warns first).
      periodProfile = initialPeriodProfile;
      progressEntries = progressEntries
          .map((entry) => entry.copyWith(cyclePhase: CyclePhase.follicular))
          .toList();
    }
    aiPlan = _fallbackPlan().plan;
    _persist();
    notifyListeners();
  }

  void completeOnboarding(UserProfile value) {
    profile = value.copyWith(onboardingCompleted: true);
    aiPlan = _fallbackPlan().plan;
    _persist();
    notifyListeners();
  }

  /// Kept-aside unreadable records from an earlier recovery reset.
  int get quarantinedRecordCount => LumaStorage.quarantinedRecordCount;

  /// The full reset from settings, after the user confirmed it: everything in
  /// [resetLocalData] plus the kept-aside unreadable records. The recovery
  /// screen's "keep aside and start empty" never calls this.
  Future<void> resetAllLocalData() async {
    resetLocalData();
    await LumaStorage.deleteQuarantinedFiles();
    notifyListeners();
  }

  void resetLocalData({bool deletePhotos = true}) {
    // Only the app's own photo copies are removed; gallery originals are never touched.
    if (deletePhotos) {
      unawaited(_progressPhotoService.deleteAllStoredPhotos());
    }
    // Scheduled notifications live in the system, not in the box.
    unawaited(_cancelReminders());
    products = List<Product>.from(initialProducts);
    routines = List<Routine>.from(initialRoutines);
    routineHistory = [];
    routineHistoryStart = null;
    dailyLog = {};
    undatedCheckIn = null;
    periodProfile = initialPeriodProfile;
    profile = initialUserProfile;
    reminderSettings = initialReminderSettings;
    progressEntries = [];
    completedSteps = {};
    wishlistIds = {};
    productAiComments = {};
    aiQuestion = '';
    aiPlan = _fallbackPlan().plan;
    chatMessages = [];
    _persist();
    notifyListeners();
  }

  Future<void> _cancelReminders() async {
    try {
      await _reminderService.cancelAll();
    } catch (_) {
      reminderError =
          'Planlı hatırlatmalar iptal edilemedi; cihazın bildirim ayarlarından kapatabilirsin.';
    }
  }

  String exportLocalDataJson() {
    const encoder = JsonEncoder.withIndent('  ');
    final summary = dataVaultSummary;
    return encoder.convert({
      'schemaVersion': 'luma-local-export-v1',
      'exportedAt': DateTime.now().toIso8601String(),
      'privacyNote': summary.privacyNote,
      'summary': {
        'title': summary.title,
        'totalRecords': summary.totalRecords,
        'sections': summary.sections
            .map(
              (section) => {
                'label': section.label,
                'count': section.count,
                'description': section.description,
              },
            )
            .toList(),
      },
      'data': _localDataJson(),
    });
  }

  Future<DataImportResult> importLocalDataJson(String raw) async {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return const DataImportResult(
          isSuccess: false,
          message: 'Bu yedek geçerli bir Luma veri dosyası değil.',
        );
      }
      final root = Map<String, dynamic>.from(decoded);
      if (root['schemaVersion'] != 'luma-local-export-v1') {
        return const DataImportResult(
          isSuccess: false,
          message: 'Bu yedek geçerli Luma export formatında değil.',
        );
      }
      final rawData = root['data'];
      if (rawData is! Map) {
        return const DataImportResult(
          isSuccess: false,
          message: 'Yedek içinde geri yüklenecek veri bulunamadı.',
        );
      }
      final data = Map<String, dynamic>.from(rawData);
      if (_isNewerSchema(data)) {
        return const DataImportResult(
          isSuccess: false,
          message:
              'Bu yedek uygulamanın daha yeni bir sürümüyle alınmış; mevcut veriye dokunulmadı.',
        );
      }
      // Parsed completely first: a damaged backup changes nothing.
      _applyState(_parseState(data));
      aiPlan ??= _fallbackPlan().plan;
      await _persist();
      notifyListeners();
      return DataImportResult(
        isSuccess: true,
        message: '${dataVaultSummary.totalRecords} kayıt geri yüklendi.',
      );
    } catch (_) {
      return const DataImportResult(
        isSuccess: false,
        message:
            'Yedek okunamadı. JSON metnini eksiksiz yapıştırdığından emin ol.',
      );
    }
  }

  String exportStoreListingCopy() => storeLaunchKit.copyText;

  static const reminderPermissionDeniedMessage =
      'Bildirim izni verilmedi, bu yüzden hatırlatmalar kapalı. Açmak için cihaz ayarlarından Luma’ya bildirim izni verip burada yeniden aç.';
  static const reminderFailedMessage =
      'Hatırlatmalar planlanamadı, bu yüzden kapalı. Daha sonra yeniden deneyebilirsin.';

  /// K7: reminders are never shown as on when nothing could be scheduled.
  void _markRemindersOff(String message) {
    reminderSettings = reminderSettings.copyWith(isEnabled: false);
    reminderError = message;
  }

  Future<void> updateReminderSettings(ReminderSettings value) async {
    reminderSettings = value;
    reminderError = null;
    _persist();
    notifyListeners();
    try {
      final scheduled = await _reminderService.scheduleDaily(value);
      if (!scheduled) {
        _markRemindersOff(reminderPermissionDeniedMessage);
        _persist();
        notifyListeners();
      }
    } catch (_) {
      if (value.isEnabled) {
        _markRemindersOff(reminderFailedMessage);
        _persist();
      }
      notifyListeners();
    }
  }

  void toggleRoutineStep(String routineId, String stepId) {
    final key = completionKey(today, routineId, stepId);
    // An undone mark is removed, so it can never be counted later.
    if (completedSteps[key] == true) {
      completedSteps.remove(key);
    } else {
      completedSteps[key] = true;
    }
    _persist();
    notifyListeners();
  }

  bool isStepCompleted(String routineId, String stepId) {
    return completedSteps[completionKey(today, routineId, stepId)] == true;
  }

  /// The single streak value shown everywhere (see [buildStreakDays]).
  int get currentStreak => weeklyInsight.streakDays;

  Product? productById(String? id) {
    if (id == null) return null;
    for (final product in products) {
      if (product.id == id) return product;
    }
    return null;
  }

  /// Skin type is a profile fact (K3), not a daily observation.
  void setSkinType(SkinType value) {
    profile = profile.copyWith(skinType: value, skinTypeChosen: true);
    aiPlan = _fallbackPlan().plan;
    _persist();
    notifyListeners();
  }

  void setSkinFeeling(SkinFeeling value) => _updateCheckIn(
    checkIn.copyWith(skinFeeling: value, skinFeelingChosen: true),
  );

  void setMood(MoodFeeling value) =>
      _updateCheckIn(checkIn.copyWith(mood: value, moodChosen: true));

  void setPeriodFlow(PeriodFlow value) {
    if (!cycleTrackingEnabled) return;
    _updateCheckIn(checkIn.copyWith(periodFlow: value, periodFlowChosen: true));
  }

  void setSkinScore(int value) =>
      _updateCheckIn(checkIn.copyWith(skinScore: value.clamp(0, 5)));

  void setWaterGlasses(int value) =>
      _updateCheckIn(checkIn.copyWith(waterGlasses: value.clamp(0, 12)));

  void setSleepHours(int value) =>
      _updateCheckIn(checkIn.copyWith(sleepHours: value.clamp(0, 12)));

  void setNote(String value) => _updateCheckIn(checkIn.copyWith(note: value));

  void toggleConcern(SkinConcern concern) {
    final concerns = [...checkIn.concerns];
    concerns.contains(concern)
        ? concerns.remove(concern)
        : concerns.add(concern);
    _updateCheckIn(checkIn.copyWith(concerns: concerns));
  }

  void moveLastPeriodStart(int days) {
    if (!cycleTrackingEnabled) return;
    final date =
        (periodProfile.lastStartDate.isEmpty
                ? DateTime.now()
                : parseDateKey(periodProfile.lastStartDate))
            .add(Duration(days: days));
    periodProfile = periodProfile.copyWith(lastStartDate: todayKey(date));
    _persist();
    notifyListeners();
  }

  void setLastPeriodToday() {
    if (!cycleTrackingEnabled) return;
    periodProfile = periodProfile.copyWith(lastStartDate: todayKey());
    checkIn = checkIn.copyWith(
      periodFlow: PeriodFlow.medium,
      periodFlowChosen: true,
    );
    _persist();
    notifyListeners();
  }

  void adjustCycleLength(int delta) {
    periodProfile = periodProfile.copyWith(
      cycleLength: (periodProfile.cycleLength + delta).clamp(21, 40),
    );
    _persist();
    notifyListeners();
  }

  /// Updates the text filter over products already on the device. Typing never sends a
  /// network request (K6); use [submitCatalogSearch].
  void setCatalogQuery(String value) {
    catalogQuery = value;
    catalogVisibleLimit = 48;
    notifyListeners();
  }

  /// Sends the current search term to Open Beauty Facts. Runs only on an explicit user
  /// action (search button or keyboard "Ara"). Terms shorter than
  /// [minCatalogSearchLength], a repeat of the last term, or a request while one is
  /// running do nothing. Returns true when a request was sent.
  Future<bool> submitCatalogSearch() async {
    final term = catalogQuery.trim();
    if (term.length < minCatalogSearchLength) return false;
    if (isLiveSearchLoading) return false;
    if (term == lastSubmittedCatalogSearch && liveSearchError == null) {
      return false;
    }
    lastSubmittedCatalogSearch = term;
    await _runLiveSearch(term);
    return true;
  }

  void setCatalogCategory(ProductCategory? value) {
    catalogCategory = value;
    catalogVisibleLimit = 48;
    notifyListeners();
  }

  void setCatalogImageQuality(ProductImageQuality? value) {
    catalogImageQuality = value;
    catalogVisibleLimit = 48;
    notifyListeners();
  }

  void loadMoreCatalogProducts() {
    catalogVisibleLimit += 48;
    notifyListeners();
  }

  Future<void> preloadCatalogPool() async {
    if (_catalogPoolPreloaded ||
        liveProducts.isNotEmpty ||
        isLiveSearchLoading) {
      return;
    }
    _catalogPoolPreloaded = true;
    isLiveSearchLoading = true;
    isCloudCatalogLoading = true;
    cloudCatalogError = null;
    notifyListeners();
    try {
      cloudCatalogProducts = await _firebaseCatalogSource
          .fetchCatalogProducts();
    } catch (error) {
      cloudCatalogError =
          'Bulut katalog şu an alınamadı; yerel seçki gösteriliyor.';
    } finally {
      isCloudCatalogLoading = false;
      notifyListeners();
    }
    try {
      liveProducts = await _openBeautyFactsService.search(
        'skincare',
        pageSize: 24,
      );
    } catch (_) {
      liveSearchError = null;
    } finally {
      isLiveSearchLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshCloudCatalog() async {
    if (isCloudCatalogLoading) return;
    isCloudCatalogLoading = true;
    cloudCatalogError = null;
    notifyListeners();
    try {
      cloudCatalogProducts = await _firebaseCatalogSource
          .fetchCatalogProducts();
    } catch (_) {
      cloudCatalogError =
          'Bulut katalog şu an alınamadı; yerel seçki gösteriliyor.';
    } finally {
      isCloudCatalogLoading = false;
      notifyListeners();
    }
  }

  Future<CatalogProduct?> lookupBarcodeProduct(String barcode) async {
    final code = barcode.replaceAll(RegExp(r'[^0-9]'), '');
    if (code.length < 6) {
      barcodeLookupError = 'Barkod en az 6 rakam olmalı.';
      lastBarcodeProduct = null;
      notifyListeners();
      return null;
    }
    isBarcodeLookupLoading = true;
    barcodeLookupError = null;
    lastBarcodeProduct = null;
    notifyListeners();
    try {
      await _loadCloudCatalogForBarcode();
      final catalogProduct = _catalogProductForBarcode(code);
      if (catalogProduct != null) {
        lastBarcodeProduct = catalogProduct;
        notifyListeners();
        return catalogProduct;
      }
      final product = await _openBeautyFactsService.lookupBarcode(code);
      if (product == null) {
        barcodeLookupError =
            'Bu barkodu açık ürün verisinde bulamadım. Ürünü elle ekleyebilirsin.';
        return null;
      }
      lastBarcodeProduct = product;
      liveProducts = [
        product,
        ...liveProducts.where((item) => item.id != product.id),
      ];
      return product;
    } catch (error) {
      barcodeLookupError =
          'Barkod araması yapılamadı. İnterneti kontrol edip tekrar dene veya ürünü elle ekle.';
      return null;
    } finally {
      isBarcodeLookupLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadCloudCatalogForBarcode() async {
    if (cloudCatalogProducts.isNotEmpty || _catalogPoolPreloaded) return;
    try {
      final products = await _firebaseCatalogSource.fetchCatalogProducts();
      if (products.isNotEmpty) {
        cloudCatalogProducts = products;
      }
    } catch (_) {
      // Barcode lookup keeps the open-data fallback even when cloud catalog is unavailable.
    }
  }

  CatalogProduct? _catalogProductForBarcode(String code) {
    for (final product in _allCatalogProducts) {
      final matches = product.barcodes.any(
        (barcode) => barcode.replaceAll(RegExp(r'[^0-9]'), '') == code,
      );
      if (matches) return product;
    }
    return null;
  }

  void toggleWishlist(CatalogProduct product) {
    wishlistIds.contains(product.id)
        ? wishlistIds.remove(product.id)
        : wishlistIds.add(product.id);
    _persist();
    notifyListeners();
  }

  bool isWishlisted(String productId) => wishlistIds.contains(productId);

  CatalogProduct? catalogById(String? id) {
    if (id == null) return null;
    for (final product in bundledSampleProducts) {
      if (product.id == id) return product;
    }
    for (final product in liveProducts) {
      if (product.id == id) return product;
    }
    for (final product in cloudCatalogProducts) {
      if (product.id == id) return product;
    }
    // K8: shelf items added from the bundled lists in earlier versions keep their
    // unverified labels; they are never turned into the user's own record below.
    for (final product in verifiedCatalogProducts) {
      if (product.id == id) return product;
    }
    return null;
  }

  CatalogProduct catalogFromProduct(Product product) {
    final existing = catalogById(product.catalogId);
    if (existing != null) return existing;
    return CatalogProduct(
      id: product.catalogId ?? product.id,
      brand: product.brand,
      name: product.name,
      category: product.category,
      active: product.active,
      usage: product.usage,
      rank: product.rank ?? 999,
      // K6: no invented score, price label or store link for shelf products.
      score: 0,
      reviewCount: 0,
      priceLabel: '',
      sourceName: product.sourceName ?? 'Senin girdiğin bilgi',
      sourceUrl: product.sourceUrl,
      imageUrl: product.imageUrl,
      shade: product.shade,
      tags: const ['dolap'],
      concerns: _concernsForProduct(product),
      // K8.1: only the user's own entry has labels from its named source (the
      // user). For a product an outside source named, only the identity (name,
      // brand, barcode) comes from there; its category and content note may
      // have been chosen or edited on the shelf, so they stay unverified.
      labelsFromSource: product.sourceName == null,
    );
  }

  ProductCompatibilityInsight productInsight(CatalogProduct product) {
    return buildProductCompatibilityInsight(
      product: product,
      ownedProducts: products,
      routines: routines,
      checkIn: checkIn,
      cycleStatus: cycleStatus,
      aiComment: productAiComments[product.id],
    );
  }

  List<CatalogProduct> alternativesFor(CatalogProduct product) {
    return recommendedAlternativesForProduct(
      product: product,
      catalog: catalogProducts.isEmpty
          ? bundledSampleProducts
          : catalogProducts,
      ownedProducts: products,
      checkIn: checkIn,
      cycleStatus: cycleStatus,
    );
  }

  /// Adds a catalog product to the shelf. A product whose source gave no category needs
  /// [category] chosen by the user (K6); without it nothing is added.
  bool addCatalogProduct(CatalogProduct product, {ProductCategory? category}) {
    if (products.any((item) => item.catalogId == product.id)) return false;
    if (!product.categoryKnown && category == null) return false;
    final source = category == null
        ? product
        : product.copyWith(category: category, categoryKnown: true);
    products = [Product.fromCatalog(source, todayKey()), ...products];
    _persist();
    notifyListeners();
    return true;
  }

  /// Refreshes the short product note. It is always produced by the local rule engine;
  /// nothing leaves the device.
  Future<void> refreshProductAiComment(CatalogProduct product) async {
    productAiError = null;
    productAiComments = {
      ...productAiComments,
      product.id: productInsight(product).summary,
    };
    _persist();
    notifyListeners();
  }

  void copyRoutineTemplate(RoutineTemplate template) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final routine = Routine(
      id: 'template-${template.id}-$timestamp',
      title: template.title,
      time: template.time,
      tone: template.tone,
      scheduleDays: List<RoutineDay>.from(RoutineDay.values),
      steps: template.steps
          .asMap()
          .entries
          .map(
            (entry) => RoutineStep(
              id: 'template-step-$timestamp-${entry.key}',
              label: entry.value,
            ),
          )
          .toList(),
    );
    saveRoutine(routine);
  }

  void addManualProduct({
    required String name,
    required String brand,
    required ProductCategory category,
    required RoutineTime usage,
    required String active,
    String? openedAt,
    int? paoMonths,
  }) {
    // Unique even for two adds in the same millisecond, so editing or
    // deleting one product never touches another.
    final base = 'manual-${DateTime.now().millisecondsSinceEpoch}';
    final taken = products.map((product) => product.id).toSet();
    var id = base;
    for (var n = 2; taken.contains(id); n++) {
      id = '$base-$n';
    }
    final validOpened = isValidDateKey(openedAt) ? openedAt : null;
    final validPao = paoMonths != null && paoMonths > 0 ? paoMonths : null;
    products = [
      Product(
        id: id,
        name: name.trim().isEmpty ? 'Yeni ürün' : name.trim(),
        brand: brand.trim().isEmpty ? 'Markasız' : brand.trim(),
        category: category,
        // No invented description: an empty note stays empty (K5).
        active: active.trim(),
        usage: usage,
        isFavorite: false,
        isRunningLow: false,
        // Optional; only what the user entered, never a generated default.
        openedAt: validOpened,
        periodAfterOpeningMonths: validPao,
        openedAtVerified: validOpened != null,
        paoVerified: validPao != null,
        shade: productShades[products.length % productShades.length],
      ),
      ...products,
    ];
    _persist();
    notifyListeners();
  }

  void toggleProductFavorite(String id) => _updateProduct(
    id,
    (product) => product.copyWith(isFavorite: !product.isFavorite),
  );

  void toggleProductRunningLow(String id) => _updateProduct(
    id,
    (product) => product.copyWith(isRunningLow: !product.isRunningLow),
  );

  bool get hasDemoData =>
      products.any((product) => demoProductIds.contains(product.id)) ||
      routines.any((routine) => demoRoutineIds.contains(routine.id));

  /// Adds the optional, labelled demo closet and routines (never overwrites the user's own).
  void loadDemoData() {
    final knownProducts = products.map((product) => product.id).toSet();
    final knownRoutines = routines.map((routine) => routine.id).toSet();
    products = [
      ...products,
      ...demoProducts.where((product) => !knownProducts.contains(product.id)),
    ];
    routines = [
      ...routines,
      ...demoRoutines.where((routine) => !knownRoutines.contains(routine.id)),
    ];
    aiPlan = _fallbackPlan().plan;
    _persist();
    notifyListeners();
  }

  /// Removes only the demo items; anything the user added stays.
  void removeDemoData() {
    products = products
        .where((product) => !demoProductIds.contains(product.id))
        .toList();
    routines = routines
        .where((routine) => !demoRoutineIds.contains(routine.id))
        .toList();
    routines = routines
        .map(
          (routine) => routine.copyWith(
            steps: routine.steps
                .map(
                  (step) => demoProductIds.contains(step.productId)
                      ? step.copyWith(clearProductId: true)
                      : step,
                )
                .toList(),
          ),
        )
        .toList();
    completedSteps.removeWhere(
      (key, _) => demoRoutineIds.any((id) => key.contains(':$id:')),
    );
    wishlistIds.removeWhere(demoProductIds.contains);
    aiPlan = _fallbackPlan().plan;
    _persist();
    notifyListeners();
  }

  void removeProduct(String id) {
    products = products.where((product) => product.id != id).toList();
    routines = routines
        .map(
          (routine) => routine.copyWith(
            steps: routine.steps
                .map(
                  (step) => step.productId == id
                      ? step.copyWith(clearProductId: true)
                      : step,
                )
                .toList(),
          ),
        )
        .toList();
    _persist();
    notifyListeners();
  }

  /// Sets the opening date the user entered, or clears it (null). A value
  /// entered here counts as confirmed. Routines and history are untouched.
  void setProductOpenedAt(String id, String? date) {
    if (date != null && !isValidDateKey(date)) return;
    _updateProduct(
      id,
      (product) => date == null
          ? product.copyWith(clearOpenedAt: true)
          : product.copyWith(openedAt: date, openedAtVerified: true),
    );
  }

  /// Sets the period after opening in months, or clears it (null).
  void setProductPao(String id, int? months) {
    if (months != null && (months < 1 || months > 60)) return;
    _updateProduct(
      id,
      (product) => months == null
          ? product.copyWith(clearPao: true)
          : product.copyWith(
              periodAfterOpeningMonths: months,
              paoVerified: true,
            ),
    );
  }

  /// The user checked the stored (older, unverified) values and keeps them.
  void confirmProductShelfLife(String id) {
    _updateProduct(
      id,
      (product) => product.copyWith(
        openedAtVerified: isValidDateKey(product.openedAt),
        paoVerified: product.periodAfterOpeningMonths != null,
      ),
    );
  }

  void saveRoutine(Routine routine) {
    final index = routines.indexWhere((item) => item.id == routine.id);
    routines = index == -1
        ? [routine, ...routines]
        : [
            for (var i = 0; i < routines.length; i++)
              i == index ? routine : routines[i],
          ];
    _persist();
    notifyListeners();
  }

  void deleteRoutine(String id) {
    routines = routines.where((routine) => routine.id != id).toList();
    // Past check marks are history: they stay when a routine is removed.
    _persist();
    notifyListeners();
  }

  void reorderRoutineStep(String routineId, int oldIndex, int newIndex) {
    final routine = routines.where((item) => item.id == routineId).firstOrNull;
    if (routine == null) return;
    final steps = [...routine.steps];
    if (newIndex > oldIndex) newIndex -= 1;
    final item = steps.removeAt(oldIndex);
    steps.insert(newIndex, item);
    saveRoutine(routine.copyWith(steps: steps));
  }

  void setAiQuestion(String value) {
    // K6: free-text questions are off in V1; nothing typed is stored.
    if (!AppEdition.freeTextCoachEnabled) return;
    aiQuestion = value;
    notifyListeners();
  }

  /// Deletes only the legacy entry whose date is unknown (K7), after the user
  /// confirmed it. Dated history is untouched.
  void deleteUndatedCheckIn() {
    if (undatedCheckIn == null) return;
    undatedCheckIn = null;
    _persist();
    notifyListeners();
  }

  /// Deletes only the stored chat history, after the user confirmed it in the UI.
  void clearChatHistory() {
    if (chatMessages.isEmpty) return;
    chatMessages = [];
    _persist();
    notifyListeners();
  }

  Future<void> refreshAiPlan() async {
    // K6: with free-text chat off, the plan still refreshes from local rules, but no
    // question or chat message is added and earlier history stays as it is.
    if (!AppEdition.freeTextCoachEnabled) {
      aiQuestion = '';
      aiError = null;
      aiPlan = _fallbackPlan().plan;
      _persist();
      notifyListeners();
      return;
    }
    final question = aiQuestion.trim();
    if (question.isNotEmpty) {
      chatMessages = [
        ...chatMessages,
        ChatMessage(
          id: 'user-${DateTime.now().millisecondsSinceEpoch}',
          text: question,
          isUser: true,
          timestamp: DateTime.now(),
        ),
      ];
      aiQuestion = '';
    }

    isAiLoading = true;
    aiError = null;
    notifyListeners();
    try {
      final AiResponse aiResponse;

      if (AppEdition.onDeviceModelEnabled && isGemmaInstalled) {
        aiResponse = await _gemmaService.getChatResponse(chatMessages);
      } else {
        aiResponse = _fallbackPlan();
      }

      if (aiResponse.requiresPlanUpdate && aiResponse.plan != null) {
        aiPlan = aiResponse.plan;
      }

      chatMessages = [
        ...chatMessages,
        ChatMessage(
          id: 'ai-${DateTime.now().millisecondsSinceEpoch}',
          text: aiResponse.message,
          isUser: false,
          timestamp: DateTime.now(),
          plan: aiResponse.requiresPlanUpdate ? aiResponse.plan : null,
        ),
      ];
    } catch (error) {
      aiError = '$error';
      final fallbackResponse = _fallbackPlan();
      aiPlan = fallbackResponse.plan;
      chatMessages = [
        ...chatMessages,
        ChatMessage(
          id: 'ai-error-${DateTime.now().millisecondsSinceEpoch}',
          text: fallbackResponse.message,
          isUser: false,
          timestamp: DateTime.now(),
          plan: fallbackResponse.plan,
        ),
      ];
    } finally {
      isAiLoading = false;
      _persist();
      notifyListeners();
    }
  }

  /// Shown when the V1 gate blocks a new progress photo.
  static const progressPhotosDisabledMessage =
      'Yeni fotoğraf ekleme bu sürümde kapalı. Mevcut kayıtların yerinde duruyor.';

  Future<bool> addProgressPhoto(ImageSource source, {String note = ''}) async {
    // V1 gate: no permission request, no picker, no file copy. Existing entries stay.
    if (!AppEdition.progressPhotosEnabled) {
      progressPhotoError = progressPhotosDisabledMessage;
      notifyListeners();
      return false;
    }
    isProgressPhotoLoading = true;
    progressPhotoError = null;
    notifyListeners();
    try {
      if (source == ImageSource.camera) {
        final status = await Permission.camera.request();
        if (status.isPermanentlyDenied || status.isDenied) {
          progressPhotoError =
              'Kamera izni gerekiyor. Lütfen Ayarlar > Luma üzerinden izin verin.';
          await openAppSettings();
          return false;
        }
      } else if (source == ImageSource.gallery) {
        final status = await Permission.photos.request();
        if (status.isPermanentlyDenied || status.isDenied) {
          progressPhotoError =
              'Galeri izni gerekiyor. Lütfen Ayarlar > Luma üzerinden izin verin.';
          await openAppSettings();
          return false;
        }
      }
      final path = await _progressPhotoService.pickAndStore(source);
      if (path == null) return false;
      final entry = SkinProgressEntry(
        id: 'progress-${DateTime.now().millisecondsSinceEpoch}',
        date: today,
        imagePath: path,
        skinScore: checkIn.skinScore,
        concerns: checkIn.concerns,
        note: note.trim().isEmpty ? checkIn.note : note.trim(),
        cyclePhase: cycleStatus.phase,
      );
      progressEntries = [entry, ...progressEntries].take(80).toList();
      aiPlan = _fallbackPlan().plan;
      _persist();
      return true;
    } catch (error) {
      progressPhotoError = source == ImageSource.camera
          ? 'Simülatörde kamera açılamayabilir. Galeriden seçmeyi deneyebilirsin.'
          : 'Fotoğraf seçilemedi. İzinleri kontrol edip tekrar dene.';
      return false;
    } finally {
      isProgressPhotoLoading = false;
      notifyListeners();
    }
  }

  void removeProgressEntry(String id) {
    for (final entry in progressEntries.where((entry) => entry.id == id)) {
      unawaited(_progressPhotoService.deleteStoredPhoto(entry.imagePath));
    }
    progressEntries = progressEntries.where((entry) => entry.id != id).toList();
    aiPlan = _fallbackPlan().plan;
    _persist();
    notifyListeners();
  }

  void _updateCheckIn(DailyCheckIn value) {
    _storeToday(value);
    aiPlan = _fallbackPlan().plan;
    _persist();
    notifyListeners();
  }

  void _updateProduct(String id, Product Function(Product product) update) {
    products = products
        .map((product) => product.id == id ? update(product) : product)
        .toList();
    _persist();
    notifyListeners();
  }

  Future<void> _runLiveSearch(String query) async {
    final term = query.trim();
    if (term.length < minCatalogSearchLength) {
      liveProducts = [];
      liveSearchError = null;
      notifyListeners();
      return;
    }

    isLiveSearchLoading = true;
    liveSearchError = null;
    final requestQuery = term;
    notifyListeners();
    try {
      final results = await _openBeautyFactsService.search(
        requestQuery,
        pageSize: 60,
      );
      if (catalogQuery.trim() != requestQuery) return;
      liveProducts = results;
    } catch (error) {
      if (catalogQuery.trim() != requestQuery) return;
      liveSearchError = '$error';
    } finally {
      if (catalogQuery.trim() == requestQuery) {
        isLiveSearchLoading = false;
        notifyListeners();
      }
    }
  }

  AiResponse _fallbackPlan() {
    return buildLocalAiAdvisorPlan(
      audit: routineAudit,
      checkIn: checkIn,
      cycleStatus: cycleStatus,
      products: products,
      question: aiQuestion,
      chatHistory: chatMessages,
    );
  }

  /// Items of a stored list. Anything that is not a list of objects is an
  /// error, so a damaged record is never half-loaded and later saved smaller.
  static List<Map<String, dynamic>> _objectList(Object? value) {
    if (value == null) return const [];
    if (value is! List) throw const FormatException('Liste bekleniyordu');
    return value.map((item) {
      if (item is! Map) throw const FormatException('Nesne bekleniyordu');
      return Map<String, dynamic>.from(item);
    }).toList();
  }

  static Map<String, dynamic>? _optionalObject(Object? value) {
    if (value == null) return null;
    if (value is! Map) throw const FormatException('Nesne bekleniyordu');
    return Map<String, dynamic>.from(value);
  }

  /// Parses a whole record without touching the controller. Throws if any
  /// part is damaged; nothing is applied in that case.
  _SavedState _parseState(Map<String, dynamic> json) {
    final rawCheckIn = _optionalObject(json['checkIn']);
    final rawPeriod = _optionalObject(json['periodProfile']);
    final rawProfile = _optionalObject(json['profile']);
    final rawReminder = _optionalObject(json['reminderSettings']);
    final rawAiPlan = _optionalObject(json['aiPlan']);
    final rawWishlist = json['wishlistIds'];
    if (rawWishlist != null &&
        (rawWishlist is! List || rawWishlist.any((id) => id is! String))) {
      throw const FormatException('İstek listesi okunamadı');
    }

    // Dated daily log (schema 2). A missing or invalid date is damage.
    final log = <String, DailyCheckIn>{};
    for (final raw in _objectList(json['dailyLog'])) {
      final date = raw['date'];
      if (!isValidDateKey(date)) {
        throw const FormatException('Günlük kaydın tarihi okunamadı');
      }
      log[date as String] = _dayEntry(DailyCheckIn.fromJson(raw));
    }
    final rawUndated = _optionalObject(json['undatedCheckIn']);
    var undated = rawUndated == null
        ? null
        : _dayEntry(DailyCheckIn.fromJson(rawUndated));

    // Older records (schema 1) hold a single check-in. It moves into the log
    // under its own date; without a valid date it is kept undated, never
    // given today's (or any invented) date.
    final legacy = rawCheckIn == null
        ? null
        : DailyCheckIn.fromJson(rawCheckIn);
    if (legacy != null) {
      final entry = _dayEntry(legacy);
      if (entry.hasInput) {
        final date = rawCheckIn!['date'];
        if (isValidDateKey(date)) {
          log.putIfAbsent(date as String, () => entry.copyWith(date: date));
        } else {
          undated ??= entry;
        }
      }
    }

    var parsedProfile = rawProfile == null
        ? initialUserProfile.copyWith(
            skinType: legacy?.skinType ?? initialUserProfile.skinType,
            skinTypeChosen: legacy?.skinTypeChosen ?? false,
            onboardingCompleted: true,
          )
        : UserProfile.fromJson(rawProfile);
    // A skin type chosen only in the old daily check-in moves to the profile.
    if (legacy != null &&
        legacy.skinTypeChosen &&
        !parsedProfile.skinTypeChosen) {
      parsedProfile = parsedProfile.copyWith(
        skinType: legacy.skinType,
        skinTypeChosen: true,
      );
    }
    if (!parsedProfile.tracksCycle) {
      log.updateAll((_, entry) => entry.withoutCycleData());
      log.removeWhere((_, entry) => !entry.hasInput);
      undated = undated?.withoutCycleData();
      if (undated != null && !undated.hasInput) undated = null;
    }

    // Routine history (schema 3). Older records have none: it starts on the
    // first save after loading, and earlier days keep an unknown plan.
    final history = _objectList(
      json['routineHistory'],
    ).map(RoutineVersion.fromJson).toList();
    final rawStart = json['routineHistoryStart'];
    if (rawStart != null && !isValidDateKey(rawStart)) {
      throw const FormatException('Rutin geçmişi başlangıcı okunamadı');
    }
    if (history.isNotEmpty && rawStart == null) {
      throw const FormatException('Rutin geçmişi başlangıcı eksik');
    }

    return _SavedState(
      products: _objectList(
        json['products'],
      ).map(Product.fromJson).map(_withoutLegacyPlaceholder).toList(),
      routines: _objectList(json['routines']).map(Routine.fromJson).toList(),
      routineHistory: history,
      routineHistoryStart: rawStart as String?,
      dailyLog: log,
      undatedCheckIn: undated,
      periodProfile: rawPeriod == null
          ? periodProfile
          : PeriodProfile.fromJson(rawPeriod),
      profile: parsedProfile,
      reminderSettings: rawReminder == null
          ? reminderSettings
          : ReminderSettings.fromJson(rawReminder),
      // Entries are kept even when their photo file is missing (for example
      // after an app-folder move); the image widget shows a placeholder.
      progressEntries: _objectList(
        json['progressEntries'],
      ).map(SkinProgressEntry.fromJson).toList(),
      completedSteps: Map<String, bool>.from(
        json['completedSteps'] as Map? ?? const {},
      ),
      wishlistIds: ((rawWishlist as List?) ?? const []).cast<String>().toSet(),
      productAiComments: Map<String, String>.from(
        json['productAiComments'] as Map? ?? const {},
      ),
      aiPlan: rawAiPlan == null
          ? aiPlan
          : AiAdvisorPlan.fromJson(rawAiPlan, isFallback: true),
      chatMessages: _objectList(
        json['chatMessages'],
      ).map(ChatMessage.fromJson).toList(),
    );
  }

  /// Older versions stored "Nazik formül" for manual products without a
  /// note. It was never verified, so it is removed (K5). Catalog products and
  /// any other text are kept as they are.
  static Product _withoutLegacyPlaceholder(Product product) =>
      product.catalogId == null &&
          product.id.startsWith('manual-') &&
          product.active == Product.legacyActivePlaceholder
      ? product.copyWith(active: '')
      : product;

  /// A day entry as stored: skin type lives in the profile.
  static DailyCheckIn _dayEntry(DailyCheckIn value) => value.copyWith(
    skinType: initialCheckIn().skinType,
    skinTypeChosen: false,
  );

  void _applyState(_SavedState state) {
    products = state.products;
    routines = state.routines;
    routineHistory = state.routineHistory;
    routineHistoryStart = state.routineHistoryStart;
    dailyLog = state.dailyLog;
    undatedCheckIn = state.undatedCheckIn;
    periodProfile = state.periodProfile;
    profile = state.profile;
    reminderSettings = state.reminderSettings;
    progressEntries = state.progressEntries;
    completedSteps = state.completedSteps;
    wishlistIds = state.wishlistIds;
    productAiComments = state.productAiComments;
    aiPlan = state.aiPlan;
    chatMessages = state.chatMessages;
  }

  Future<void> _persist() async {
    // During recovery the original record must stay exactly as it is.
    if (needsRecovery) return;
    _syncRoutineHistory();
    final box = LumaStorage.box;
    if (box == null) return;
    await box.put(_storageKey, jsonEncode(_localDataJson()));
  }

  Map<String, dynamic> _localDataJson() {
    return {
      'schemaVersion': dataSchemaVersion,
      'products': products.map((product) => product.toJson()).toList(),
      'routines': routines.map((routine) => routine.toJson()).toList(),
      'routineHistory': routineHistory.map((v) => v.toJson()).toList(),
      'routineHistoryStart': ?routineHistoryStart,
      'dailyLog': [for (final entry in dailyHistory) entry.toLogJson()],
      if (undatedCheckIn != null) 'undatedCheckIn': undatedCheckIn!.toLogJson(),
      'periodProfile': periodProfile.toJson(),
      'profile': profile.toJson(),
      'reminderSettings': reminderSettings.toJson(),
      'progressEntries': progressEntries
          .map((entry) => entry.toJson())
          .toList(),
      'completedSteps': completedSteps,
      'wishlistIds': wishlistIds.toList(),
      'aiPlan': aiPlan?.toJson(),
      'productAiComments': productAiComments,
      'chatMessages': chatMessages.map((m) => m.toJson()).toList(),
    };
  }

  List<SkinConcern> _concernsForProduct(Product product) {
    // K6: word-start matching on the user's own name and ingredient note only.
    final text = '${product.name} ${product.active}';
    bool has(List<String> terms) => containsAnyIngredientTerm(text, terms);
    return [
      if (has(['salicylic', 'bha'])) SkinConcern.siyahNokta,
      if (has(['acne', 'akne'])) SkinConcern.sivilce,
      if (has(['ceramide', 'panthenol', 'cica'])) SkinConcern.hassasiyet,
      if (has(['hyaluronic', 'glycerin'])) SkinConcern.kuruluk,
      if (product.category == ProductCategory.eye) SkinConcern.gozAlti,
    ];
  }

  Future<void> _checkGemmaStatus() async {
    // The optional on-device model is hidden in the portfolio edition: do not touch it.
    if (!AppEdition.onDeviceModelEnabled) return;
    isGemmaInstalled = await _gemmaService.isModelInstalled;
    notifyListeners();
  }

  Future<void> downloadGemmaModel() async {
    if (isGemmaDownloading || !AppEdition.onDeviceModelEnabled) return;

    isGemmaDownloading = true;
    gemmaDownloadProgress = 0.0;
    gemmaDownloadError = null;
    notifyListeners();

    try {
      await _gemmaService.downloadModel(
        onProgress: (progress) {
          gemmaDownloadProgress = progress;
          notifyListeners();
        },
      );
      isGemmaInstalled = true;
    } catch (e) {
      debugPrint('Gemma indirme hatası: $e');
      gemmaDownloadError = "İndirme başarısız: $e";
    } finally {
      isGemmaDownloading = false;
      notifyListeners();
    }
  }
}

/// A fully parsed saved record, applied to the controller in one step.
class _SavedState {
  const _SavedState({
    required this.products,
    required this.routines,
    required this.routineHistory,
    required this.routineHistoryStart,
    required this.dailyLog,
    required this.undatedCheckIn,
    required this.periodProfile,
    required this.profile,
    required this.reminderSettings,
    required this.progressEntries,
    required this.completedSteps,
    required this.wishlistIds,
    required this.productAiComments,
    required this.aiPlan,
    required this.chatMessages,
  });

  final List<Product> products;
  final List<Routine> routines;
  final List<RoutineVersion> routineHistory;
  final String? routineHistoryStart;
  final Map<String, DailyCheckIn> dailyLog;
  final DailyCheckIn? undatedCheckIn;
  final PeriodProfile periodProfile;
  final UserProfile profile;
  final ReminderSettings reminderSettings;
  final List<SkinProgressEntry> progressEntries;
  final Map<String, bool> completedSteps;
  final Set<String> wishlistIds;
  final Map<String, String> productAiComments;
  final AiAdvisorPlan? aiPlan;
  final List<ChatMessage> chatMessages;
}
