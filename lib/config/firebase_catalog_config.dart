class FirebaseCatalogConfig {
  static const projectId = String.fromEnvironment(
    'LUMA_FIREBASE_PROJECT_ID',
    defaultValue: '',
  );
  static const databaseId = String.fromEnvironment(
    'LUMA_FIREBASE_DATABASE_ID',
    defaultValue: '(default)',
  );
  static const collectionPath = String.fromEnvironment(
    'LUMA_FIREBASE_CATALOG_COLLECTION',
    defaultValue: 'catalog_products',
  );

  static bool get hasUsableProjectId {
    return projectId.trim().isNotEmpty &&
        !projectId.contains('BURAYA_') &&
        !projectId.contains('YOUR_');
  }

  static String get displayProjectId {
    if (!hasUsableProjectId) return 'Yerel katalog modu';
    if (projectId.length <= 10) return projectId;
    return '${projectId.substring(0, 6)}...${projectId.substring(projectId.length - 4)}';
  }

  static String get dartDefineHint {
    return '--dart-define=LUMA_FIREBASE_PROJECT_ID=luma-cilt-bakimi';
  }
}
