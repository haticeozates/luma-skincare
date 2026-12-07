import '../models/luma_models.dart';

const routineTemplates = <RoutineTemplate>[
  RoutineTemplate(
    id: 'template-acne-pores',
    title: 'Akne/gözenek dengesi',
    description: 'Sivilce ve siyah nokta günlerinde rutini kontrollü tutar.',
    time: RoutineTime.night,
    tone: RoutineTone.sage,
    goal: RoutineGoal.acneControl,
    steps: ['Nazik temizlik', 'Gözenek odağı serum/tonik', 'Bariyer nemi'],
    isPremium: false,
  ),
  RoutineTemplate(
    id: 'template-barrier',
    title: 'Bariyer onarımı',
    description: 'Kızarıklık, gerginlik ve kurulukta aktifleri azaltır.',
    time: RoutineTime.night,
    tone: RoutineTone.rose,
    goal: RoutineGoal.barrierRepair,
    steps: ['Kısa temizlik', 'Yatıştırıcı serum', 'Yoğun nemlendirici'],
    isPremium: false,
  ),
  RoutineTemplate(
    id: 'template-glow',
    title: 'Işıltı sabahı',
    description: 'Işıltı hedefinde nem ve SPF düzenini öne çıkarır.',
    time: RoutineTime.morning,
    tone: RoutineTone.rose,
    goal: RoutineGoal.glow,
    steps: ['Su/nazik temizlik', 'Nem serumu', 'Nemlendirici', 'SPF'],
    isPremium: false,
  ),
  RoutineTemplate(
    id: 'template-period-calm',
    title: 'Regl günleri sakin rutin',
    description: 'Döngü hassasiyetinde yeni ürün denemeden ilerler.',
    time: RoutineTime.night,
    tone: RoutineTone.sage,
    goal: RoutineGoal.consistency,
    steps: ['Nazik temizleme', 'Bariyer desteği', 'Kapatıcı nem'],
    isPremium: true,
  ),
  RoutineTemplate(
    id: 'template-minimal-morning',
    title: 'Minimal sabah',
    description: 'Yoğun günler için 3 adımlık net rutin.',
    time: RoutineTime.morning,
    tone: RoutineTone.sage,
    goal: RoutineGoal.consistency,
    steps: ['Temizle veya suyla başla', 'Nemlendir', 'SPF'],
    isPremium: false,
  ),
  RoutineTemplate(
    id: 'template-evening-reset',
    title: 'Yoğun gün akşamı',
    description: 'Makyaj/SPF sonrası temizlik ve toparlama akışı.',
    time: RoutineTime.night,
    tone: RoutineTone.rose,
    goal: RoutineGoal.consistency,
    steps: [
      'İlk temizlik',
      'İkinci nazik temizlik',
      'Serum veya tonik',
      'Nemle kapat',
    ],
    isPremium: true,
  ),
];

const premiumFeatures = <PremiumFeature>[
  PremiumFeature(
    title: 'Sınırsız Luma AI planı',
    description:
        'Dolap, döngü, fotoğraf notları ve haftalık trendlere göre daha derin planlar.',
    iconName: 'auto_awesome',
  ),
  PremiumFeature(
    title: 'Gelişmiş ürün analizi',
    description:
        'Aktif çakışmaları, satın alma önceliği ve rutin uygunluğu tek kartta.',
    iconName: 'science',
  ),
  PremiumFeature(
    title: 'Fotoğraf geçmişi',
    description:
        'Haftalık değişimi daha uzun aralıkta karşılaştırma ve notlama.',
    iconName: 'photo_library',
  ),
  PremiumFeature(
    title: 'Premium rutin şablonları',
    description:
        'Regl, bariyer, glow ve akne dönemleri için daha özel akışlar.',
    iconName: 'checklist',
  ),
  PremiumFeature(
    title: 'Alışveriş öncelik listesi',
    description:
        'Şu an gerçekten alman gereken ürünleri gereksiz alışverişten ayırır.',
    iconName: 'shopping_bag',
  ),
];
