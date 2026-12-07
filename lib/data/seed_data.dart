import '../models/luma_models.dart';
import 'labels.dart';

/// A new user starts with an empty closet and no routines.
final initialProducts = <Product>[];
const initialRoutines = <Routine>[];

/// OPTIONAL, clearly labelled demo data. Loaded only when the user asks for it
/// ("Demo verisini yükle") and removable at any time. Not the user's own data.
final demoProducts = <Product>[
  Product(
    id: 'demo-cleanser',
    name: 'Örnek Nazik Temizleyici',
    brand: 'Örnek Marka',
    category: ProductCategory.cleanser,
    active: 'gliserin',
    usage: RoutineTime.both,
    isFavorite: true,
    isRunningLow: false,
    sourceName: 'Luma örnek verisi (sentetik)',
    openedAt: '2026-05-01',
    periodAfterOpeningMonths: 12,
    shade: productShades[1],
  ),
  Product(
    id: 'demo-serum',
    name: 'Örnek Nem Serumu',
    brand: 'Örnek Marka',
    category: ProductCategory.serum,
    active: 'hyaluronik asit, pantenol',
    usage: RoutineTime.night,
    isFavorite: true,
    isRunningLow: false,
    sourceName: 'Luma örnek verisi (sentetik)',
    openedAt: '2026-04-18',
    periodAfterOpeningMonths: 12,
    shade: productShades[2],
  ),
  Product(
    id: 'demo-moisturizer',
    name: 'Örnek Bariyer Kremi',
    brand: 'Örnek Marka',
    category: ProductCategory.moisturizer,
    active: 'seramid, gliserin',
    usage: RoutineTime.both,
    isFavorite: false,
    isRunningLow: true,
    sourceName: 'Luma örnek verisi (sentetik)',
    openedAt: '2026-03-27',
    periodAfterOpeningMonths: 6,
    shade: productShades[0],
  ),
  Product(
    id: 'demo-spf',
    name: 'Örnek Güneş Kremi SPF 50',
    brand: 'Örnek Marka',
    category: ProductCategory.spf,
    active: 'güneş filtreleri, gliserin',
    usage: RoutineTime.morning,
    isFavorite: false,
    isRunningLow: false,
    sourceName: 'Luma örnek verisi (sentetik)',
    openedAt: '2026-05-09',
    periodAfterOpeningMonths: 12,
    shade: productShades[3],
  ),
];

const demoRoutines = <Routine>[
  Routine(
    id: 'morning-soft',
    title: 'Aydınlık sabah',
    time: RoutineTime.morning,
    tone: RoutineTone.rose,
    scheduleDays: RoutineDay.values,
    steps: [
      RoutineStep(
        id: 'm-cleanse',
        label: 'Nazik temizleme',
        productId: 'demo-cleanser',
      ),
      RoutineStep(
        id: 'm-moisturize',
        label: 'Bariyer nemi',
        productId: 'demo-moisturizer',
      ),
      RoutineStep(id: 'm-spf', label: 'Güneş koruması', productId: 'demo-spf'),
    ],
  ),
  Routine(
    id: 'night-reset',
    title: 'Sakin akşam reseti',
    time: RoutineTime.night,
    tone: RoutineTone.sage,
    scheduleDays: RoutineDay.values,
    steps: [
      RoutineStep(
        id: 'n-cleanse',
        label: 'Günü temizle',
        productId: 'demo-cleanser',
      ),
      RoutineStep(
        id: 'n-serum',
        label: 'Gözenek odağı',
        productId: 'demo-serum',
      ),
      RoutineStep(
        id: 'n-moisturize',
        label: 'Nemle kilitle',
        productId: 'demo-moisturizer',
      ),
    ],
  ),
];

final demoProductIds = demoProducts.map((product) => product.id).toSet();
final demoRoutineIds = demoRoutines.map((routine) => routine.id).toSet();

DailyCheckIn initialCheckIn() => DailyCheckIn(
  date: todayKey(),
  skinType: SkinType.karma,
  skinFeeling: SkinFeeling.sakin,
  mood: MoodFeeling.iyi,
  periodFlow: PeriodFlow.none,
  concerns: const [],
  skinScore: 0, // 0 = not entered; no default score is assumed
  waterGlasses: 0,
  sleepHours: 0, // 0 = not entered
  note: '',
);

const initialPeriodProfile = PeriodProfile(
  lastStartDate:
      '', // empty = not entered; no sample date is shown as the user's
  cycleLength: 28,
);

const initialUserProfile = UserProfile(
  name: '',
  skinType: SkinType.karma,
  goals: [], // nothing is pre-selected; empty = not chosen
  sensitivityLevel: SensitivityLevel.medium,
  tracksCycle: false,
  onboardingCompleted: false,
);

const initialReminderSettings = ReminderSettings(
  isEnabled: false,
  morningHour: 9,
  morningMinute: 0,
  nightHour: 21,
  nightMinute: 30,
);
