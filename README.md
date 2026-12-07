# Luma — Skincare Routine & Skin Journal (V1)

Luma is a Flutter app for planning a morning and evening skincare routine, checking it
off each day, and keeping a short skin journal. Personal records stay on the device,
encrypted. There is no account, no backend and no AI service.

> **Status:** portfolio project, V1 feature-complete; not published on any app store.
> The V1 release this repository was derived from was checked by hand in the iOS
> Simulator (iPhone 17, iOS 26.2) only. This portfolio edition (synthetic sample
> catalog) is verified by the automated test suite; it has not been rebuilt or run in
> the Simulator or on a real device.

<p>
  <img src="docs/screenshots/03-bugun.png" width="200" alt="Today screen with the evening routine checklist">
  <img src="docs/screenshots/04-rutin-plani.png" width="200" alt="Routine plan with morning and evening routines">
  <img src="docs/screenshots/08-luma-koc.png" width="200" alt="Luma Coach daily plan">
  <img src="docs/screenshots/10-ilerleme.png" width="200" alt="Progress screen with weekly completion">
</p>

## Why

Skincare routines tend to grow faster than anyone can keep track of: products pile up,
steps get skipped, and it's hard to tell which product is actually in use. Luma keeps
the routine, the shelf and a daily note in one place. Its statements are limited to what
the user recorded; it doesn't diagnose, score products or sell anything.

## Features (V1)

- **Onboarding:** short introduction, an empty start screen, and guided first product
  and first routine steps. Sample data is optional.
- **Today:** check off and undo morning and evening steps, with daily completion and
  streak.
- **Routines:** build from a template or from scratch, choose days, link a product to a
  step, edit and delete. Past days keep their records.
- **My shelf:** add products by hand, with opening date and period-after-opening (PAO),
  plus favourite and "running low" flags.
- **Product search (Open Beauty Facts):** a name or barcode is sent to
  [Open Beauty Facts](https://world.openbeautyfacts.org) only when the user presses
  Search. Results are labelled with their source and treated as unverified. A product
  photo is loaded only after the user taps "Görseli yükle".
- **Skin journal:** daily feeling, concerns, water, sleep, a note and a skin score. Each
  day is stored with its date.
- **Progress:** weekly completion that says how many recorded days it is based on.
  There is no comment until at least 3 days are recorded, and empty sections are hidden.
- **Luma Coach:** a daily plan built on the device from fixed rules and template
  sentences, and it names the reason it used. It is not an AI model and gives no
  product or medical advice.
- **Reminders:** optional morning and evening notifications. Permission is requested
  only when the user turns reminders on.
- **Data vault:** a summary of what is stored on the device, and a full local reset.
- **Localization and accessibility:** Turkish UI including system pickers. The layout
  is checked at the largest text size.

### Switched off on purpose

These features are disabled through flags in `lib/config/app_edition.dart`; their code
is kept for V2:

- camera barcode scanning (barcode entry by hand works) and progress photos
- plain-text backup and restore
- an on-device language model and a free-text coach
- an unverified product list, scores, prices, store links and purchase suggestions
- automatic loading of product photos

### Bundled sample products

The catalog ships with **14 synthetic sample products** (`lib/data/sample_products.dart`).
They are not real products:

- every brand is "Örnek Marka" ("Sample Brand") and every name starts with "Örnek"
- they have no barcode, photo or source link
- their notes are hand-written and marked as unverified

Barcode lookups never match a sample, and samples are left out of the results of a
search the user sends. Real products come only from the user's own entries or from a
live Open Beauty Facts search.

## Tech stack

| Area | Choice |
| --- | --- |
| UI | Flutter 3.41 (Dart 3.11), Material 3, `flutter_localizations` (tr) |
| State | Riverpod (`ChangeNotifier` controller) |
| Storage | Hive with AES-256 encryption; the key is kept in `flutter_secure_storage` (iOS Keychain / Android Keystore) |
| Notifications | `flutter_local_notifications` + `timezone` |
| Network | `http`, used for Open Beauty Facts search and barcode lookup only |
| Tests | `flutter_test` (unit and widget tests) |

## Architecture

```
lib/
  config/     edition flags (which V1 features are on)
  models/     immutable data classes (Product, Routine, DailyCheckIn, …)
  data/       synthetic samples, routine templates, labels, empty initial state
  logic/      pure functions: weekly insight, coach brief, routine audit, product notes
  services/   encrypted storage, notifications, Open Beauty Facts client
  state/      LumaController: app state, persistence, search, shelf and routine actions
  ui/         pages, sheets, widgets, theme
test/         unit and widget tests, including privacy and wording regressions
```

- **Rules live in pure functions** (`lib/logic/luma_logic.dart`). Every coach sentence
  and weekly statement is computed from the user's records and can be unit-tested
  without UI.
- **One controller** (`lib/state/luma_controller.dart`) owns state and persistence; the
  UI reads it through Riverpod.
- **Network only on explicit action.** Nothing is requested at start-up or while
  typing. Pressing Search, looking up a barcode, or tapping "Görseli yükle" on a
  product sends one request to Open Beauty Facts.

## Screenshots

Taken in the iOS Simulator (iPhone 17, iOS 26.2) from the V1 release build, with
synthetic products entered by hand ("Örnek Marka"). The bundled catalog list is not
shown in them, so they look the same in this portfolio edition.

| | | |
| --- | --- | --- |
| ![Onboarding](docs/screenshots/01-tanisma.png) | ![Empty start](docs/screenshots/02-bos-baslangic.png) | ![Today](docs/screenshots/03-bugun.png) |
| ![Routine plan](docs/screenshots/04-rutin-plani.png) | ![Explore](docs/screenshots/05-kesfet.png) | ![My shelf](docs/screenshots/06-dolabim.png) |
| ![Product detail](docs/screenshots/07-urun-ayrintisi.png) | ![Luma Coach](docs/screenshots/08-luma-koc.png) | ![Turkish date picker](docs/screenshots/09-turkce-tarih-secici.png) |
| ![Progress](docs/screenshots/10-ilerleme.png) | ![Data vault](docs/screenshots/11-veri-kasasi.png) | ![Largest text size](docs/screenshots/12-buyuk-yazi-kesfet.png) |

## Getting started

Requirements: Flutter 3.41 or newer, plus Xcode for iOS or the Android SDK for Android.

```bash
flutter pub get
flutter test
flutter run
```

Notes:

- `flutter_gemma` remains a dependency even though the model feature is off. It pulls
  in `sqlite3`, whose build hook downloads a SQLite binary on the first build, so the
  first build needs internet access.
- Only the V1 release has been run, in the iOS Simulator (iPhone 17, iOS 26.2). This
  portfolio edition, Android and physical devices haven't been run.

## Tests

| Suite | Result |
| --- | --- |
| `flutter test` | **309 tests, all passing** |
| `flutter analyze lib test tool` | no issues |

The tests cover:

- storage safety: encrypted box, migration and key-loss handling
- statistics: recorded days and rates
- the coach and weekly wording, which must state what was measured
- product source labels
- privacy regressions: scans for secrets and external AI patterns
- the synthetic sample catalog
- sheet lifecycle, accessibility labels and first-use flows

## Privacy

- Routines, journal entries and products are stored on the device, encrypted. On iOS
  these files are excluded from device backups.
- The app makes network requests only on an explicit user action, and only to Open
  Beauty Facts:
  - pressing Search sends the search term
  - a barcode lookup sends the barcode
  - tapping "Görseli yükle" on a product loads that one photo from the Open Beauty Facts
    image server
- No personal record is sent. Like any web request, the server sees the device's IP
  address.
- Nothing is requested at start-up. An optional Firebase catalog client is in the code
  but stays inactive unless a project ID is supplied at build time
  (`--dart-define`); this repository supplies none.
- Reminders are scheduled locally on the device.
- V1 asks for no camera or photo permission. The usage strings in `Info.plist` remain
  because the related plugins are still dependencies.
- The repository contains no real personal data, face photos or API keys. Screenshots
  and tests use synthetic data.
- More details: [`docs/PRIVACY_NOTES.md`](docs/PRIVACY_NOTES.md).

## Known limitations

- Product information, whether from Open Beauty Facts or the user, is unverified. Luma
  draws no compatibility, safety or medical conclusion from it.
- Statistics reflect only what the user checked off or entered. They show no cause and
  effect.
- The reminder time zone is chosen from the device's current UTC offset, so it may
  shift by one hour across daylight-saving changes until the reminder is saved again.
- These have not been tested on a real device: notifications, Keychain persistence
  across updates, VoiceOver, the on-screen keyboard and performance.
- Small UI rough edges:
  - The default text of a new routine step is not cleared when typing.
  - Long product names are shortened in the routine editor dropdown.
  - Some subtitles are truncated at the largest text size.
- A one-time, debug-only framework assertion (`_dependents.isEmpty`) seen once in the
  Simulator could not be reproduced. Regression tests for that flow pass.
- Not a medical device; Luma does not replace a dermatologist.

## Roadmap (V2, not started)

1. Verification on real devices: notifications and daylight saving, Keychain, VoiceOver,
   keyboard, performance.
2. Product data with a known, verified source, and ingredient analysis.
3. Encrypted backup and restore.
4. Camera barcode scanning and progress photos, with a safe photo-storage policy.
5. Android build verification; the real device time-zone name for reminders.
6. A user agent for Open Beauty Facts requests and removal of unused plugins.

## Data sources and licences

- **Open Beauty Facts.** The database is licensed under the
  [Open Database License (ODbL 1.0)](https://opendatacommons.org/licenses/odbl/1-0/),
  individual contents under the
  [Database Contents License (DbCL 1.0)](https://opendatacommons.org/licenses/dbcl/1-0/),
  and product images under
  [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/). Images may also
  involve third-party rights. Luma queries the live API on user request and credits the
  source in the app's legal sheet. This repository contains **no** Open Beauty Facts
  records or images. See the
  [terms of use](https://world.openbeautyfacts.org/terms-of-use).
- **Third-party packages** are fetched from pub.dev under their own licences (see each
  package and `pubspec.lock`). Flutter shows them in the app's licence page.
- **App code:** no open-source licence has been chosen for this repository yet, so all
  rights are reserved by the author.

---

## Türkçe özet

Luma, sabah ve akşam cilt bakım rutinini planlamak, her gün işaretlemek ve kısa bir cilt
günlüğü tutmak için yazılmış bir Flutter uygulamasıdır.

- **Gizlilik:** kişisel kayıtlar yalnızca cihazda, şifreli olarak saklanır. Hesap,
  sunucu veya yapay zekâ hizmeti yoktur.
- **Ağ erişimi:** uygulama yalnızca kullanıcı bir işlem yaptığında Open Beauty Facts'e
  istek gönderir: "Ara"ya basıldığında, barkod arandığında veya "Görseli yükle"ye
  dokunulduğunda. Açılışta istek yoktur.
- **Luma Koç:** cihazdaki sabit kurallarla çalışır ve hangi kayda dayandığını söyler.
  Tıbbi tavsiye veya ürün önerisi vermez.
- **Örnek ürünler:** uygulamayla gelen ürünler gerçek değildir. Hepsi "Örnek Marka"
  adını taşır, barkod, görsel veya bağlantı içermez.
- **Durum:** V1 tamamlandı; mağazada yayımlanmadı. Bu deponun dayandığı V1 sürümü
  yalnızca iOS Simülatöründe (iPhone 17, iOS 26.2) elle denendi. Bu portföy sürümü
  otomatik testlerle doğrulandı; simülatörde veya gerçek cihazda çalıştırılmadı.
