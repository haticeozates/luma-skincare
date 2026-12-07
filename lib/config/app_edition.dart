/// Build-time switches for the portfolio edition.
///
/// The portfolio edition ships only what has been verified: a local, rule-based care
/// planner with no external AI calls. Unverified or non-functional features stay in the
/// code base but are hidden behind these flags.
class AppEdition {
  const AppEdition._();

  /// Optional on-device language model download (not verified, ~2 GB). Hidden.
  static const onDeviceModelEnabled = false;

  /// "Luma Plus" waitlist preview. It stores nothing and sells nothing. Hidden.
  static const premiumPreviewEnabled = false;

  /// Store-listing and release-readiness cards (development aids). Hidden.
  static const storeReadinessEnabled = false;

  /// Firebase / dart-define build settings. Developer information, never shown to users.
  static const buildSettingsVisible = false;

  // V1 scope gates (K2). Each switch closes both the UI entry and the code path behind it.
  // Existing records stay readable and deletable. Re-enable in V2 only after the feature
  // has its own safety review (encrypted backup, photo storage policy, camera permissions).

  /// Copy-to-clipboard backup and paste-in import. The payload is unencrypted JSON. Off in V1.
  static const plainTextBackupEnabled = false;

  /// Adding new progress photos (camera or gallery). Off in V1. Gallery originals are never touched.
  static const progressPhotosEnabled = false;

  /// Camera barcode scanning. Off in V1; manual barcode entry stays available.
  static const cameraBarcodeEnabled = false;

  // V1 content gates (K6). Unverified product signals are not shown as facts. The data
  // model and code stay for V2, where each needs a real, sourced data pipeline first.

  /// The hidden local product list (in this portfolio edition a few synthetic sample
  /// lines). Off in V1: it is not searched or shown as catalog data.
  static const unverifiedCatalogEnabled = false;

  /// Shopping layer: store links, purchase priority, "buy" suggestions, alternatives and
  /// shopping readiness. Off in V1; no price, rating or affiliate data is verified.
  static const shoppingFeaturesEnabled = false;

  /// Free-text questions to the coach. Off in V1: the keyword matcher behind it cannot
  /// explain its answers. Earlier chat history stays readable and is not deleted.
  static const freeTextCoachEnabled = false;

  // V1 gates (K7).

  /// Loading product photos from Open Beauty Facts by itself (lists, cards, shelf).
  /// Off in V1: no image request is made unless the user taps "Görseli yükle" on a
  /// product's detail page. Placeholders are shown instead.
  static const remoteProductImagesEnabled = false;
}
