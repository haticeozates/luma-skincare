import 'dart:io';

import 'package:luma_flutter/data/verified_catalog.dart';
import 'package:luma_flutter/services/catalog_seed_exporter.dart';

void main(List<String> args) {
  final outputDir = Directory(args.isEmpty ? 'build/catalog_seed' : args.first);
  outputDir.createSync(recursive: true);

  final prettyJson = CatalogSeedExporter.toPrettyJson(verifiedCatalogProducts);
  final ndjson = CatalogSeedExporter.toFirestoreNdjson(verifiedCatalogProducts);
  final missingImagesCsv = CatalogSeedExporter.toMissingImageCsv(
    verifiedCatalogProducts,
  );

  final catalogJson = File('${outputDir.path}/catalog_products.seed.json');
  final firestoreNdjson = File(
    '${outputDir.path}/catalog_products.firestore.ndjson',
  );
  final missingImages = File('${outputDir.path}/missing_product_images.csv');

  catalogJson.writeAsStringSync('$prettyJson\n');
  firestoreNdjson.writeAsStringSync('$ndjson\n');
  missingImages.writeAsStringSync('$missingImagesCsv\n');

  stdout.writeln('Luma catalog seed exported:');
  stdout.writeln('- ${catalogJson.path}');
  stdout.writeln('- ${firestoreNdjson.path}');
  stdout.writeln('- ${missingImages.path}');
  stdout.writeln('Products: ${verifiedCatalogProducts.length}');
}
