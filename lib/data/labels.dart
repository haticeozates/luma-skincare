import '../models/luma_models.dart';

const skinTypeLabels = {
  SkinType.karma: 'Karma',
  SkinType.kuru: 'Kuru',
  SkinType.yagli: 'Yağlı',
  SkinType.hassas: 'Hassas',
};

const concernLabels = {
  SkinConcern.sivilce: 'Sivilce',
  SkinConcern.siyahNokta: 'Siyah nokta',
  SkinConcern.kuruluk: 'Kuruluk',
  SkinConcern.hassasiyet: 'Hassasiyet',
  SkinConcern.gozAlti: 'Göz altı',
  SkinConcern.isiltisiz: 'Işıltısız',
};

const skinFeelingLabels = {
  SkinFeeling.sakin: 'Sakin',
  SkinFeeling.parlak: 'Parlak',
  SkinFeeling.yagli: 'Yağlı',
  SkinFeeling.gergin: 'Gergin',
  SkinFeeling.kizarik: 'Kızarık',
  SkinFeeling.puf: 'Şiş/puf',
};

const moodLabels = {
  MoodFeeling.iyi: 'İyi',
  MoodFeeling.yorgun: 'Yorgun',
  MoodFeeling.stresli: 'Stresli',
  MoodFeeling.enerjik: 'Enerjik',
  MoodFeeling.duygusal: 'Duygusal',
  MoodFeeling.agrili: 'Ağrılı',
};

const periodFlowLabels = {
  PeriodFlow.none: 'Regl değilim',
  PeriodFlow.spotting: 'Lekelenme',
  PeriodFlow.light: 'Hafif',
  PeriodFlow.medium: 'Orta',
  PeriodFlow.heavy: 'Yoğun',
};

const categoryLabels = {
  ProductCategory.cleanser: 'Temizleyici',
  ProductCategory.toner: 'Tonik',
  ProductCategory.serum: 'Serum',
  ProductCategory.moisturizer: 'Nemlendirici',
  ProductCategory.spf: 'Güneş kremi',
  ProductCategory.mask: 'Maske',
  ProductCategory.eye: 'Göz bakımı',
  ProductCategory.exfoliant: 'Peeling',
};

const routineTimeLabels = {
  RoutineTime.morning: 'Sabah',
  RoutineTime.night: 'Akşam',
  RoutineTime.both: 'Sabah/Akşam',
};

const weekdayLabels = {
  RoutineDay.mon: 'Pzt',
  RoutineDay.tue: 'Sal',
  RoutineDay.wed: 'Çar',
  RoutineDay.thu: 'Per',
  RoutineDay.fri: 'Cum',
  RoutineDay.sat: 'Cmt',
  RoutineDay.sun: 'Paz',
};

const routineGoalLabels = {
  RoutineGoal.glow: 'Işıltı',
  RoutineGoal.acneControl: 'Sivilce/gözenek',
  RoutineGoal.barrierRepair: 'Bariyer onarımı',
  RoutineGoal.consistency: 'Düzen kazanmak',
};

const sensitivityLevelLabels = {
  SensitivityLevel.low: 'Düşük',
  SensitivityLevel.medium: 'Orta',
  SensitivityLevel.high: 'Yüksek',
};

const cyclePhaseLabels = {
  CyclePhase.period: 'Regl',
  CyclePhase.follicular: 'Foliküler',
  CyclePhase.ovulation: 'Ovulasyon',
  CyclePhase.luteal: 'Luteal',
};

const purchasePriorityLabels = {
  PurchasePriority.high: 'Öncelikli',
  PurchasePriority.medium: 'İyi tamamlayıcı',
  PurchasePriority.low: 'Şimdilik şart değil',
  PurchasePriority.caution: 'Dikkatli kullan',
};

const productShades = [
  '#F4C7CF',
  '#C7D8CE',
  '#DDEAF0',
  '#EFD5A6',
  '#D9CEE8',
  '#F0DED0',
];
