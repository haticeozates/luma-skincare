enum SkinType { karma, kuru, yagli, hassas }

enum SkinConcern {
  sivilce,
  siyahNokta,
  kuruluk,
  hassasiyet,
  gozAlti,
  isiltisiz,
}

enum SkinFeeling { sakin, parlak, yagli, gergin, kizarik, puf }

enum MoodFeeling { iyi, yorgun, stresli, enerjik, duygusal, agrili }

enum PeriodFlow { none, spotting, light, medium, heavy }

enum ProductCategory {
  cleanser,
  toner,
  serum,
  moisturizer,
  spf,
  mask,
  eye,
  exfoliant,
}

enum RoutineTime { morning, night, both }

enum RoutineDay { mon, tue, wed, thu, fri, sat, sun }

enum RoutineTone { rose, sage }

enum CyclePhase { period, follicular, ovulation, luteal }

enum RoutineGoal { glow, acneControl, barrierRepair, consistency }

enum SensitivityLevel { low, medium, high }

enum PurchasePriority { high, medium, low, caution }

enum DailyRiskLevel { steady, focused, careful }

enum ReadinessStatus { pass, warning, blocker }

enum ProductImageQuality { official, verified, openData, fallback }

T _enumFromJson<T extends Enum>(List<T> values, String? value, T fallback) {
  if (value == null) return fallback;
  return values.firstWhere(
    (item) => item.name == value || _wireName(item) == value,
    orElse: () => fallback,
  );
}

String _wireName(Enum item) {
  if (item is SkinConcern) {
    return switch (item) {
      SkinConcern.siyahNokta => 'siyah_nokta',
      SkinConcern.gozAlti => 'goz_alti',
      _ => item.name,
    };
  }
  return item.name;
}

List<T> _enumListFromJson<T extends Enum>(List<T> values, Object? raw) {
  if (raw is! List) return [];
  return raw
      .whereType<String>()
      .map((value) => _enumFromJson(values, value, values.first))
      .toList();
}

List<String> _stringListFromJson(Object? raw) {
  if (raw is String) {
    final value = raw.trim();
    return value.isEmpty ? const [] : [value];
  }
  if (raw is! List) return const [];
  return raw
      .map((item) => item.toString().trim())
      .where((item) => item.isNotEmpty)
      .toList(growable: false);
}

ProductImageQuality _inferImageQuality({
  required String? imageUrl,
  required String? sourceName,
  required List<String> tags,
}) {
  final hasImage = imageUrl != null && imageUrl.trim().isNotEmpty;
  if (!hasImage) return ProductImageQuality.fallback;
  final source = (sourceName ?? '').toLowerCase();
  final normalizedTags = tags.map((tag) => tag.toLowerCase()).toSet();
  if (source.contains('open beauty facts') ||
      normalizedTags.contains('açık veri')) {
    return ProductImageQuality.openData;
  }
  if (source.contains('official') ||
      source.contains('brand') ||
      normalizedTags.contains('official')) {
    return ProductImageQuality.official;
  }
  return ProductImageQuality.verified;
}

class CatalogProduct {
  const CatalogProduct({
    required this.id,
    required this.brand,
    required this.name,
    required this.category,
    required this.active,
    required this.usage,
    required this.rank,
    required this.score,
    required this.reviewCount,
    required this.priceLabel,
    required this.sourceName,
    this.sourceUrl,
    this.priceRange,
    this.lastVerifiedAt,
    this.storeLinks = const [],
    this.imageUrl,
    this.barcodes = const [],
    ProductImageQuality? imageQuality,
    this.imageSourceName,
    this.imageSourceUrl,
    required this.shade,
    required this.tags,
    required this.concerns,
    this.categoryKnown = true,
    this.labelsFromSource = false,
  }) : _imageQuality = imageQuality;

  final String id;
  final String brand;
  final String name;
  final ProductCategory category;
  final String active;
  final RoutineTime usage;
  final int rank;
  final double score;
  final int reviewCount;
  final String priceLabel;
  final String sourceName;
  final String? sourceUrl;
  final String? priceRange;
  final String? lastVerifiedAt;
  final List<StoreLink> storeLinks;
  final String? imageUrl;
  final List<String> barcodes;
  final ProductImageQuality? _imageQuality;
  final String? imageSourceName;
  final String? imageSourceUrl;
  final String shade;
  final List<String> tags;
  final List<SkinConcern> concerns;

  /// False when the source gave no usable category (K6). [category] then holds only a
  /// placeholder and must not be shown or used as a fact.
  final bool categoryKnown;

  /// True when category and ingredient note were taken directly from the source record
  /// (an Open Beauty Facts answer) or from the user's own shelf entry (K7). False for the
  /// bundled list, whose labels were written by hand and never checked: they are shown
  /// as "doğrulanmamış" and are not used for any compatibility or safety note.
  final bool labelsFromSource;

  /// Category usable for rules: known and not a hand-written, unchecked label.
  bool get hasTrustedCategory => categoryKnown && labelsFromSource;

  /// Ingredient note usable for rules (see [labelsFromSource]).
  bool get hasTrustedActive => hasKnownActive && labelsFromSource;

  /// True when the source gave a real ingredient note (K6). Missing data reads "Bilinmiyor".
  bool get hasKnownActive {
    final text = active.trim();
    return text.isNotEmpty && text != Product.legacyActivePlaceholder;
  }

  List<StoreLink> get availableStoreLinks =>
      storeLinks.where((link) => link.isUsable).toList(growable: false);

  StoreLink? get primaryStoreLink => availableStoreLinks.firstOrNull;

  bool get hasPurchaseLinks => availableStoreLinks.isNotEmpty;

  ProductImageQuality get imageQuality {
    return _imageQuality ??
        _inferImageQuality(
          imageUrl: imageUrl,
          sourceName: sourceName,
          tags: tags,
        );
  }

  bool get hasVerifiedImage {
    return imageUrl != null &&
        imageUrl!.trim().isNotEmpty &&
        (imageQuality == ProductImageQuality.official ||
            imageQuality == ProductImageQuality.verified);
  }

  String get imageQualityLabel {
    return switch (imageQuality) {
      ProductImageQuality.official => 'Resmi görsel',
      ProductImageQuality.verified => 'Yerel görsel',
      ProductImageQuality.openData => 'Açık veri',
      ProductImageQuality.fallback => 'Görsel yok',
    };
  }

  String get imageQualityNote {
    return switch (imageQuality) {
      ProductImageQuality.official =>
        'Görsel resmi marka veya lisanslı katalog kaynağından.',
      ProductImageQuality.verified =>
        'Görsel uygulamanın yerel listesinden; kaynağı ayrıca doğrulanmadı.',
      ProductImageQuality.openData =>
        'Görsel açık ürün verisinden geliyor; kalite değişebilir.',
      ProductImageQuality.fallback =>
        'Bu ürün için görsel yok; yerine Luma’nın kendi yer tutucu çizimi gösteriliyor.',
    };
  }

  CatalogProduct copyWith({
    String? id,
    String? brand,
    String? name,
    ProductCategory? category,
    String? active,
    RoutineTime? usage,
    int? rank,
    double? score,
    int? reviewCount,
    String? priceLabel,
    String? sourceName,
    String? sourceUrl,
    String? priceRange,
    String? lastVerifiedAt,
    List<StoreLink>? storeLinks,
    String? imageUrl,
    List<String>? barcodes,
    ProductImageQuality? imageQuality,
    String? imageSourceName,
    String? imageSourceUrl,
    String? shade,
    List<String>? tags,
    List<SkinConcern>? concerns,
    bool? categoryKnown,
    bool? labelsFromSource,
  }) {
    return CatalogProduct(
      id: id ?? this.id,
      brand: brand ?? this.brand,
      name: name ?? this.name,
      category: category ?? this.category,
      active: active ?? this.active,
      usage: usage ?? this.usage,
      rank: rank ?? this.rank,
      score: score ?? this.score,
      reviewCount: reviewCount ?? this.reviewCount,
      priceLabel: priceLabel ?? this.priceLabel,
      sourceName: sourceName ?? this.sourceName,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      priceRange: priceRange ?? this.priceRange,
      lastVerifiedAt: lastVerifiedAt ?? this.lastVerifiedAt,
      storeLinks: storeLinks ?? this.storeLinks,
      imageUrl: imageUrl ?? this.imageUrl,
      barcodes: barcodes ?? this.barcodes,
      imageQuality: imageQuality ?? this.imageQuality,
      imageSourceName: imageSourceName ?? this.imageSourceName,
      imageSourceUrl: imageSourceUrl ?? this.imageSourceUrl,
      shade: shade ?? this.shade,
      tags: tags ?? this.tags,
      concerns: concerns ?? this.concerns,
      categoryKnown: categoryKnown ?? this.categoryKnown,
      labelsFromSource: labelsFromSource ?? this.labelsFromSource,
    );
  }

  factory CatalogProduct.fromJson(Map<String, dynamic> json) {
    return CatalogProduct(
      id: json['id'] as String,
      brand: json['brand'] as String,
      name: json['name'] as String,
      category: _enumFromJson(
        ProductCategory.values,
        json['category'] as String?,
        ProductCategory.cleanser,
      ),
      active: json['active'] as String? ?? '',
      usage: _enumFromJson(
        RoutineTime.values,
        json['usage'] as String?,
        RoutineTime.both,
      ),
      rank: (json['rank'] as num?)?.toInt() ?? 0,
      score: (json['score'] as num?)?.toDouble() ?? 0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ?? 0,
      priceLabel: json['priceLabel'] as String? ?? '',
      sourceName: json['sourceName'] as String? ?? 'Open Beauty Facts',
      sourceUrl: json['sourceUrl'] as String?,
      priceRange: json['priceRange'] as String?,
      lastVerifiedAt: json['lastVerifiedAt'] as String?,
      storeLinks: (json['storeLinks'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => StoreLink.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      imageUrl: json['imageUrl'] as String?,
      barcodes: _stringListFromJson(json['barcodes']),
      imageQuality: _enumFromJson(
        ProductImageQuality.values,
        json['imageQuality'] as String?,
        _inferImageQuality(
          imageUrl: json['imageUrl'] as String?,
          sourceName: json['sourceName'] as String?,
          tags:
              (json['tags'] as List?)?.whereType<String>().toList() ?? const [],
        ),
      ),
      imageSourceName: json['imageSourceName'] as String?,
      imageSourceUrl: json['imageSourceUrl'] as String?,
      shade: json['shade'] as String? ?? '#F4C7CF',
      tags: (json['tags'] as List?)?.whereType<String>().toList() ?? const [],
      concerns: _enumListFromJson(SkinConcern.values, json['concerns']),
      categoryKnown:
          json['categoryKnown'] as bool? ??
          ProductCategory.values.any((value) => value.name == json['category']),
      labelsFromSource: json['labelsFromSource'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'brand': brand,
    'name': name,
    'category': category.name,
    'categoryKnown': categoryKnown,
    'labelsFromSource': labelsFromSource,
    'active': active,
    'usage': usage.name,
    'rank': rank,
    'score': score,
    'reviewCount': reviewCount,
    'priceLabel': priceLabel,
    'sourceName': sourceName,
    'sourceUrl': sourceUrl,
    'priceRange': priceRange,
    'lastVerifiedAt': lastVerifiedAt,
    'storeLinks': storeLinks.map((link) => link.toJson()).toList(),
    'imageUrl': imageUrl,
    'barcodes': barcodes,
    'imageQuality': imageQuality.name,
    'imageSourceName': imageSourceName,
    'imageSourceUrl': imageSourceUrl,
    'shade': shade,
    'tags': tags,
    'concerns': concerns.map(_wireName).toList(),
  };
}

class StoreLink {
  const StoreLink({
    required this.merchantName,
    required this.url,
    required this.affiliateSource,
    required this.priceLabel,
    required this.isActive,
  });

  final String merchantName;
  final String url;
  final String affiliateSource;
  final String priceLabel;
  final bool isActive;

  bool get isUsable => isActive && url.trim().startsWith('http');

  factory StoreLink.fromJson(Map<String, dynamic> json) {
    return StoreLink(
      merchantName: json['merchantName'] as String? ?? 'Mağaza',
      url: json['url'] as String? ?? '',
      affiliateSource: json['affiliateSource'] as String? ?? 'manual',
      priceLabel: json['priceLabel'] as String? ?? 'Fiyat değişebilir',
      isActive: json['isActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
    'merchantName': merchantName,
    'url': url,
    'affiliateSource': affiliateSource,
    'priceLabel': priceLabel,
    'isActive': isActive,
  };
}

class Product {
  const Product({
    required this.id,
    this.catalogId,
    required this.name,
    required this.brand,
    required this.category,
    required this.active,
    required this.usage,
    required this.isFavorite,
    required this.isRunningLow,
    this.rank,
    this.score,
    this.sourceName,
    this.sourceUrl,
    this.priceRange,
    this.lastVerifiedAt,
    this.storeLinks = const [],
    this.imageUrl,
    this.openedAt,
    this.periodAfterOpeningMonths,
    this.openedAtVerified = false,
    this.paoVerified = false,
    required this.shade,
  });

  /// Placeholder that older app versions stored for manual products without
  /// an ingredient note. It is not a verified description (K5).
  static const legacyActivePlaceholder = 'Nazik formül';

  final String id;
  final String? catalogId;
  final String name;
  final String brand;
  final ProductCategory category;
  final String active;
  final RoutineTime usage;
  final bool isFavorite;
  final bool isRunningLow;
  final int? rank;
  final double? score;
  final String? sourceName;
  final String? sourceUrl;
  final String? priceRange;
  final String? lastVerifiedAt;
  final List<StoreLink> storeLinks;
  final String? imageUrl;

  /// Opening date (YYYY-MM-DD) and period after opening are optional. Null
  /// means "unknown"; the app never fills them in by itself (K5).
  final String? openedAt;
  final int? periodAfterOpeningMonths;

  /// True only when the user entered or confirmed the value. Values from
  /// older records (often generated automatically) load as unverified and are
  /// never used for a definite expiry warning.
  final bool openedAtVerified;
  final bool paoVerified;
  final String shade;

  /// Expiry can be stated only from user-confirmed opening date and PAO.
  bool get hasVerifiedShelfLife =>
      isValidDateKey(openedAt) &&
      periodAfterOpeningMonths != null &&
      openedAtVerified &&
      paoVerified;

  Product copyWith({
    String? id,
    String? catalogId,
    String? name,
    String? brand,
    ProductCategory? category,
    String? active,
    RoutineTime? usage,
    bool? isFavorite,
    bool? isRunningLow,
    int? rank,
    double? score,
    String? sourceName,
    String? sourceUrl,
    String? priceRange,
    String? lastVerifiedAt,
    List<StoreLink>? storeLinks,
    String? imageUrl,
    String? openedAt,
    int? periodAfterOpeningMonths,
    bool? openedAtVerified,
    bool? paoVerified,
    String? shade,
    bool clearProductId = false,
    bool clearOpenedAt = false,
    bool clearPao = false,
  }) {
    return Product(
      id: id ?? this.id,
      catalogId: clearProductId ? null : catalogId ?? this.catalogId,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      category: category ?? this.category,
      active: active ?? this.active,
      usage: usage ?? this.usage,
      isFavorite: isFavorite ?? this.isFavorite,
      isRunningLow: isRunningLow ?? this.isRunningLow,
      rank: rank ?? this.rank,
      score: score ?? this.score,
      sourceName: sourceName ?? this.sourceName,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      priceRange: priceRange ?? this.priceRange,
      lastVerifiedAt: lastVerifiedAt ?? this.lastVerifiedAt,
      storeLinks: storeLinks ?? this.storeLinks,
      imageUrl: imageUrl ?? this.imageUrl,
      openedAt: clearOpenedAt ? null : openedAt ?? this.openedAt,
      periodAfterOpeningMonths: clearPao
          ? null
          : periodAfterOpeningMonths ?? this.periodAfterOpeningMonths,
      openedAtVerified: clearOpenedAt
          ? false
          : openedAtVerified ?? this.openedAtVerified,
      paoVerified: clearPao ? false : paoVerified ?? this.paoVerified,
      shade: shade ?? this.shade,
    );
  }

  factory Product.fromCatalog(CatalogProduct product, String todayKey) {
    return Product(
      id: 'shelf-${product.id}',
      catalogId: product.id,
      name: product.name,
      brand: product.brand,
      category: product.category,
      active: product.active,
      usage: product.usage,
      // K6: a catalog position is not a user preference, and catalog scores, prices
      // and store links are not verified, so none of them is copied to the shelf.
      isFavorite: false,
      isRunningLow: false,
      rank: product.rank,
      sourceName: product.sourceName,
      sourceUrl: product.sourceUrl,
      imageUrl: product.imageUrl,
      // Adding a product does not mean it was opened today, and the PAO
      // printed on the jar is not known: both stay unknown until entered.
      shade: product.shade,
    );
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] as String,
      catalogId: json['catalogId'] as String?,
      name: json['name'] as String,
      brand: json['brand'] as String,
      category: _enumFromJson(
        ProductCategory.values,
        json['category'] as String?,
        ProductCategory.cleanser,
      ),
      active: json['active'] as String? ?? '',
      usage: _enumFromJson(
        RoutineTime.values,
        json['usage'] as String?,
        RoutineTime.both,
      ),
      isFavorite: json['isFavorite'] as bool? ?? false,
      isRunningLow: json['isRunningLow'] as bool? ?? false,
      rank: (json['rank'] as num?)?.toInt(),
      score: (json['score'] as num?)?.toDouble(),
      sourceName: json['sourceName'] as String?,
      sourceUrl: json['sourceUrl'] as String?,
      priceRange: json['priceRange'] as String?,
      lastVerifiedAt: json['lastVerifiedAt'] as String?,
      storeLinks: (json['storeLinks'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => StoreLink.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      imageUrl: json['imageUrl'] as String?,
      // Kept exactly as stored; an unreadable date is treated as unknown.
      openedAt: json['openedAt'] as String?,
      periodAfterOpeningMonths: (json['periodAfterOpeningMonths'] as num?)
          ?.toInt(),
      // Missing flags = older record whose values may have been generated.
      openedAtVerified: json['openedAtVerified'] as bool? ?? false,
      paoVerified: json['paoVerified'] as bool? ?? false,
      shade: json['shade'] as String? ?? '#F4C7CF',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'catalogId': catalogId,
    'name': name,
    'brand': brand,
    'category': category.name,
    'active': active,
    'usage': usage.name,
    'isFavorite': isFavorite,
    'isRunningLow': isRunningLow,
    'rank': rank,
    'score': score,
    'sourceName': sourceName,
    'sourceUrl': sourceUrl,
    'priceRange': priceRange,
    'lastVerifiedAt': lastVerifiedAt,
    'storeLinks': storeLinks.map((link) => link.toJson()).toList(),
    'imageUrl': imageUrl,
    'openedAt': openedAt,
    'periodAfterOpeningMonths': periodAfterOpeningMonths,
    'openedAtVerified': openedAtVerified,
    'paoVerified': paoVerified,
    'shade': shade,
  };
}

class RoutineStep {
  const RoutineStep({required this.id, required this.label, this.productId});

  final String id;
  final String label;
  final String? productId;

  RoutineStep copyWith({
    String? id,
    String? label,
    String? productId,
    bool clearProductId = false,
  }) {
    return RoutineStep(
      id: id ?? this.id,
      label: label ?? this.label,
      productId: clearProductId ? null : productId ?? this.productId,
    );
  }

  factory RoutineStep.fromJson(Map<String, dynamic> json) {
    return RoutineStep(
      id: json['id'] as String,
      label: json['label'] as String,
      productId: json['productId'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'productId': productId,
  };
}

class Routine {
  const Routine({
    required this.id,
    required this.title,
    required this.time,
    required this.tone,
    required this.scheduleDays,
    required this.steps,
  });

  final String id;
  final String title;
  final RoutineTime time;
  final RoutineTone tone;
  final List<RoutineDay> scheduleDays;
  final List<RoutineStep> steps;

  Routine copyWith({
    String? id,
    String? title,
    RoutineTime? time,
    RoutineTone? tone,
    List<RoutineDay>? scheduleDays,
    List<RoutineStep>? steps,
  }) {
    return Routine(
      id: id ?? this.id,
      title: title ?? this.title,
      time: time ?? this.time,
      tone: tone ?? this.tone,
      scheduleDays: scheduleDays ?? this.scheduleDays,
      steps: steps ?? this.steps,
    );
  }

  factory Routine.fromJson(Map<String, dynamic> json) {
    return Routine(
      id: json['id'] as String,
      title: json['title'] as String,
      time: _enumFromJson(
        RoutineTime.values,
        json['time'] as String?,
        RoutineTime.night,
      ),
      tone: _enumFromJson(
        RoutineTone.values,
        json['tone'] as String?,
        RoutineTone.sage,
      ),
      scheduleDays: _enumListFromJson(RoutineDay.values, json['scheduleDays']),
      steps: (json['steps'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => RoutineStep.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'time': time.name,
    'tone': tone.name,
    'scheduleDays': scheduleDays.map((day) => day.name).toList(),
    'steps': steps.map((step) => step.toJson()).toList(),
  };
}

class DailyCheckIn {
  const DailyCheckIn({
    required this.date,
    required this.skinType,
    required this.skinFeeling,
    required this.mood,
    required this.periodFlow,
    required this.concerns,
    required this.skinScore,
    required this.waterGlasses,
    required this.sleepHours,
    required this.note,
    this.skinTypeChosen = false,
    this.skinFeelingChosen = false,
    this.moodChosen = false,
    this.periodFlowChosen = false,
  });

  /// The enum fields below always hold a value so older code keeps working, but
  /// they only count as the user's real answer when the matching `…Chosen` flag
  /// is true. Nothing is pre-selected on screen and no default is shown as fact.
  final bool skinTypeChosen;
  final bool skinFeelingChosen;
  final bool moodChosen;
  final bool periodFlowChosen;

  final String date;
  final SkinType skinType;
  final SkinFeeling skinFeeling;
  final MoodFeeling mood;
  final PeriodFlow periodFlow;
  final List<SkinConcern> concerns;
  final int skinScore;
  final int waterGlasses;
  final int sleepHours;
  final String note;

  /// True when the user has entered anything today (a chosen option, concern,
  /// score, water, sleep or note). Untouched defaults do not count. Skin type
  /// is a profile fact (K3/K4), so choosing it is not a daily observation.
  bool get hasInput =>
      skinFeelingChosen ||
      moodChosen ||
      periodFlowChosen ||
      concerns.isNotEmpty ||
      skinScore > 0 ||
      waterGlasses > 0 ||
      sleepHours > 0 ||
      note.trim().isNotEmpty;

  DailyCheckIn copyWith({
    String? date,
    SkinType? skinType,
    SkinFeeling? skinFeeling,
    MoodFeeling? mood,
    PeriodFlow? periodFlow,
    List<SkinConcern>? concerns,
    int? skinScore,
    int? waterGlasses,
    int? sleepHours,
    String? note,
    bool? skinTypeChosen,
    bool? skinFeelingChosen,
    bool? moodChosen,
    bool? periodFlowChosen,
  }) {
    return DailyCheckIn(
      skinTypeChosen: skinTypeChosen ?? this.skinTypeChosen,
      skinFeelingChosen: skinFeelingChosen ?? this.skinFeelingChosen,
      moodChosen: moodChosen ?? this.moodChosen,
      periodFlowChosen: periodFlowChosen ?? this.periodFlowChosen,
      date: date ?? this.date,
      skinType: skinType ?? this.skinType,
      skinFeeling: skinFeeling ?? this.skinFeeling,
      mood: mood ?? this.mood,
      periodFlow: periodFlow ?? this.periodFlow,
      concerns: concerns ?? this.concerns,
      skinScore: skinScore ?? this.skinScore,
      waterGlasses: waterGlasses ?? this.waterGlasses,
      sleepHours: sleepHours ?? this.sleepHours,
      note: note ?? this.note,
    );
  }

  factory DailyCheckIn.fromJson(Map<String, dynamic> json) {
    return DailyCheckIn(
      date: json['date'] as String? ?? todayKey(),
      skinType: _enumFromJson(
        SkinType.values,
        json['skinType'] as String?,
        SkinType.karma,
      ),
      skinFeeling: _enumFromJson(
        SkinFeeling.values,
        json['skinFeeling'] as String?,
        SkinFeeling.sakin,
      ),
      mood: _enumFromJson(
        MoodFeeling.values,
        json['mood'] as String?,
        MoodFeeling.iyi,
      ),
      periodFlow: _enumFromJson(
        PeriodFlow.values,
        json['periodFlow'] as String?,
        PeriodFlow.none,
      ),
      concerns: _enumListFromJson(SkinConcern.values, json['concerns']),
      skinScore: (json['skinScore'] as num?)?.toInt() ?? 0,
      waterGlasses: (json['waterGlasses'] as num?)?.toInt() ?? 0,
      sleepHours: (json['sleepHours'] as num?)?.toInt() ?? 0,
      note: json['note'] as String? ?? '',
      skinTypeChosen: json['skinTypeChosen'] as bool? ?? false,
      skinFeelingChosen: json['skinFeelingChosen'] as bool? ?? false,
      moodChosen: json['moodChosen'] as bool? ?? false,
      periodFlowChosen: json['periodFlowChosen'] as bool? ?? false,
    );
  }

  /// Daily-log form: skin type is a profile fact, so it is not stored per day.
  Map<String, dynamic> toLogJson() => toJson()
    ..remove('skinType')
    ..remove('skinTypeChosen');

  /// The same day's entry without cycle fields (used when tracking is off).
  DailyCheckIn withoutCycleData() => DailyCheckIn(
    date: date,
    skinType: skinType,
    skinFeeling: skinFeeling,
    mood: mood,
    periodFlow: PeriodFlow.none,
    concerns: concerns,
    skinScore: skinScore,
    waterGlasses: waterGlasses,
    sleepHours: sleepHours,
    note: note,
    skinTypeChosen: skinTypeChosen,
    skinFeelingChosen: skinFeelingChosen,
    moodChosen: moodChosen,
  );

  bool get hasCycleData => periodFlowChosen || periodFlow != PeriodFlow.none;

  Map<String, dynamic> toJson() => {
    'skinTypeChosen': skinTypeChosen,
    'skinFeelingChosen': skinFeelingChosen,
    'moodChosen': moodChosen,
    'periodFlowChosen': periodFlowChosen,
    'date': date,
    'skinType': skinType.name,
    'skinFeeling': skinFeeling.name,
    'mood': mood.name,
    'periodFlow': periodFlow.name,
    'concerns': concerns.map(_wireName).toList(),
    'skinScore': skinScore,
    'waterGlasses': waterGlasses,
    'sleepHours': sleepHours,
    'note': note,
  };
}

class PeriodProfile {
  const PeriodProfile({required this.lastStartDate, required this.cycleLength});

  final String lastStartDate;
  final int cycleLength;

  PeriodProfile copyWith({String? lastStartDate, int? cycleLength}) {
    return PeriodProfile(
      lastStartDate: lastStartDate ?? this.lastStartDate,
      cycleLength: cycleLength ?? this.cycleLength,
    );
  }

  factory PeriodProfile.fromJson(Map<String, dynamic> json) {
    return PeriodProfile(
      lastStartDate: json['lastStartDate'] as String? ?? todayKey(),
      cycleLength: (json['cycleLength'] as num?)?.toInt() ?? 28,
    );
  }

  Map<String, dynamic> toJson() => {
    'lastStartDate': lastStartDate,
    'cycleLength': cycleLength,
  };
}

class CycleStatus {
  const CycleStatus({
    required this.dayOfCycle,
    required this.phase,
    required this.phaseLabel,
    required this.summary,
    required this.skinNote,
  });

  final int dayOfCycle;
  final CyclePhase phase;
  final String phaseLabel;
  final String summary;
  final String skinNote;
}

class RoutineAudit {
  const RoutineAudit({
    required this.score,
    required this.title,
    required this.summary,
    required this.strengths,
    required this.gaps,
    required this.cautions,
  });

  final int score;
  final String title;
  final String summary;
  final List<String> strengths;
  final List<String> gaps;
  final List<String> cautions;
}

class AiAdvisorPlan {
  const AiAdvisorPlan({
    required this.title,
    required this.confidence,
    required this.context,
    required this.morningProtocol,
    required this.eveningProtocol,
    required this.avoidTonight,
    required this.shoppingStrategy,
    required this.suggestedProductIds,
    required this.weeklyMission,
    required this.isFallback,
  });

  final String title;
  final int confidence;
  final String context;
  final List<String> morningProtocol;
  final List<String> eveningProtocol;
  final List<String> avoidTonight;
  final String shoppingStrategy;
  final List<String> suggestedProductIds;
  final String weeklyMission;
  final bool isFallback;

  AiAdvisorPlan copyWith({bool? isFallback}) {
    return AiAdvisorPlan(
      title: title,
      confidence: confidence,
      context: context,
      morningProtocol: morningProtocol,
      eveningProtocol: eveningProtocol,
      avoidTonight: avoidTonight,
      shoppingStrategy: shoppingStrategy,
      suggestedProductIds: suggestedProductIds,
      weeklyMission: weeklyMission,
      isFallback: isFallback ?? this.isFallback,
    );
  }

  factory AiAdvisorPlan.fromJson(
    Map<String, dynamic> json, {
    bool isFallback = false,
  }) {
    List<String> list(String key) =>
        (json[key] as List?)?.whereType<String>().toList() ?? const [];
    return AiAdvisorPlan(
      title: json['title'] as String? ?? 'Luma AI planı',
      confidence: (json['confidence'] as num?)?.toInt() ?? 72,
      context: json['context'] as String? ?? '',
      morningProtocol: list('morningProtocol'),
      eveningProtocol: list('eveningProtocol'),
      avoidTonight: list('avoidTonight'),
      shoppingStrategy: json['shoppingStrategy'] as String? ?? '',
      suggestedProductIds: list('suggestedProductIds'),
      weeklyMission: json['weeklyMission'] as String? ?? '',
      isFallback: isFallback,
    );
  }

  Map<String, dynamic> toJson() => {
    'title': title,
    'confidence': confidence,
    'context': context,
    'morningProtocol': morningProtocol,
    'eveningProtocol': eveningProtocol,
    'avoidTonight': avoidTonight,
    'shoppingStrategy': shoppingStrategy,
    'suggestedProductIds': suggestedProductIds,
    'weeklyMission': weeklyMission,
  };
}

class AiResponse {
  const AiResponse({
    required this.message,
    required this.requiresPlanUpdate,
    this.plan,
  });

  final String message;
  final bool requiresPlanUpdate;
  final AiAdvisorPlan? plan;

  factory AiResponse.fromJson(Map<String, dynamic> json) {
    return AiResponse(
      message: json['message'] as String,
      requiresPlanUpdate: json['requiresPlanUpdate'] as bool,
      plan: json['plan'] != null
          ? AiAdvisorPlan.fromJson(Map<String, dynamic>.from(json['plan']))
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'message': message,
    'requiresPlanUpdate': requiresPlanUpdate,
    'plan': plan?.toJson(),
  };
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.plan,
  });

  final String id;
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final AiAdvisorPlan? plan;

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as String,
      text: json['text'] as String,
      isUser: json['isUser'] as bool,
      timestamp: DateTime.parse(json['timestamp'] as String),
      plan: json['plan'] != null
          ? AiAdvisorPlan.fromJson(Map<String, dynamic>.from(json['plan']))
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'text': text,
    'isUser': isUser,
    'timestamp': timestamp.toIso8601String(),
    'plan': plan?.toJson(),
  };
}

class UserProfile {
  const UserProfile({
    required this.name,
    required this.skinType,
    required this.goals,
    required this.sensitivityLevel,
    required this.tracksCycle,
    required this.onboardingCompleted,
    this.skinTypeChosen = false,
    this.sensitivityChosen = false,
  });

  /// `skinType` / `sensitivityLevel` hold a value for older code, but count as the
  /// user's answer only when these flags are true. Empty `goals` = not chosen.
  final bool skinTypeChosen;
  final bool sensitivityChosen;

  final String name;
  final SkinType skinType;
  final List<RoutineGoal> goals;
  final SensitivityLevel sensitivityLevel;
  final bool tracksCycle;
  final bool onboardingCompleted;

  UserProfile copyWith({
    String? name,
    SkinType? skinType,
    List<RoutineGoal>? goals,
    SensitivityLevel? sensitivityLevel,
    bool? tracksCycle,
    bool? onboardingCompleted,
    bool? skinTypeChosen,
    bool? sensitivityChosen,
  }) {
    return UserProfile(
      skinTypeChosen: skinTypeChosen ?? this.skinTypeChosen,
      sensitivityChosen: sensitivityChosen ?? this.sensitivityChosen,
      name: name ?? this.name,
      skinType: skinType ?? this.skinType,
      goals: goals ?? this.goals,
      sensitivityLevel: sensitivityLevel ?? this.sensitivityLevel,
      tracksCycle: tracksCycle ?? this.tracksCycle,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
    );
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      name: json['name'] as String? ?? '',
      skinType: _enumFromJson(
        SkinType.values,
        json['skinType'] as String?,
        SkinType.karma,
      ),
      goals: _enumListFromJson(RoutineGoal.values, json['goals']),
      sensitivityLevel: _enumFromJson(
        SensitivityLevel.values,
        json['sensitivityLevel'] as String?,
        SensitivityLevel.medium,
      ),
      tracksCycle: json['tracksCycle'] as bool? ?? false,
      onboardingCompleted: json['onboardingCompleted'] as bool? ?? false,
      // Profiles saved before these flags existed went through onboarding.
      skinTypeChosen:
          json['skinTypeChosen'] as bool? ??
          (json['onboardingCompleted'] as bool? ?? false),
      sensitivityChosen:
          json['sensitivityChosen'] as bool? ??
          (json['onboardingCompleted'] as bool? ?? false),
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'skinType': skinType.name,
    'goals': goals.map((goal) => goal.name).toList(),
    'sensitivityLevel': sensitivityLevel.name,
    'tracksCycle': tracksCycle,
    'onboardingCompleted': onboardingCompleted,
    'skinTypeChosen': skinTypeChosen,
    'sensitivityChosen': sensitivityChosen,
  };
}

class ReminderSettings {
  const ReminderSettings({
    required this.isEnabled,
    required this.morningHour,
    required this.morningMinute,
    required this.nightHour,
    required this.nightMinute,
  });

  final bool isEnabled;
  final int morningHour;
  final int morningMinute;
  final int nightHour;
  final int nightMinute;

  ReminderSettings copyWith({
    bool? isEnabled,
    int? morningHour,
    int? morningMinute,
    int? nightHour,
    int? nightMinute,
  }) {
    return ReminderSettings(
      isEnabled: isEnabled ?? this.isEnabled,
      morningHour: morningHour ?? this.morningHour,
      morningMinute: morningMinute ?? this.morningMinute,
      nightHour: nightHour ?? this.nightHour,
      nightMinute: nightMinute ?? this.nightMinute,
    );
  }

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    return ReminderSettings(
      isEnabled: json['isEnabled'] as bool? ?? false,
      morningHour: (json['morningHour'] as num?)?.toInt() ?? 9,
      morningMinute: (json['morningMinute'] as num?)?.toInt() ?? 0,
      nightHour: (json['nightHour'] as num?)?.toInt() ?? 21,
      nightMinute: (json['nightMinute'] as num?)?.toInt() ?? 30,
    );
  }

  Map<String, dynamic> toJson() => {
    'isEnabled': isEnabled,
    'morningHour': morningHour,
    'morningMinute': morningMinute,
    'nightHour': nightHour,
    'nightMinute': nightMinute,
  };
}

class SkinProgressEntry {
  const SkinProgressEntry({
    required this.id,
    required this.date,
    required this.imagePath,
    required this.skinScore,
    required this.concerns,
    required this.note,
    required this.cyclePhase,
  });

  final String id;
  final String date;
  final String imagePath;
  final int skinScore;
  final List<SkinConcern> concerns;
  final String note;
  final CyclePhase cyclePhase;

  SkinProgressEntry copyWith({CyclePhase? cyclePhase}) {
    return SkinProgressEntry(
      id: id,
      date: date,
      imagePath: imagePath,
      skinScore: skinScore,
      concerns: concerns,
      note: note,
      cyclePhase: cyclePhase ?? this.cyclePhase,
    );
  }

  factory SkinProgressEntry.fromJson(Map<String, dynamic> json) {
    return SkinProgressEntry(
      id: json['id'] as String,
      date: json['date'] as String? ?? todayKey(),
      imagePath: json['imagePath'] as String? ?? '',
      skinScore: (json['skinScore'] as num?)?.toInt() ?? 0,
      concerns: _enumListFromJson(SkinConcern.values, json['concerns']),
      note: json['note'] as String? ?? '',
      cyclePhase: _enumFromJson(
        CyclePhase.values,
        json['cyclePhase'] as String?,
        CyclePhase.follicular,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date,
    'imagePath': imagePath,
    'skinScore': skinScore,
    'concerns': concerns.map(_wireName).toList(),
    'note': note,
    'cyclePhase': cyclePhase.name,
  };
}

/// How a day looks for routine tracking (K4). A day without marks is "no
/// record", not a failed day; a day before the routine history starts has an
/// unknown plan and is never filled in.
enum RoutineDayStatus { unknownPlan, noPlan, noRecord, partial, complete }

class RoutineDayStat {
  const RoutineDayStat({
    required this.dateKey,
    required this.status,
    required this.plannedSteps,
    required this.completedSteps,
  });

  final String dateKey;
  final RoutineDayStatus status;
  final int plannedSteps;
  final int completedSteps;

  bool get hasRecord =>
      status == RoutineDayStatus.partial || status == RoutineDayStatus.complete;
}

/// One state of a routine, valid from [effectiveFrom] (YYYY-MM-DD) until the
/// next version of the same routine. A null [routine] means it was deleted
/// from that day on. Past days keep the version that was valid then.
class RoutineVersion {
  const RoutineVersion({
    required this.routineId,
    required this.effectiveFrom,
    this.routine,
  });

  final String routineId;
  final String effectiveFrom;
  final Routine? routine;

  factory RoutineVersion.fromJson(Map<String, dynamic> json) {
    final id = json['routineId'];
    final from = json['effectiveFrom'];
    final raw = json['routine'];
    if (id is! String ||
        !isValidDateKey(from) ||
        (raw != null && raw is! Map)) {
      throw const FormatException('Rutin geçmişi okunamadı');
    }
    final routine = raw == null
        ? null
        : Routine.fromJson(Map<String, dynamic>.from(raw as Map));
    if (routine != null && routine.id != id) {
      throw const FormatException('Rutin geçmişi tutarsız');
    }
    return RoutineVersion(
      routineId: id,
      effectiveFrom: from as String,
      routine: routine,
    );
  }

  Map<String, dynamic> toJson() => {
    'routineId': routineId,
    'effectiveFrom': effectiveFrom,
    'routine': routine?.toJson(),
  };
}

class WeeklyInsight {
  const WeeklyInsight({
    required this.completionRate,
    required this.streakDays,
    required this.bestDayLabel,
    required this.mostCommonConcern,
    required this.suggestedFocus,
    required this.summary,
    this.hasData = true,
    this.routineHasData = true,
    this.plannedSteps = 0,
    this.completedSteps = 0,
    this.recordedRoutineDays = 0,
    this.noRecordDays = 0,
    this.unknownPlanDays = 0,
    this.observationDays = 0,
    this.dayStats = const [],
  });

  /// False when there are no routine marks, daily observations or progress
  /// entries in the window.
  final bool hasData;

  /// Routine tracking and skin observations are measured separately.
  /// [completionRate] only means something when this is true: it is computed
  /// over days that have at least one mark ([recordedRoutineDays]).
  final bool routineHasData;
  final int plannedSteps;
  final int completedSteps;
  final int recordedRoutineDays;

  /// Planned days without any mark. Not counted as failed days.
  final int noRecordDays;

  /// Days before the routine history starts; their plan is not invented.
  final int unknownPlanDays;

  /// Days in the window with a saved skin observation.
  final int observationDays;

  /// The last 7 days, oldest first.
  final List<RoutineDayStat> dayStats;
  final double completionRate;
  final int streakDays;
  final String bestDayLabel;
  final SkinConcern? mostCommonConcern;
  final String suggestedFocus;
  final String summary;
}

class DailyCoachBrief {
  const DailyCoachBrief({
    required this.title,
    required this.primaryAction,
    required this.actionSteps,
    required this.badgeLabel,
    required this.riskLevel,
    required this.supportingNote,
  });

  final String title;
  final String primaryAction;
  final List<String> actionSteps;
  final String badgeLabel;
  final DailyRiskLevel riskLevel;
  final String supportingNote;
}

class WeeklyFocusPlan {
  const WeeklyFocusPlan({
    required this.title,
    required this.summary,
    required this.focusLabel,
    required this.targetLabel,
    required this.targetCompletionRate,
    required this.actions,
    required this.checkpointLabel,
  });

  final String title;
  final String summary;
  final String focusLabel;
  final String targetLabel;
  final double targetCompletionRate;
  final List<String> actions;
  final String checkpointLabel;
}

class ProgressTrendInsight {
  const ProgressTrendInsight({
    required this.title,
    required this.summary,
    required this.scoreDelta,
    required this.recommendedAction,
    required this.confidenceLabel,
  });

  final String title;
  final String summary;
  final int scoreDelta;
  final String recommendedAction;
  final String confidenceLabel;
}

class ShoppingReadiness {
  const ShoppingReadiness({
    required this.title,
    required this.summary,
    required this.priorityCategories,
    required this.skipCategories,
    required this.isReadyToBuy,
  });

  final String title;
  final String summary;
  final List<ProductCategory> priorityCategories;
  final List<ProductCategory> skipCategories;
  final bool isReadyToBuy;
}

class DataVaultSection {
  const DataVaultSection({
    required this.label,
    required this.count,
    required this.description,
  });

  final String label;
  final int count;
  final String description;
}

class DataVaultSummary {
  const DataVaultSummary({
    required this.title,
    required this.summary,
    required this.totalRecords,
    required this.sections,
    required this.privacyNote,
  });

  final String title;
  final String summary;
  final int totalRecords;
  final List<DataVaultSection> sections;
  final String privacyNote;
}

class DataImportResult {
  const DataImportResult({required this.isSuccess, required this.message});

  final bool isSuccess;
  final String message;
}

class ReleaseReadinessItem {
  const ReleaseReadinessItem({
    required this.title,
    required this.detail,
    required this.status,
  });

  final String title;
  final String detail;
  final ReadinessStatus status;
}

class ReleaseReadinessReport {
  const ReleaseReadinessReport({
    required this.title,
    required this.summary,
    required this.percent,
    required this.items,
  });

  final String title;
  final String summary;
  final int percent;
  final List<ReleaseReadinessItem> items;

  List<ReleaseReadinessItem> get blockers =>
      items.where((item) => item.status == ReadinessStatus.blocker).toList();

  List<ReleaseReadinessItem> get warnings =>
      items.where((item) => item.status == ReadinessStatus.warning).toList();
}

class StoreListingDraft {
  const StoreListingDraft({
    required this.appName,
    required this.subtitle,
    required this.shortDescription,
    required this.fullDescription,
    required this.keywords,
    required this.promotionalText,
    required this.screenshotCaptions,
    required this.privacyPolicyDraft,
    required this.supportNote,
  });

  final String appName;
  final String subtitle;
  final String shortDescription;
  final String fullDescription;
  final List<String> keywords;
  final String promotionalText;
  final List<String> screenshotCaptions;
  final String privacyPolicyDraft;
  final String supportNote;
}

class StoreLaunchKit {
  const StoreLaunchKit({
    required this.title,
    required this.summary,
    required this.draft,
    required this.checklist,
  });

  final String title;
  final String summary;
  final StoreListingDraft draft;
  final List<ReleaseReadinessItem> checklist;

  String get copyText {
    return [
      'App adı: ${draft.appName}',
      'Alt başlık: ${draft.subtitle}',
      'Kısa açıklama: ${draft.shortDescription}',
      'Promosyon metni: ${draft.promotionalText}',
      'Anahtar kelimeler: ${draft.keywords.join(', ')}',
      'Uzun açıklama:',
      draft.fullDescription,
      'Ekran görüntüsü metinleri:',
      ...draft.screenshotCaptions.map((caption) => '- $caption'),
      'Gizlilik:',
      draft.privacyPolicyDraft,
      'Destek:',
      draft.supportNote,
    ].join('\n');
  }
}

class IngredientAnalysis {
  const IngredientAnalysis({
    required this.score,
    required this.scoreLabel,
    required this.summary,
    required this.positives,
    required this.cautions,
    required this.routineTips,
    required this.safetyNote,
  });

  final int score;
  final String scoreLabel;
  final String summary;
  final List<String> positives;
  final List<String> cautions;
  final List<String> routineTips;
  final String safetyNote;
}

class ProductCompatibilityInsight {
  const ProductCompatibilityInsight({
    required this.score,
    required this.title,
    required this.summary,
    required this.lumaScoreLabel,
    required this.lumaScoreReason,
    required this.purchasePriority,
    required this.positives,
    required this.cautions,
    required this.routineNotes,
    this.aiComment,
  });

  final int score;
  final String title;
  final String summary;
  final String lumaScoreLabel;
  final String lumaScoreReason;
  final PurchasePriority purchasePriority;
  final List<String> positives;
  final List<String> cautions;
  final List<String> routineNotes;
  final String? aiComment;

  ProductCompatibilityInsight copyWith({String? aiComment}) {
    return ProductCompatibilityInsight(
      score: score,
      title: title,
      summary: summary,
      lumaScoreLabel: lumaScoreLabel,
      lumaScoreReason: lumaScoreReason,
      purchasePriority: purchasePriority,
      positives: positives,
      cautions: cautions,
      routineNotes: routineNotes,
      aiComment: aiComment ?? this.aiComment,
    );
  }
}

class RoutineTemplate {
  const RoutineTemplate({
    required this.id,
    required this.title,
    required this.description,
    required this.time,
    required this.tone,
    required this.goal,
    required this.steps,
    required this.isPremium,
  });

  final String id;
  final String title;
  final String description;
  final RoutineTime time;
  final RoutineTone tone;
  final RoutineGoal goal;
  final List<String> steps;
  final bool isPremium;
}

class PremiumFeature {
  const PremiumFeature({
    required this.title,
    required this.description,
    required this.iconName,
  });

  final String title;
  final String description;
  final String iconName;
}

int defaultPaoMonths(ProductCategory category) {
  return switch (category) {
    ProductCategory.serum ||
    ProductCategory.mask ||
    ProductCategory.eye ||
    ProductCategory.exfoliant => 6,
    _ => 12,
  };
}

/// True for a real calendar date written as YYYY-MM-DD (e.g. not 2026-02-31).
bool isValidDateKey(Object? value) {
  if (value is! String) return false;
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return false;
  final parsed = DateTime.tryParse(value);
  return parsed != null && todayKey(parsed) == value;
}

String todayKey([DateTime? date]) {
  final value = date ?? DateTime.now();
  return '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
}
